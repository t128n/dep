---
title: Publish a release
description: What a release must look like, with pipelines for Node.js and Go.
---

dep runs what a release brings, and doesn't care how you built it.

- **A published GitHub release** with a semver tag such as `v1.4.0`. A prerelease is only deployed by name.
- **One zip** with the name from the app's settings, such as `billing-1.4.0-windows-x64.zip`. GitHub adds its SHA-256, and dep refuses a download that doesn't match.
- **`score.yaml` at the top of the zip.**
- **Everything the app needs**, packages included. Only the [runtimes](../runtimes/) named in `dep/tools` come from the server.
- **No links or unsafe paths**, no two paths that differ only in case, and at most 1 GiB, zipped or per file.

Check a zip before you publish it. This works on any Windows PC:

```powershell
dep check billing-1.4.0-windows-x64.zip
```

## Node.js

Build on Windows x64, because packages with native code install files for one platform. Use the same major version of Node as in `dep/tools`.

```yaml
on:
  push:
    tags: ["v*"]
permissions: { contents: write }
jobs:
  release:
    runs-on: windows-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with: { node-version: 22 }
      - run: npm ci
      - run: npm run build
      - run: npm prune --omit=dev
      - run: Compress-Archive dist, node_modules, package.json, score.yaml "billing-$($env:GITHUB_REF_NAME.TrimStart('v'))-windows-x64.zip"
      - run: gh release create $env:GITHUB_REF_NAME (Get-Item *.zip) --verify-tag --generate-notes
        env: { GH_TOKEN: "${{ github.token }}" }
```

## Go

Packages are compiled in, so the zip only needs the program and `score.yaml`. `GOOS=windows go build` works on any system.
