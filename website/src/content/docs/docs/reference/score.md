---
title: score.yaml
description: What dep supports in score.yaml.
---

`score.yaml` is at the top of the zip and says how to run the app. It follows the [Score](https://score.dev) format. dep refuses what it can't honour instead of ignoring it.

```yaml
apiVersion: score.dev/v1b1
metadata:
  name: billing
  annotations:
    dep/release-command: ./billing.exe migrate
    dep/tools: node@22
containers:
  app:
    image: "."
    command: [./billing.exe]
    args: [--port, "8080"]
    variables:
      DATABASE_URL: "${resources.db.url}"
    volumes:
      uploads: { source: "${resources.uploads}" }
    readinessProbe:
      httpGet: { path: /health, port: 8080 }
    livenessProbe:
      httpGet: { path: /live, port: 8080 }
resources:
  db: { type: postgres }
  uploads: { type: volume }
```

| Key | Meaning |
|---|---|
| `apiVersion` | Always `score.dev/v1b1` |
| `metadata.name` | The app's name |
| `dep/release-command` | A command that runs before the old version stops, such as [a migration](../../guides/data/#run-a-migration) |
| `dep/tools` | [Runtimes](../../guides/runtimes/) from the server, separated by spaces |
| `containers` | Exactly one, with any name |
| `image` | Always `"."`, the files in the zip |
| `command`, `args` | The program and its arguments. `./` means the zip's folder |
| `variables` | Environment variables. Values must be text, so put numbers in quotes |
| `volumes` | [Folders that outlive a version](../../guides/data/) |
| `readinessProbe` | Tells dep when a new version is healthy |
| `livenessProbe` | Optional. Tells dep when to [restart a hung app](../../guides/health/#afterwards) |
| `resources` | What the app needs from the server. The [app's settings](../app-settings/) fill it in |

Probes support `httpGet` with a `path` and a `port`, over HTTP on the server itself.

Check the file with `dep check score.yaml`.
