---
dep: fix
---

Stop starting PowerShell at every poll. The polling service now opens a secret, such as an app's GitHub token, once, and again only after `dep secret set` changes it.
