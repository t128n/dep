---
title: Health and restarts
description: How dep checks an app, restarts it and stops it.
---

## During a deployment

dep calls the `readinessProbe` in `score.yaml` until it answers with a status from 200 to 399. The app has 60 seconds, which you can change with `health_timeout` in the [app's settings](../../reference/app-settings/).

```yaml
readinessProbe:
  httpGet: { path: /health, port: 8080 }
```

Without a `readinessProbe`, an app is healthy once its service has run for 5 seconds.

## Afterwards

**An app that ends by itself is always restarted**, whatever its exit code: after 10 seconds, then 30, then every 60. You don't need to set this up.

**An app that hangs looks like an idle one from outside.** If yours has a suitable endpoint, add a `livenessProbe`:

```yaml
livenessProbe:
  httpGet: { path: /live, port: 8080 }
```

dep checks it every 10 seconds, and restarts the app after three failures in a row. Slow starts don't count until `health_timeout` is over.

:::tip
Pick a path that only fails when a restart helps. If it also fails when the database is down, dep restarts a healthy app again and again.
:::

## Stopping

dep sends Ctrl+C and waits 20 seconds. Then it ends the app and everything the app started.

## Logs

What the app prints goes to `C:\apps\<app>\logs`. A log starts over at 10 MB, and the one before is kept as `.1`.
