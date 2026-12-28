---
title: Roll back and pin
description: Go back to an earlier version and stay there.
---

Go back to the version before the live one, or name one:

```powershell
dep rollback billing
dep rollback billing 1.3.2
```

`dep status billing` lists the versions that are still on the server. dep keeps three, which you can change with `keep` in the [app's settings](../../reference/app-settings/).

## Pins

After a rollback, the app is **pinned**: it stays on that version, and new releases don't deploy. Deploying a version by name pins it too:

```powershell
dep deploy billing 1.5.0-beta.1
```

To follow new releases again:

```powershell
dep unpin billing
```

`dep deploy billing` without a version also ends the pin, and deploys the newest stable release right away.

## Deploy only by hand

To stop automatic deployments for good, set this in the app's settings:

```toml
automatic = false
```

`dep deploy` still works.
