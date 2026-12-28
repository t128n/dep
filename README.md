# dep

dep keeps apps on a Windows server at their newest GitHub release. The server polls for releases, runs the app as a Windows service, and brings the old version back when the new one fails.

> **Not yet proven on Windows Server 2022.** The end-to-end test in `e2e/run.ps1` hasn't run yet. Don't deploy real apps until the `windows` CI job is green.

**It does**

- Deploy releases from github.com or a `ghe.com` tenant, directly or through a proxy.
- Run a migration first, check the app's health, and undo a deployment that fails or is interrupted.
- Keep data, secrets, accounts and runtimes on the server, apart from releases.

**It has one way to do each thing**

- [A release](docs/releasing.md) is a semver tag and a zip with a `score.yaml` in it. How you built it is up to you.
- `dep.exe` is all there is to install. It also runs your app as the Windows service `dep-<app>`, so there's no service wrapper to download.
- dep itself is the Windows service `dep`.

**It doesn't**

- Build apps or install their packages. The zip brings those.
- Avoid downtime. An app is down for the seconds between stopping the old version and starting the new one.
- Undo changes to data. A rollback restores code, so migrations must also work with the previous version.
- Route traffic, issue certificates, balance load, or deploy to several servers together.
- Protect against a compromised repository. Whoever can publish a release can run code on the server.

## Who decides what

| Where | Decides | Written by |
|---|---|---|
| The release | Which version exists, and its files | The app's pipeline |
| `score.yaml` in the zip | How the app runs: command, health check, volumes, migration, runtimes | The app's developers |
| `C:\ProgramData\dep\apps\<app>.toml` | Which repository to follow, and the account, paths and secrets here | The server's administrator |

The recipe can't choose an account or a path, because then whoever publishes a release could.

## Install

Download `dep.exe` from a release of this repository and run this in an administrator PowerShell:

```powershell
.\dep.exe install
```

It locks down `C:\ProgramData\dep`, copies itself there, and starts polling now and at every boot. To upgrade, run the new `dep.exe install`. Your apps keep running, and each one gets the new host at its next deployment.

dep's own settings are optional, in `C:\ProgramData\dep\dep.toml`. A change takes effect at the next poll.

```toml
apps_folder = "D:\\apps"               # default "C:\\apps"; set it before the first deployment
proxy = "http://proxy.acme.com:8080"   # or "secret:proxy", if it holds a password
poll_seconds = 60
```

- `apps_folder` holds deployments, logs and volumes. dep refuses to work on an app that it deployed somewhere else. dep's own folder is always `C:\ProgramData\dep`.
- dep ignores `HTTPS_PROXY`, so it behaves the same in your window and in the background.
- The proxy must allow `api.github.com` and `release-assets.githubusercontent.com`. For a tenant, allow `api.<tenant>.ghe.com` and the host its release downloads redirect to.
- If the proxy inspects HTTPS, its root certificate must be in Windows' machine store.

## Add an app

Save a read-only token (Contents: read) as a secret, then create `C:\ProgramData\dep\apps\billing.toml`:

```powershell
Read-Host -MaskInput | dep secret set github   # PowerShell 7
```

```toml
repo  = "acme/billing"
asset = "billing-{version}-windows-x64.zip"
token = "secret:github"         # leave out for a public repository

[resources.db]                  # values for the recipe's placeholders
url = "secret:billing-db"
```

The next poll deploys the newest stable release. Later edits take effect at the next deployment; `dep deploy billing` starts one right away. Check the file with `dep check billing.toml`.

| Setting | Default | Meaning |
|---|---|---|
| `host` | `"github.com"` | A tenant such as `acme.ghe.com` |
| `tag` | `"v{version}"` | How tags are named |
| `automatic` | `true` | Whether polls deploy; `dep deploy` always works |
| `keep` | `3` | Deployments to keep for rollback |
| `health_timeout`, `release_timeout` | `60`, `600` | Seconds to become healthy, and for the release command |
| `resources.<name>.path` | `C:\apps\<app>\data\<name>` | Where a volume lives; ordinary users must not be able to write to the folder around it |
| `service.account`, `service.password` | an account of its own | Such as `ACME\\svc-billing`; leave the password out for a gMSA |

To run an app as an account you choose, save its password with `dep secret set svc-billing`, add this to the app's settings, and run `dep deploy billing`:

