---
title: App settings
description: Every setting in an app's .toml file.
---

Each app has a file on the server, `C:\ProgramData\dep\apps\<app>.toml`.

```toml
repo  = "acme/billing"
asset = "billing-{version}-windows-x64.zip"
token = "secret:github"

[resources.db]
url = "secret:billing-db"

[service]
account  = "ACME\\svc-billing"
password = "secret:svc-billing"
```

| Setting | Default | Meaning |
|---|---|---|
| `repo` | required | The repository to follow, as `owner/name` |
| `asset` | required | The name of the zip, with `{version}` in place of the version |
| `token` | none | A GitHub token, for private repositories |
| `host` | `"github.com"` | A tenant such as `acme.ghe.com` |
| `tag` | `"v{version}"` | How tags are named |
| `automatic` | `true` | Whether polls deploy. `dep deploy` always works |
| `keep` | `3` | Deployments to keep for a rollback |
| `health_timeout` | `60` | Seconds a new version has to become healthy |
| `release_timeout` | `600` | Seconds the release command has |
| `resources.<name>.path` | `C:\apps\<app>\data\<name>` | Where a [volume](../../guides/data/#put-a-volume-on-another-drive) lives |
| `resources.<name>.<key>` | none | The value for `${resources.<name>.<key>}` in `score.yaml` |
| `service.account`, `service.password` | an account of its own | [Another account](../../guides/accounts/) for the app |

`token`, `service.password` and the values under `resources` can be `"secret:<name>"`, which reads a [secret](../../guides/secrets/).

Changes take effect at the next deployment. To apply them now, run `dep deploy <app>`. Check the file with `dep check <app>.toml`.
