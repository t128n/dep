---
title: Pass secrets
description: Store tokens and passwords encrypted, and pass them to an app.
---

Save a secret on the server, in an administrator PowerShell 7:

```powershell
Read-Host -MaskInput | dep secret set billing-db
```

dep reads it from standard input, because other users can see command lines.

## Give it to the app

In `score.yaml`, the developers say which value the app needs:

```yaml
containers:
  app:
    image: "."
    command: [./billing.exe]
    variables:
      DATABASE_URL: "${resources.db.url}"
resources:
  db: { type: postgres }
```

In the app's settings, the administrator says what it is on this server:

```toml
[resources.db]
url = "secret:billing-db"
```

Values without `secret:` are used as they are.

## Change or remove a secret

Set it again to change it, then run `dep deploy billing` so that the app gets the new value.

A version keeps the values it was deployed with. If you go back to an older version after you changed a secret, that version starts with the old value. Run `dep deploy billing <version>` instead of `dep rollback` to give it the new one.

```powershell
dep secret list
dep secret remove billing-db
```

`list` shows names and who uses them, never values. dep refuses to remove a secret that something still uses.

## How safe is it?

Secrets are encrypted for this machine. The app must be able to read its own, so a running app's are also in plain text in `C:\apps\<app>\service`. Only administrators and that app can open this folder. dep keeps the same values for each version it can go back to in `C:\ProgramData\dep\state`, which only administrators can open.
