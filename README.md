# dep

dep keeps apps on a Windows server at their newest GitHub release. The server polls for releases, runs each app as a Windows service, and brings the old version back when a new one fails.

> **Early version.** Every change is tested on Windows Server 2022, but dep hasn't run real apps for long yet. Try it with an unimportant one first.

```powershell
.\dep.exe install          # once per server
dep deploy billing         # or wait for the next poll
dep status billing
```

With [mise](https://mise.jdx.dev), you don't need to download `dep.exe` first:

```powershell
mise x github:t128n/dep@latest -- dep install
```

- [Install dep](https://t128n.github.io/dep/docs/install/)
- [Deploy your first app](https://t128n.github.io/dep/docs/first-app/)
- [What a release must look like](https://t128n.github.io/dep/docs/guides/releases/)
- [What dep does, and what it doesn't](https://t128n.github.io/dep/docs/)
- [Commands](https://t128n.github.io/dep/docs/reference/commands/) and [settings](https://t128n.github.io/dep/docs/reference/app-settings/)

## Develop

dep is written in [Blood](https://blood-lang.org), which is early pre-alpha. Network traffic goes through Windows' own `curl.exe`, never through Blood's TLS. `src/host.c` is the only C, because Windows calls a service back on threads of its own.

```sh
blood check --all-errors && blood lint src tests && blood test
node tools/comments.mjs
node tools/docs.mjs                           # the docs list the same commands and defaults as the code
node --test tools/comments.test.mjs tools/docs.test.mjs
blood test -k explore --seeds 0:1000          # random deployments, crashes and rollbacks
blood test -k "a second crash" --seeds 0:80   # every pair of crashes, about 10 minutes
```

A comment is only allowed on a line with a URL. [How dep works](docs/design.md) holds the reasons that code can't show, what the tests prove, and where a new feature belongs.

**Release:** add a note with [`rel add`](https://github.com/t128n/rel) to each change that users notice. CI keeps a release pull request open. Merge it to publish the next version, after the `windows` job has tested that exact `dep.exe`.

**Website:** `website/` holds the landing page and the docs at [t128n.github.io/dep](https://t128n.github.io/dep/).

```sh
cd website && npm ci && npm run dev
```

GitHub Actions publishes it to GitHub Pages from `main`.

## License

[MIT](LICENSE)