```toml
[service]
account  = "ACME\\svc-billing"     # a local account: ".\\svc-billing"
password = "secret:svc-billing"     # leave out for a gMSA such as ACME\\svc-billing$
```

dep gives the account the right to log on as a service, and access to the app's folder. Administrator accounts are refused, but membership through nested domain groups isn't detected. dep never takes over a service it didn't create.

## The recipe

`score.yaml` follows the [Score](https://score.dev) format. dep refuses what it can't honour instead of ignoring it. Check the file with `dep check score.yaml`.

```yaml
apiVersion: score.dev/v1b1
metadata:
  name: billing
  annotations:
    dep/release-command: ./billing.exe migrate
    dep/tools: node@22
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

- **Volumes** outlive a deployment. The rest of the app's folder is read-only, except the folder in `DATA_DIR`. Files that the first release ships in a volume become its first content.
- **`dep/release-command`** runs before the old version stops, as a one-time service with an account of its own. Make it safe to repeat.
- **`dep/tools`** names runtimes from the server, separated by spaces.
- **To stop the app**, dep sends Ctrl+C and waits 20 seconds before ending it and everything it started.
- **An app that ends by itself** is always restarted, whatever its exit code: after 10 seconds, then 30, then every 60.
- **An app that hangs** is only noticed with a `livenessProbe`, which is optional and looks like the `readinessProbe`. After three failed checks in a row, 10 seconds apart, the app is restarted. Give it a path that only fails when a restart helps, not when a database is down.
- **Without a `readinessProbe`**, an app is healthy once its service has run for 5 seconds.

### Runtimes

An app can bring its runtime in its zip, which needs nothing on the server, or share one that the administrator installs. To share one, prepare it on a Windows PC with internet access, `dep.exe` and [mise](https://mise.jdx.dev), then copy the zip to the server:

```powershell
dep tool download node@22       # on the PC: writes node-22.x.y-windows-x64.zip
dep tool install node           # on the server, in the folder with the zip
```

- mise finds, downloads and checks the tool. Anything in [its registry](https://mise.jdx.dev/registry.html) works if its Windows build has an `.exe` in its folder, `bin` or `Scripts`, also through aqua, such as `aqua:jqlang/jq`.
- `node@22` means the newest installed 22.x at each deployment. A deployment keeps its version, so a rollback brings the old runtime back.
- While a tool is missing, the running version stays, and the new one deploys at a poll after the tool is installed.
- `download` prints the zip's SHA-256, to compare with `Get-FileHash` on the server.

## Operate

| Command | Does |
|---|---|
| `dep status [app]` | Shows what's live, what it can roll back to and what was rejected |
| `dep deploy <app> [version]` | Deploys now; naming a version pins it |
| `dep rollback <app> [version]` | Goes back to a version still on the server, and pins it |
| `dep unpin <app>` | Follows new releases again |
| `dep logs <app>` | Shows the deploy log; the app's own logs are in `C:\apps\<app>\logs` |
| `dep secret set`, `list`, `remove` | Manages encrypted settings |
| `dep tool download`, `install`, `list`, `remove` | Manages runtimes |
| `dep volume import <app> <volume> <folder>` | Fills a new volume with existing data |
| `dep remove <app> [--data]` | Deletes the app's service, deployments and settings; `--data` also deletes its volumes and logs, for good |
| `dep check <file>` | Validates a release zip, a `score.yaml` or a `.toml` |

- A version that fails is skipped until its asset or its settings here change, or you deploy it by name.
- Secrets and tools that something still uses can't be removed.
- Secrets are encrypted for this machine. A running app's are also in plain text in `C:\apps\<app>\service`, which only administrators and that app can read.

- After `dep remove` without `--data`, adding the app again picks its data up.
- Logs start over at 10 MB, and the one before is kept as `.1`.

**To move an existing app here**, set `automatic = false`, stop the old app, import its data with `dep volume import billing uploads D:\old\uploads`, run `dep deploy billing` and remove `automatic = false`.

## Develop

dep is written in [Blood](https://blood-lang.org), which is early pre-alpha. Network traffic goes through Windows' own `curl.exe`, never through Blood's TLS. `src/host.c` is the only C, because Windows calls a service back on threads of its own.

```sh
blood check --all-errors && blood lint src tests && blood test
node tools/comments.mjs
node --test tools/comments.test.mjs
```

A comment is only allowed on a line with a URL. [How dep works](docs/design.md) holds the reasons that code can't show, and where a new feature belongs.
