---
title: Remove an app
description: Stop managing an app, with or without its data.
---

```powershell
dep remove billing
```

This deletes the app's service, its deployments and its settings. **Its volumes and logs stay.** If you add the app again, it picks its data up.

To delete the data too:

```powershell
dep remove billing --data
```

:::danger
`--data` deletes the volumes for good, without asking again.
:::

If a removal is interrupted, run the same command again.
