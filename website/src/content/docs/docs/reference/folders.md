---
title: Folders and services
description: Where dep keeps everything on the server.
---

## dep's folder

`C:\ProgramData\dep` is always here. Only administrators can open it.

| Path | Holds |
|---|---|
| `dep.toml` | [Server settings](../server-settings/) |
| `apps\<app>.toml` | [App settings](../app-settings/) |
| `bin\dep.exe` | dep itself |
| `logs\<app>.log` | What dep did for an app |
| `secrets\` | Encrypted secrets |
| `state\` | What's live, pinned or rejected. Don't edit it |
| `tools\` | Installed runtimes |

## An app's folder

`C:\apps\<app>`, or another place with [`apps_folder`](../server-settings/). Only administrators and the app can open it.

| Path | Holds |
|---|---|
| `deployments\<number>` | One folder per version. The app can't change it |
| `data\<volume>` | Volumes |
| `logs\` | What the app and its release command print |
| `service\` | The program and settings of the app's service |

## Services

| Service | Runs |
|---|---|
| `dep` | dep, which polls GitHub |
| `dep-<app>` | An app |
| `dep-<app>-release` | An app's release command |

dep never takes over a service that it didn't create.
