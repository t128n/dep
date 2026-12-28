---
title: What dep does
description: dep keeps apps on a Windows server at their newest GitHub release.
---

dep keeps apps on a Windows server at their newest GitHub release. It polls for releases, runs each app as a Windows service, and brings the old version back when a new one fails.

:::note[Early version]
Every change to dep is tested on Windows Server 2022, but it hasn't run real apps for long yet. Try it with an unimportant one first.
:::

You install one file, `dep.exe`. There's no agent to pair, no port to open and no service wrapper to download.

## Who decides what

| Where | Decides | Written by |
|---|---|---|
| The release | Which version exists, and its files | The app's pipeline |
| [`score.yaml`](reference/score/) in the zip | How the app runs: command, health check, volumes, migration, runtimes | The app's developers |
| [`<app>.toml`](reference/app-settings/) on the server | Which repository to follow, and the account, paths and secrets here | The server's administrator |

`score.yaml` can't choose an account or a path, because then whoever publishes a release could.

## What dep doesn't do

- **Build apps** or install their packages. The zip brings those.
- **Avoid downtime.** An app is down for the seconds between stopping the old version and starting the new one.
- **Undo changes to data.** Going back restores code, so a migration must also work with the previous version.
- **Route traffic**, issue certificates, balance load, or deploy to several servers together.
- **Protect against a compromised repository.** Whoever can publish a release can run code on the server.

## Start here

1. [Install dep](install/)
2. [Deploy your first app](first-app/)
