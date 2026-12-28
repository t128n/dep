---
title: Commands
description: Every dep command.
---

Run these in an administrator PowerShell.

| Command | Does |
|---|---|
| `dep install` | Installs or upgrades dep, and starts polling |
| `dep status [app]` | Shows what's live, what it can roll back to and what was rejected |
| `dep deploy <app> [version]` | Deploys now; naming a version pins it |
| `dep rollback <app> [version]` | Goes back to a version still on the server, and pins it |
| `dep unpin <app>` | Follows new releases again |
| `dep logs <app>` | Shows the end of the deploy log |
| `dep poll [app]` | Polls once, for one app or all |
| `dep check <file>` | Validates a release zip, a `score.yaml` or a `.toml` |
| `dep remove <app> [--data]` | Deletes the app's service, deployments and settings; `--data` also deletes its volumes and logs, for good |
| `dep secret set <name>` | Encrypts a secret read from standard input |
| `dep secret list` | Shows the secrets' names and who uses them |
| `dep secret remove <name>` | Removes a secret that nothing uses |
| `dep tool download <tool>` | On a PC with mise: packs a runtime into a zip |
| `dep tool install <tool>` | On the server: installs a runtime from its zip |
| `dep tool list` | Shows the installed runtimes and who uses them |
| `dep tool remove <tool>@<version>` | Removes a version that no deployment uses |
| `dep volume import <app> <volume> <folder>` | Fills a new volume with existing data |

`dep run` and `dep host` also exist. Windows starts them, and you don't need them.
