#!/usr/bin/env python3
"""Fetch a reviewer's PR reviews and comments on one GitHub repo.

Usage: fetch-reviews.py <login> [--repo owner/name] [--count 50] [--out PATH] [--concurrency 6]
--repo defaults to the current checkout's GitHub repo; --out defaults to .shipcrew/review/data/<login>_full.json.

Writes a JSON array of {number, repo, title, author, updatedAt, url, state,
merged, commits, reviews, inline_comments, issue_comments} and prints a metrics
JSON to stdout. Root inline comments, review bodies, and issue comments carry an
`outcome` with the signals needed to judge whether the author acted on them.
Exit codes: 0 ok, 2 unknown login, 1 any other failure.
"""
import argparse
import json
import subprocess
import sys
import time
from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

REPO = ""  # set in main() from --repo or the current checkout
SEARCH_LIMIT = 120
REPLY_BODY_LIMIT = 1000
DEFAULT_OUT_DIR = Path(".shipcrew/review/data")

THREADS_QUERY = """
query($owner: String!, $name: String!, $number: Int!, $endCursor: String) {
  repository(owner: $owner, name: $name) {
    pullRequest(number: $number) {
      state
      merged
      headRefOid
      reviewThreads(first: 100, after: $endCursor) {
        pageInfo { hasNextPage endCursor }
        nodes {
          isResolved
          isOutdated
          resolvedBy { login }
          comments(first: 1) { nodes { databaseId } }
        }
      }
    }
  }
}
"""


def gh(args: list[str]) -> str:
    for attempt in range(5):
        r = subprocess.run(["gh", *args], capture_output=True, text=True)
        if r.returncode == 0:
            return r.stdout
        if attempt == 4:
            raise RuntimeError(f"gh {' '.join(args)}: {(r.stderr or r.stdout).strip()}")
        time.sleep(1 + attempt)
    return ""


def gh_api_list(path: str, *extra: str) -> list:
    # --paginate concatenates pages as separate JSON documents: `[..][..]` or `{..}{..}`.
    raw = gh(["api", path, "--paginate", *extra]).strip()
    if not raw:
        return []
    decoder = json.JSONDecoder()
    items, idx = [], 0
    while idx < len(raw):
        chunk, idx = decoder.raw_decode(raw, idx)
        items.extend(chunk if isinstance(chunk, list) else [chunk])
        while idx < len(raw) and raw[idx].isspace():
            idx += 1
    return items


def ensure_login_exists(login: str) -> None:
    r = subprocess.run(["gh", "api", f"users/{login}"], capture_output=True, text=True)
    if r.returncode == 0:
        return
    if "404" in (r.stderr + r.stdout) or "Not Found" in (r.stderr + r.stdout):
        print(json.dumps({"error": "unknown_login", "login": login}), file=sys.stderr)
        sys.exit(2)
    raise RuntimeError(f"gh api users/{login}: {(r.stderr or r.stdout).strip()}")


def login_of(item: dict) -> str:
    return (item.get("user") or {}).get("login", "")


def is_user(item: dict, login: str) -> bool:
    return login_of(item).lower() == login.lower()


def trim_hunk(hunk: str | None) -> str:
    return "\n".join((hunk or "").splitlines()[-15:])


def trim_body(body: str | None) -> str:
    body = body or ""
    return body if len(body) <= REPLY_BODY_LIMIT else body[:REPLY_BODY_LIMIT] + "..."


def search_prs(login: str) -> list[dict]:
    raw = gh([
        "search", "prs",
        "--repo", REPO,
        "--reviewed-by", login,
        "--sort", "updated",
        "--order", "desc",
        "--limit", str(SEARCH_LIMIT),
        "--json", "number,title,updatedAt,url,author",
    ])
    prs = [p for p in json.loads(raw) if (p.get("author") or {}).get("login", "").lower() != login.lower()]
    prs.sort(key=lambda p: p.get("updatedAt") or "", reverse=True)
    return prs


