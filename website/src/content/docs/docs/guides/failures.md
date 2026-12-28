---
title: When a release fails
description: How dep undoes a failed or interrupted deployment.
---

A deployment has six stages. Your live app keeps running through the first three.

| Stage | What happens | If it fails |
|---|---|---|
| `DownloadBundle` | Downloads the zip and checks its SHA-256 | The live app was never touched |
| `Install` | Unpacks the zip and prepares volumes | The live app was never touched |
| `AfterInstall` | Runs the release command, such as a migration | The live app was never touched |
| `ApplicationStop` | Stops the old version | The old version is started again |
| `ApplicationStart` | Starts the new version | The old version is started again |
| `ValidateService` | Waits until the new version is healthy | The old version is started again |

dep saves each stage before it starts it. After a crash or a power cut, the next poll therefore knows what to undo.

## Bad releases are skipped

If the release itself is at fault, dep remembers it and doesn't try it again. It's tried again when:

- its zip changes,
- the app's settings on the server change, or
- you deploy it by name, with `dep deploy billing 1.5.0`.

If the server or the network is at fault, dep keeps trying, with pauses that grow to 15 minutes.

## Find out what went wrong

```powershell
dep status billing   # what's live and what was rejected
dep logs billing     # what dep did
```

The app's own output is in `C:\apps\billing\logs`.

:::note
Going back restores code, not data. A migration must also work with the previous version of the app.
:::
