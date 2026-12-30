# How dep works

A `Session` is an app and its state, held under the app's lock. It runs one `Operation` at a time, a deploy or a rollback, which ends live on its target or back where it began.

| File in `src/` | Holds |
|---|---|
| `session.blood` | What a poll, deploy, rollback and unpin decide |
| `build.blood`, `volumes.blood` | Everything before the live app stops |
| `switch.blood` | Stop, start, check, undo and pruning |
| `config.blood`, `recipe.blood` | The server's settings and `score.yaml` |
| `github.blood`, `releases.blood` | The release list, and which release to run |
| `tools.blood`, `secrets.blood` | What `dep tool` and `dep secret` manage, and who uses it |
| `host.blood`, `host.c` | `dep host`, which Windows starts to run an app or dep itself |
| `remove.blood`, `settings.blood` | `dep remove`, and dep's own settings |
| `windows.blood`, `network.blood` | The services that reach outside, and `powershell.blood` behind the first |

## Where a new feature belongs

- **What the app is** goes into `score.yaml`: anything that's the same on every server. **Where and as whom it runs** goes into the app's settings, because whoever can publish a release must never choose an account, a path or a secret.
- **Settings are policy, state is what happened.** `automatic` is a setting. A pin is state: only naming a version or a rollback sets it, and only `unpin` or a plain `deploy` clears it.
- **Commands about an app** are plain verbs. **Commands about a thing** are `dep <thing> <verb>`, in the singular, and what can be added can be listed and removed. Nothing in use can be removed.
- **The server only receives.** Building, resolving versions and choosing tools happen elsewhere.
- **One way to do each thing.** A second way needs a user who can't use the first.

## Rules to keep

Breaking one of these can lose data, leak a secret or leave an app down.

**Crashes**

- A stage is saved before its work starts, so a crash is always found at or before the damage.
- A rejection is saved before undoing, because undoing can fail for the same reason. If the save fails, undoing still goes ahead.
- The end of an operation is saved before the cleanup. Otherwise a cleanup that keeps failing restarts the app at every poll.
- `Error.Release` rejects a version for good. Use it only when trying again can't help.

**Deployments**

- Each version is kept once. A copy of the live version would push out the one to go back to.

**Saved state**

- A field added to a saved struct needs a default, so that files from before it still load. A test holds files from 0.7.0. Anything else needs a new schema and code that converts the old one.
- `remove` deletes the app's settings last. Without them, it couldn't be run again after a crash.
- `remove --data` leaves deleting to `rd`, which removes a link without following it. An app can put links in its volumes.

**App data**

- A volume is built under another name and renamed when it's complete. After that, dep never writes to it.
- `grant` is only for a folder dep has just made. An app could have swapped an older one for a link.
- Links in a deployment are removed before its folder is deleted, and nothing is deleted if that fails.
- `data` itself isn't writable for the app, so it can't replace a volume with a link.

**Services**

- dep only touches services that run something from the app's own folder.
- A password that can't be opened stops a switch, but not the way back. Windows still has the password if the account is the same, and `preflight` insists on the old one if it isn't.
- The release command is a service too, so it never has dep's rights. The host passes its exit code to Windows.
- Each service runs its own copy of `dep.exe`. Windows locks a running program, so a shared one would block upgrades.
- The host runs as the app's account, so it can do nothing that the app can't.
- An app is started suspended and put in a job first, so nothing it starts can outlive its service.
- The host counts failed liveness checks only after the first good one, or after `health_timeout`. Otherwise it would restart an app that starts slowly, over and over.
- A service is disabled before it's stopped, and enabled once it's complete. Windows restarts a crashed app up to 60 seconds later, and that must not happen in the middle of a switch.
- A new service is created disabled, because it runs as LocalSystem until it has its account. WMI refuses accounts without a password, so `sc.exe` sets those. WMI sets the others, because a command line would show the password.
- A hung app stops with an error, so Windows restarts it like one that crashed.
- The host catches Ctrl+C in a handler instead of ignoring it, because the app would inherit ignoring it.
- A service keeps its name for good. Only what it runs changes, and only while it's stopped.
- An app counts as healthy only while its service runs. Another program on the port could answer for it.

**Tools**

- mise does all resolving, downloading and checking, and only on the PC. The server never runs mise.
- A tool is unpacked where only administrators can open it, opened for reading and then renamed, so a half-installed one is never used.
- A deployment records the exact versions it runs with, and those can't be removed.

**Secrets**

- Secrets go through stdin, because other users can read command lines.
- A folder is locked before anything is put in it. Users can still see that dep's folder and the apps folder exist, but not what's in them, because Node.js looks at every folder above its script.
- The file a host reads holds the app's secrets, but never its account's password.
- curl gets the token and the proxy through stdin too, and nothing from the environment.
- PowerShell gets its input as base64 JSON, so no value is parsed as code or changed by the code page.
- `secedit` works in dep's own folder, because others can write to the shared temporary one.

## What the tests prove

| Test | Covers |
|---|---|
| `model_tests.blood` | A model of deploying, rolling back and undoing, with a failure, a kill or a power cut possible at every step. Blood's `verify` explores every state it can reach, so this holds for any number of crashes |
| `faults_tests.blood` | The real code, failing at every operation in turn, then at every pair. After each one, its state must be one that the model has |
| `explore_tests.blood` | The real code in long random histories |

They prove nothing about Windows itself. The PowerShell, `host.c`, curl and GitHub are replaced here, and only `e2e/run.ps1` runs them. Settings, tools, imports and `dep remove` aren't in the model either.

If you change the steps in `switch.blood` or `build.blood`, change the model too. `faults_tests.blood` fails if they differ in a way that matters. If you add a rule to the model, add a bug that breaks it to the last test there.

## Random deployments

`tests/explore_tests.blood` plays random releases, commands, failures and power cuts, and checks after each one that the saved state matches what runs, that a live app is healthy, and that its data is still there. A failure prints its seed and every step. Repeat it with `blood test -k explore --seed <seed>`.

## Deployment tests

`tests/harness.blood` replaces Windows and GitHub. A test is a script with one step per line, and `=> text` checks how the outcome starts.

| Step | Does |
|---|---|
| `publish <version> <status> [files]` | Releases a zip whose health check answers `<status>` |
| `withdraw <version>` | Removes a release |
| `poll`, `deploy [version]`, `rollback [version]`, `unpin`, `import <folder>` | Runs the command |
| `config <TOML>` | Rewrites the app's settings |
| `app <version>` | Checks what the running service serves; `nothing` when it's down |
| `file <path> = <text>`, `lacks <path> <text>`, `no <path>` | Checks a file |
| `write <path> <text>`, `remove <path>` | Changes a file |
| `remove-app [--data]`, `check <path>` | Runs `dep remove billing` or `dep check` |
| `tool download <tool> <version>`, `tool install <tool>`, `tool remove <tool>`, `secret set <name> <value>`, `secret list`, `secret remove <name>` | Runs the command, with `<version>` as mise's answer |
| `holds <path> <text>` | Checks that a file contains a text |
| `rejections <count>` | Checks how many rejections the state holds |
| `fail glitch <op> <n>` | The nth call of a Windows operation fails |
| `fail cut <op> <n>` | The same, and everything fails until `reboot` |

Paths start with `home`, `apps` or `sim`, which holds GitHub and the services. `sim/rate-limit` makes GitHub answer 429 and ask to wait that many seconds. `sim/<name>.state` without a `.json` beside it is someone else's service. `sim/disk-full` makes copying `b.txt` fail, and `sim/stuck` makes deleting deployments fail.
