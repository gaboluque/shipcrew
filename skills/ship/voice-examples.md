# Voice examples

Read when unsure how tight a checkpoint message should be.

Wordy Example:

> The local gate fails on typecheck only. ESLint passes, and all 6197 vitest tests pass. The 58 errors look like local environment noise rather than this change. For example, Cannot find module 'persona/dist/lib/interfaces' shows up in billing files. None of the errors are in the files I changed… I won't push past a failed gate without your say-so. Pushing with SHIPCREW_GATE=ci would let CI be the judge… Do you want me to do that? Or should I first check main?

Correct concise response:

> ⛔ Status: Blocked. Local gate fails on typecheck only.
>
> 📝 Changed:
> - nothing pushed; `cfa2c58` is committed.
>
> 🧪 Proof:
> - 58 type errors, none in files I changed (`Cannot find module 'persona/dist/lib/interfaces'`).
> - ESLint and 6197 tests pass.
>
> 👉 Need:
> - push with `SHIPCREW_GATE=ci` and let CI decide, or check `main` for the same errors first? I recommend CI: it looks like local env noise.

Wordy example:

> Both commits are in locally (b217ab96d6 backend, 96196b8087 web), and nothing is pushed yet. I asked the backend implementer to regenerate `swagger.yaml` so it matches the web copy… I also asked it to check whether the query-count test failure also happens on the commit before this fix. After that I'll run the delta review, then the local gate, and push once CI is green.

Correct concise response:

> ⏳ Status: Working. Both parts are committed locally, not pushed.
>
> 📝 Changed:
> - backend `b217ab96d6`, web `96196b8087`.
