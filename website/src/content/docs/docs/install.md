---
title: Install dep
description: Install or upgrade dep on a Windows server.
---

You need Windows Server 2022 and an administrator PowerShell.

1. Download `dep.exe` from a release of the dep repository.

2. Run it:

   ```powershell
   .\dep.exe install
   ```

Or, if the server has [mise](https://mise.jdx.dev), let it download dep and run it once:

```powershell
mise x github:t128n/dep@latest -- dep install
```

By default, mise ignores a release until it is 24 hours old. To install a newer one, name its version instead of `latest`, such as `github:t128n/dep@0.7.0`.

Either way, dep locks down `C:\ProgramData\dep`, copies itself there, adds itself to the `PATH`, and starts polling as the Windows service `dep`. It starts again at every boot.

Open a new PowerShell and check it:

```powershell
dep --version
Get-Service dep
```

## Choose where apps live

Apps go to `C:\apps`. To use another drive, create `C:\ProgramData\dep\dep.toml` before you deploy the first app:

```toml
apps_folder = "D:\\apps"
```

You can't change it for an app that dep has already deployed. All of dep's own settings are in [Server settings](../reference/server-settings/).

## Upgrade

Run the new `dep.exe install`, or the same mise command again. Your apps keep running. Each app switches to the new version of dep's service host at its next deployment.

## Next

[Deploy your first app](../first-app/), or [set up a proxy](../guides/proxy/) if the server can't reach GitHub directly.
