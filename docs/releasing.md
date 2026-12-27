# Publish releases for dep

The shared workflow builds a Go or npm repository on Windows, zips it with a recipe and publishes the release. First allow its use here: **Settings → Actions → General → Access → Accessible from repositories owned by the user**.

```yaml
on:
  push:
    tags: ["v[0-9]+.[0-9]+.[0-9]+"]
permissions: { contents: write }
jobs:
  release:
    uses: t128n/deploy/.github/workflows/release-app.yml@main   # pin a commit SHA
    with: { app: billing, tag: "${{ github.ref_name }}" }
```

A repository without a `score.yaml` gets a minimal one:

| Found | Build | Start |
|---|---|---|
| `mise.toml` with a `build` task | `mise run build`, which must fill `dist/` | your `score.yaml` |
| `go.mod` | `go build` for Windows, without cgo | `./billing.exe` |
| `package-lock.json` | `npm ci`, `npm run build`, `npm prune` | `scripts.start`, if it's `node <file>` |

npm apps carry the Node they were built with, unless their `score.yaml` lists `node` under [`dep/tools`](../README.md#install-tools-without-internet-access). The workflow doesn't install mise, so call the `pack` action from your own job for it.

[Sweet Release](https://github.com/chattocorp/sweet-release) turns change notes into versions and tags, and merging its release PR then deploys the app. Its tags don't start other workflows by default, so publish in the same run. It had no license file in December 2026; clear that before company use.

```yaml
jobs:
  tag:   # after your check job, on pushes to main
    permissions: { contents: write }
    uses: chattocorp/sweet-release/.github/workflows/tag.yml@<commit-sha>
  release:
    needs: tag
    if: needs.tag.outputs.tags != '[]'
    strategy: { matrix: { release: "${{ fromJSON(needs.tag.outputs.tags) }}" } }
    permissions: { contents: write }
    uses: t128n/deploy/.github/workflows/release-app.yml@main
    with: { app: billing, tag: "${{ matrix.release.tag }}", ref: "${{ matrix.release.commit }}" }
```

A `ghe.com` tenant can't see this repository. Copy it into the tenant and change `t128n/deploy` in the workflows. This is untested.