def fetch_pr_state(num: int) -> tuple[dict, dict[int, dict]]:
    owner, name = REPO.split("/")
    pages = gh_api_list(
        "graphql",
        "-f", f"query={THREADS_QUERY}",
        "-f", f"owner={owner}",
        "-f", f"name={name}",
        "-F", f"number={num}",
    )
    pr = pages[0]["data"]["repository"]["pullRequest"]
    threads = {}
    for page in pages:
        for t in page["data"]["repository"]["pullRequest"]["reviewThreads"]["nodes"]:
            first = t["comments"]["nodes"]
            if first:
                threads[first[0]["databaseId"]] = t
    return pr, threads


def changed_paths(base_sha: str, head_sha: str) -> set[str] | None:
    if base_sha == head_sha:
        return set()
    # No retry: a 404 here means the commit was force-pushed away, which won't recover.
    r = subprocess.run(
        ["gh", "api", f"repos/{REPO}/compare/{base_sha}...{head_sha}", "-q", "[.files[].filename]"],
        capture_output=True, text=True,
    )
    if r.returncode != 0:
        return None
    return set(json.loads(r.stdout or "[]"))


def reply(c: dict, author: str) -> dict:
    return {
        "user": login_of(c),
        "is_author": is_user(c, author),
        "body": trim_body(c.get("body")),
        "created_at": c.get("created_at"),
    }


def hint(outcome: dict) -> str:
    if outcome.get("outdated") or outcome.get("path_changed_after"):
        return "code_changed"
    if any(r["is_author"] for r in outcome.get("replies", [])) or outcome.get("author_replies"):
        return "author_replied"
    if outcome.get("thread_resolved"):
        return "resolved_without_change"
    if outcome["commits_after"]:
        return "later_commits"
    return "no_response"


def fetch_pr(pr: dict, login: str) -> dict:
    num = pr["number"]
    author = (pr.get("author") or {}).get("login", "")
    base = f"repos/{REPO}/pulls/{num}"
    all_inline = gh_api_list(f"{base}/comments")
    all_issue = gh_api_list(f"repos/{REPO}/issues/{num}/comments")
    row = {
        "number": num,
        "repo": REPO,
        "title": pr.get("title"),
        "author": author,
        "updatedAt": pr.get("updatedAt"),
        "url": pr.get("url"),
        "reviews": [r for r in gh_api_list(f"{base}/reviews") if is_user(r, login)],
        "inline_comments": [c for c in all_inline if is_user(c, login)],
        "issue_comments": [c for c in all_issue if is_user(c, login)],
    }
    if not has_activity(row):
        return row

    state, threads = fetch_pr_state(num)
    commits = [
        {
            "sha": c["sha"][:10],
            "date": c["commit"]["committer"]["date"],
            "message": c["commit"]["message"].splitlines()[0],
        }
        for c in gh_api_list(f"{base}/commits")
    ]
    replies_by_root = defaultdict(list)
    for c in all_inline:
        if c.get("in_reply_to_id"):
            replies_by_root[c["in_reply_to_id"]].append(c)
    paths_cache: dict[str, set[str] | None] = {}

    def commits_after(ts: str | None) -> int:
        return sum(1 for c in commits if ts and c["date"] > ts)

    def followup(ts: str | None) -> dict:
        outcome = {
            "commits_after": commits_after(ts),
            "author_replies": [
                reply(c, author) for c in all_issue if is_user(c, author) and ts and c["created_at"] > ts
            ][:3],
        }
        outcome["hint"] = hint(outcome)
        return outcome

    def inline_outcome(c: dict) -> dict:
        thread = threads.get(c["id"], {})
        sha = c.get("original_commit_id")
        if sha not in paths_cache:
            paths_cache[sha] = changed_paths(sha, state["headRefOid"]) if sha else None
        paths = paths_cache[sha]
        outcome = {
            "thread_resolved": thread.get("isResolved"),
            "resolved_by": (thread.get("resolvedBy") or {}).get("login"),
            "outdated": thread.get("isOutdated"),
            "path_changed_after": None if paths is None else c.get("path") in paths,
            "commits_after": commits_after(c.get("created_at")),
            "replies": [reply(r, author) for r in replies_by_root[c["id"]]],
        }
        outcome["hint"] = hint(outcome)
        return outcome

    row["state"] = state["state"]
    row["merged"] = state["merged"]
    row["commits"] = commits
    row["reviews"] = [
        {
            "state": r.get("state"),
            "body": r.get("body") or "",
            "submitted_at": r.get("submitted_at"),
            **({"outcome": followup(r.get("submitted_at"))} if (r.get("body") or "").strip() else {}),
        }
        for r in row["reviews"]
    ]
    row["inline_comments"] = [
        {
            "path": c.get("path"),
            "body": c.get("body") or "",
            "created_at": c.get("created_at"),
            "line": c.get("line"),
            "diff_hunk": trim_hunk(c.get("diff_hunk")),
            "in_reply_to_id": c.get("in_reply_to_id"),
            **({} if c.get("in_reply_to_id") else {"outcome": inline_outcome(c)}),
        }
        for c in row["inline_comments"]
    ]
    row["issue_comments"] = [
        {"body": c.get("body") or "", "created_at": c.get("created_at"), "outcome": followup(c.get("created_at"))}
        for c in row["issue_comments"]
    ]
    return row


