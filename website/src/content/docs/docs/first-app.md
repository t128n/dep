---
title: Deploy your first app
description: Publish a release and let dep deploy it.
---

This guide deploys an app called `billing` from the repository `acme/billing`. Replace both with your own.

## 1. Describe the app

Add `score.yaml` to your repository. It says how to run the app:

```yaml
apiVersion: score.dev/v1b1
metadata:
  name: billing
containers:
  app:
    image: "."
    command: [./billing.exe]
    readinessProbe:
      httpGet: { path: /health, port: 8080 }
```

`image: "."` means the files in the zip. If the app has no health endpoint, leave out `readinessProbe`. dep then checks that the app keeps running for 5 seconds.

## 2. Publish a release

Pack the app and `score.yaml` into a zip, check it, and attach it to a GitHub release with a version tag:

```powershell
Compress-Archive billing.exe, score.yaml billing-1.0.0-windows-x64.zip
dep check billing-1.0.0-windows-x64.zip
gh release create v1.0.0 billing-1.0.0-windows-x64.zip --generate-notes
```

Your pipeline can do this for you. See [Publish a release](../guides/releases/).

## 3. Save a token

For a private repository, create a fine-grained GitHub token with read access to the repository's **Contents**. Then save it on the server, in an administrator PowerShell 7:

```powershell
Read-Host -MaskInput | dep secret set github
```

For a public repository, skip this step.

## 4. Add the app to the server

Create `C:\ProgramData\dep\apps\billing.toml`:

```toml
repo  = "acme/billing"
asset = "billing-{version}-windows-x64.zip"
token = "secret:github"   # leave out for a public repository
```

The name of the file is the name of the app.

## 5. Watch it deploy

The next poll deploys the newest stable release. To start it right away:

```powershell
dep deploy billing
dep status billing
```

The app now runs as the Windows service `dep-billing`. If it doesn't, `dep logs billing` says why.

## Next

- Tag `v1.0.1` and publish it. The server picks it up by itself.
- [Pass secrets](../guides/secrets/) such as a database address to the app.
- [Keep uploads and other data](../guides/data/) between versions.
- Learn [what happens when a release fails](../guides/failures/).
