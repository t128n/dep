---
title: Server settings
description: Every setting in dep.toml.
---

dep's own settings are in `C:\ProgramData\dep\dep.toml`. The file is optional, and changes take effect at the next poll.

```toml
apps_folder = "D:\\apps"
proxy = "http://proxy.acme.com:8080"
poll_seconds = 60
```

| Setting | Default | Meaning |
|---|---|---|
| `apps_folder` | `"C:\\apps"` | Where deployments, logs and volumes go. Set it before the first deployment |
| `proxy` | none | An [HTTP proxy](../../guides/proxy/) for GitHub, or `"secret:<name>"` |
| `poll_seconds` | `60` | Seconds between polls, from 10 to 86400 |

Check the file with `dep check C:\ProgramData\dep\dep.toml`.
