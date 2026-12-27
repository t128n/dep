# Tagalong

Tagalong deploys tagged GitHub releases to a Windows server. It polls GitHub, so the server needs no open port. Each app runs as a Windows service under a low-privilege account, and a release that fails its health check is replaced by the previous one.

It's written in [Blood](https://blood-lang.org), which is early pre-alpha. Network traffic goes through Windows' own `curl.exe`, never through Blood's TLS.

> **Not yet proven on Windows Server 2022.** `e2e/run.ps1` tests services, accounts, permissions, folder links, DPAPI and the scheduled task, and it hasn't run yet. Don't deploy real apps until the `windows` CI job is green.

## Install

In an administrator PowerShell, unpack a release of this repository or the artifact of a CI run, and run `.\install.ps1`. It locks down `C:\ProgramData\tagalong`, downloads a pinned WinSW and starts polling at boot. Run it again to upgrade.

## Add an app

Save a read-only token (Contents: read), then create `C:\ProgramData\tagalong\apps\billing.toml`:

```powershell
Read-Host -MaskInput | tagalong secret set github   # PowerShell 7
```

```toml
host  = "acme.ghe.com"          # default: github.com
repo  = "acme/billing"
token = "secret:github"         # leave out for a public repository
asset = "billing-{version}-windows-x64.zip"

[resources.db]
url = "secret:billing-db"

[resources.uploads]
path = "D:\\billing\\uploads"   # default: C:\apps\billing\data\uploads
```

The next poll deploys the newest stable release. Later edits take effect on the next deployment; `tagalong deploy billing` starts one right away.

| Setting | Default | Meaning |
|---|---|---|
| `tag` | `"v{version}"` | How tags are named |
| `score` | the zip's `score.yaml` | Path of a recipe on the server, used instead |
| `strip` | `0` | Leading folders to drop from paths in the zip |
| `keep` | `3` | Deployments to keep for rollback |
| `health_timeout`, `release_timeout` | `60`, `600` | Seconds to become healthy, and for the release command |
| `automatic` | `true` | Whether polls deploy; `tagalong deploy` works either way |
| `allow_missing_digest` | `false` | Accept an asset that GitHub has no SHA-256 for |

## Choose the service manager and account

```toml
[service]
manager  = "nssm"               # winsw (default), nssm or native
name     = "BillingApi"         # default: tagalong-billing
account  = "ACME\\svc-billing"  # default: an account of its own
password = "secret:svc-billing" # leave out for a gMSA such as ACME\svc-billing$
```

| Manager | Runs | Needs |
|---|---|---|
| `winsw` | any program | nothing |
| `nssm` | any program | `nssm.exe` in `C:\ProgramData\tagalong\bin` |
| `native` | programs that are Windows services themselves | the app writes its own logs, and no `${resources...}` in `command` or `args`, which every user of the server can see |

The recipe can't choose these, because whoever publishes a release would then choose the account. Administrator accounts are refused, but membership through nested domain groups isn't detected. Tagalong never takes over a service it didn't create. The release command always runs through WinSW, whichever manager runs the app.

## The recipe

`score.yaml` follows the [Score](https://score.dev) format:

```yaml
apiVersion: score.dev/v1b1
metadata:
  name: billing
  annotations: { tagalong/release-command: ./billing.exe migrate }
containers:
  app:
    image: "."                    # the files in the zip
    command: [./billing.exe]
    variables: { DATABASE_URL: "${resources.db.url}" }
    volumes: { uploads: { source: "${resources.uploads}" } }
    readinessProbe: { httpGet: { path: /health, port: 8080 } }
resources:
  db: { type: postgres }
  uploads: { type: volume }
```

- **Volumes** outlive a deployment. Everything else in the app folder is read-only, except the folder in `DATA_DIR`. Files that the first release ships in a volume become its first content.
- **The release command** runs before the old version stops. Make it safe to repeat. Rollback restores code, not data, so migrations must work with the previous version too.
- **Without a `readinessProbe`**, an app is healthy once its service has run for 5 seconds.
- Score features that Tagalong can't honour are refused. Check a file with `tagalong check score.yaml`.

[Publish releases](docs/releasing.md) from Go and npm repositories with the shared workflow, or any other way: a semver tag and a Windows zip are enough.

## Move an existing app

Tagalong won't adopt a folder that's already there. Before the first deployment, set `automatic = false`, stop the old app, and run `tagalong import billing uploads D:\old\uploads`. It copies and compares every file. Then run `tagalong deploy billing` and remove `automatic = false`. A custom `path` must sit in a folder that ordinary users can't write to.

## Operate

Run `tagalong help` for all commands. `status` shows what's live and where. `rollback <app>` and `deploy <app> <version>` stay on that version until `unpin <app>`. App logs are in `C:\apps\<app>\logs`. A version that fails is skipped until its asset changes or you deploy it by name.

- Anyone who can publish a release can run code on the server. Protect the default branch and tags.
- The digest check catches a damaged or swapped download, not a compromised repository.
- Secrets are encrypted for this machine. Service managers need them in plain text, in files and registry keys that only administrators and that app can read.

## Develop

`blood check && blood test` covers the agent, and `node --test pack/pack.test.mjs` the packaging. `blood lint src tests` must stay quiet.

A `Session` is an app and its state, held under the app's lock. It runs one `Operation` at a time, a deploy or a rollback, which ends live on its target or back where it began.

| File in `src/` | Holds |
|---|---|
| `session.blood` | What a poll, deploy, rollback and pin decide |
| `build.blood`, `volumes.blood` | Everything before the live app stops |
| `switch.blood` | Stop, start, check, undo and pruning |
| `config.blood`, `recipe.blood` | The server's settings and `score.yaml` |
| `github.blood`, `releases.blood` | The release list, and which release to run |
| `windows.blood`, `network.blood` | The two services that reach outside, and `powershell.blood` behind the first |

`tests/harness.blood` replaces both services and explains the script language of the deployment tests.
