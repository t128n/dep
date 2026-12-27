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

**App data**

- A volume is built under another name and renamed when it's complete. After that, dep never writes to it.
- `grant` is only for a folder dep has just made. An app could have swapped an older one for a link.
- Links in a deployment are removed before its folder is deleted, and nothing is deleted if that fails.
- `data` itself isn't writable for the app, so it can't replace a volume with a link.

**Services**

- dep only touches services that run something from the app's own folder.
- A password that can't be opened stops a switch, but not the way back. Windows still has the password if the account is the same, and `preflight` insists on the old one if it isn't.
- The release command is a service too, so it never has the agent's rights. NSSM is set to stop when its program ends, and Windows then holds the exit code.
- A service keeps its name for good. Only what it runs changes, and only while it's stopped.
- An app counts as healthy only while its service runs. Another program on the port could answer for it.

**Tools**

- mise does all resolving, downloading and checking, and only on the PC. The server never runs mise.
- A tool is unpacked where only administrators can open it, opened for reading and then renamed, so a half-installed one is never used.
- A deployment records the exact versions it runs with, and those can't be removed.

**Secrets**

- Secrets go through stdin, because other users can read command lines.
- A service's registry key is locked before anything is written to it, and folders before anything is put in them.
- PowerShell gets its input as base64 JSON, so no value is parsed as code or changed by the code page.
- `secedit` works in dep's own folder, because others can write to the shared temporary one.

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
| `tool download <tool> <version>`, `tool install <tool>`, `tool remove <tool>`, `secret set <name> <value>`, `secret list`, `secret remove <name>` | Runs the command, with `<version>` as mise's answer |
| `holds <path> <text>` | Checks that a file contains a text |
| `fail glitch <op> <n>` | The nth call of a Windows operation fails |
| `fail cut <op> <n>` | The same, and everything fails until `reboot` |

Paths start with `home`, `apps` or `sim`, which holds GitHub and the services. `sim/<name>.state` without a `.json` beside it is someone else's service. `sim/disk-full` makes copying `b.txt` fail, and `sim/stuck` makes deleting deployments fail.
