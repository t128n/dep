---
title: Use a proxy
description: Reach GitHub through an HTTP proxy.
---

Add the proxy to `C:\ProgramData\dep\dep.toml`:

```toml
proxy = "http://proxy.acme.com:8080"
```

It takes effect at the next poll. If the address holds a password, save the whole address as a secret and use `proxy = "secret:proxy"`.

dep ignores the variable `HTTPS_PROXY`, so it behaves the same in your PowerShell and in the background.

## What the proxy must allow

| Repository on | Hosts |
|---|---|
| github.com | `api.github.com`, `release-assets.githubusercontent.com` |
| A tenant | `api.<tenant>.ghe.com`, and the host its release downloads redirect to |

If the proxy inspects HTTPS, its root certificate must be in Windows' machine store.
