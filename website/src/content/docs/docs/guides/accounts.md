---
title: Choose an account
description: Run an app as a local, domain or managed service account.
---

By default, each app runs with an account of its own, `NT SERVICE\dep-<app>`. It can read the app's files, write to its volumes, and do little else.

If the app needs another account, for example to reach a file share:

1. Save its password in an administrator PowerShell 7:

   ```powershell
   Read-Host -MaskInput | dep secret set svc-billing
   ```

2. Add it to `C:\ProgramData\dep\apps\billing.toml`:

   ```toml
   [service]
   account  = "ACME\\svc-billing"
   password = "secret:svc-billing"
   ```

3. Apply it:

   ```powershell
   dep deploy billing
   ```

dep gives the account the right to log on as a service, and access to the app's folder.

| Kind | `account` | `password` |
|---|---|---|
| Domain | `"ACME\\svc-billing"` | `"secret:svc-billing"` |
| Local | `".\\svc-billing"` | `"secret:svc-billing"` |
| Group managed (gMSA) | `"ACME\\svc-billing$"` | Leave it out |

:::caution
dep refuses administrator accounts. It can't detect one that is an administrator only through nested domain groups.
:::