def has_activity(pr: dict) -> bool:
    return bool(pr["reviews"] or pr["inline_comments"] or pr["issue_comments"])


def collect(prs: list[dict], login: str, count: int, concurrency: int) -> tuple[list[dict], list[str], int]:
    kept: list[dict] = []
    errors: list[str] = []
    scanned = 0
    # Batches keep results in recency order and stop once `count` active PRs are found.
    with ThreadPoolExecutor(max_workers=concurrency) as pool:
        for start in range(0, len(prs), concurrency):
            batch = prs[start:start + concurrency]
            futures = [(pr["number"], pool.submit(fetch_pr, pr, login)) for pr in batch]
            for num, fut in futures:
                scanned += 1
                try:
                    row = fut.result()
                except Exception as e:
                    errors.append(f"PR #{num}: {e}")
                    continue
                if has_activity(row):
                    kept.append(row)
            if len(kept) >= count:
                break
    return kept[:count], errors, scanned


def outcome_hints(prs: list[dict]) -> dict:
    items = [c for p in prs for key in ("reviews", "inline_comments", "issue_comments") for c in p[key]]
    return dict(Counter(c["outcome"]["hint"] for c in items if "outcome" in c))


def validate(path: Path) -> None:
    data = json.loads(path.read_text())
    required = {
        "number", "repo", "title", "author", "updatedAt", "url", "state", "merged", "commits",
        "reviews", "inline_comments", "issue_comments",
    }
    if not isinstance(data, list):
        raise ValueError(f"{path}: expected a JSON array")
    for row in data:
        missing = required - row.keys()
        if missing:
            raise ValueError(f"{path}: PR #{row.get('number')} missing {sorted(missing)}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("login")
    parser.add_argument("--repo", help="owner/name; default: this checkout's repo")
    parser.add_argument("--count", type=int, default=50)
    parser.add_argument("--out", type=Path)
    parser.add_argument("--concurrency", type=int, default=6, choices=range(5, 9), metavar="5-8")
    args = parser.parse_args()

    global REPO
    REPO = args.repo or subprocess.run(
        ["gh", "repo", "view", "--json", "nameWithOwner", "-q", ".nameWithOwner"],
        capture_output=True, text=True).stdout.strip()
    if "/" not in REPO:
        print("cannot resolve the repo: pass --repo owner/name", file=sys.stderr)
        sys.exit(1)
    login = args.login
    out_path = args.out or DEFAULT_OUT_DIR / f"{login.lower()}_full.json"

    ensure_login_exists(login)
    prs = search_prs(login)
    kept, errors, scanned = collect(prs, login, args.count, args.concurrency)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(kept, indent=2, ensure_ascii=False) + "\n")
    validate(out_path)

    print(json.dumps({
        "login": login,
        "output_path": str(out_path),
        "search_results": len(prs),
        "prs_scanned": scanned,
        "pr_count": len(kept),
        "requested_count": args.count,
        "low_sample": len(kept) < args.count,
        "date_range": [kept[-1]["updatedAt"][:10], kept[0]["updatedAt"][:10]] if kept else None,
        "total_reviews": sum(len(p["reviews"]) for p in kept),
        "total_inline_comments": sum(len(p["inline_comments"]) for p in kept),
        "total_issue_comments": sum(len(p["issue_comments"]) for p in kept),
        "outcome_hints": outcome_hints(kept),
        "errors": errors,
    }, indent=2))


if __name__ == "__main__":
    main()
