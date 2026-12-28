---
title: Share a runtime
description: Install Node.js and other runtimes, also without internet access.
---

An app can bring its runtime in its zip, which needs nothing on the server. Or several apps can share one that you install on the server.

Name it in `score.yaml`:

```yaml
metadata:
  name: billing
  annotations:
    dep/tools: node@22
```

Separate several with spaces.

## Install it

You need a Windows PC with internet access, `dep.exe` and [mise](https://mise.jdx.dev). On the PC:

```powershell
dep tool download node@22
```

This writes a zip such as `node-22.x.y-windows-x64.zip` and prints its SHA-256. Copy the zip to the server, and run this in the same folder:

```powershell
dep tool install node
```

To check the copy, compare the SHA-256 with `Get-FileHash`.

## Versions

- `node@22` means the newest installed 22.x at each deployment.
- A deployment keeps its version, so a rollback brings the old runtime back.
- While a tool is missing, the running version stays. The new one deploys at a poll after you install the tool.

```powershell
dep tool list
dep tool remove node@22.11.0
```

dep refuses to remove a version that a deployment uses.

## Other tools

Anything in [mise's registry](https://mise.jdx.dev/registry.html) works if its Windows build has an `.exe` in its folder, `bin` or `Scripts`. Tools through aqua work too, such as `aqua:jqlang/jq`.
