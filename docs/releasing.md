# Publish releases for Tagalong

The shared workflow builds a Go or npm repository on Windows, zips it with a recipe and publishes the release. This repository is private, so first allow its use: **Settings → Actions → General → Access → Accessible from repositories owned by the user**.

## From a tag

```yaml
name: Release
on:
  push:
    tags: ["v[0-9]+.[0-9]+.[0-9]+"]
permissions:
  contents: write
jobs:
  release:
    uses: t128n/deploy/.github/workflows/release-app.yml@main
    with:
      app: billing
      tag: ${{ github.ref_name }}
```

Pin `@main` to a commit SHA once you depend on it. The workflow builds without a write token, and a second job publishes the zip.

The zip is named `billing-0.2.0-windows-x64.zip`. If the repository has no `score.yaml`, the workflow writes a minimal one from what it finds:

| Found | Build | Start |
|---|---|---|
| `mise.toml` with a `build` task | `mise run build`, which must fill `dist/` | your `score.yaml` |
| `go.mod` | `go build` for Windows, without cgo | `./billing.exe` |
| `package-lock.json` | `npm ci`, `npm run build`, `npm prune` | `scripts.start`, if it's `node <file>` |

npm apps carry the Node they were built with. The mise build needs a step that installs mise, so call the `pack` action from your own job for it.

## With Sweet Release

[Sweet Release](https://github.com/chattocorp/sweet-release) turns change notes into versions, changelogs and tags. Merging its release PR then deploys the app. Its tags don't start other workflows by default, so publish in the same run:

```yaml
jobs:
  # Your check job goes above.
  tag:
    needs: check
    if: github.event_name == 'push' && github.ref == 'refs/heads/main'
    permissions: { contents: write }
    uses: chattocorp/sweet-release/.github/workflows/tag.yml@<commit-sha>
  release:
    needs: tag
    if: needs.tag.outputs.tags != '[]'
    strategy:
      matrix: { release: "${{ fromJSON(needs.tag.outputs.tags) }}" }
    permissions: { contents: write }
    uses: t128n/deploy/.github/workflows/release-app.yml@main
    with:
      app: billing
      tag: ${{ matrix.release.tag }}
      ref: ${{ matrix.release.commit }}
```

Sweet Release has no license file as of December 2026, so clear that with its authors before company use.

## On ghe.com

A data-residency tenant can't see this repository on github.com. Copy it into the tenant and change `t128n/deploy` in the workflows. This setup is untested.
