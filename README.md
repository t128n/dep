# Tagalong

Tagalong deploys tagged GitHub releases to a Windows server. It polls GitHub, so the server needs no open port. Each app runs as a Windows service under its own low-privilege account, and a release that fails its health check is replaced by the previous one.

It's written in [Blood](https://blood-lang.org), which is early pre-alpha. Network traffic goes through Windows' own `curl.exe`, never through Blood's TLS. Try it on a server you can afford to break.

> **Not yet proven on Windows Server 2022.** The end-to-end test in `e2e/run.ps1` covers services, accounts, folder permissions, junctions, DPAPI and the scheduled task, and it hasn't run yet. Don't deploy real apps until the `windows` CI job is green.

## Install

You need Windows Server 2022 and an administrator PowerShell.

1. Download `tagalong-<version>-windows-x64.zip` from this repository's releases, or the artifact of a CI run, and unpack it.
2. Run `.\install.ps1`. It locks down `C:\ProgramData\tagalong`, downloads a pinned WinSW, and starts polling at boot.

Run the same script again to upgrade.

## Add an app

1. Save a read-only token (Contents: read) for the repository:

   ```powershell
   Read-Host -MaskInput | tagalong secret set github   # PowerShell 7
   ```

2. Create `C:\ProgramData\tagalong\apps\billing.toml`:

   ```toml
   host  = "acme.ghe.com"          # default: github.com
   repo  = "acme/billing"
   token = "secret:github"         # leave out for a public repository
   tag   = "v{version}"            # default
   asset = "billing-{version}-windows-x64.zip"

   [resources.db]
   url = "secret:billing-db"

   [resources.uploads]
   path = "D:\\billing\\uploads"   # default: C:\apps\billing\data\uploads
   ```

The next poll deploys the newest stable release. Edits to this file take effect on the next deployment; `tagalong deploy billing` starts one right away.

| Setting | Default | Meaning |
|---|---|---|
| `score` | `"bundled"` | Path of a recipe on the server, for releases without a `score.yaml` |
| `strip` | `0` | Leading folders to drop from paths in the zip |
| `keep` | `3` | Deployments to keep for rollback |
| `health_timeout` | `60` | Seconds an app has to become healthy |
| `release_timeout` | `600` | Seconds the release command may take |
| `automatic` | `true` | Whether polls deploy; `tagalong deploy` works either way |
| `allow_missing_digest` | `false` | Accept an asset that GitHub has no SHA-256 for |

## The recipe

`score.yaml` follows the [Score](https://score.dev) format:

```yaml
apiVersion: score.dev/v1b1
metadata:
  name: billing
  annotations:
    tagalong/release-command: ./billing.exe migrate
containers:
  app:
    image: "."                    # the files in the zip
    command: [./billing.exe]
    variables:
      DATABASE_URL: ${resources.db.url}
    volumes:
      uploads: { source: "${resources.uploads}" }
    readinessProbe:
      httpGet: { path: /health, port: 8080 }
resources:
  db: { type: postgres }
  uploads: { type: volume }
```

- **Volumes** are folders that outlive a deployment. Everything else in the app folder is read-only. Apps can also write to the folder in `DATA_DIR`. If the first release ships files in a volume's folder, they become its first content.
- **The release command** runs before the old version stops, under its own low-privilege account. It can run more than once, so make it safe to repeat. Rollback restores code, not data, so migrations must work with the previous version too.
- **Without a `readinessProbe`**, an app counts as healthy once its service has run for 5 seconds.
- Tagalong refuses Score features it can't honour, such as CPU limits and `livenessProbe`. Check a file with `tagalong check score.yaml`.

## Move an existing app

Tagalong creates every volume itself, so it won't adopt a folder that's already there. Copy the data in before the first deployment:

1. Add the app's `.toml` with `automatic = false`.
2. Stop the old app.
3. Run `tagalong import billing uploads D:\old\uploads`. It copies and compares every file, and leaves the original alone.
4. Run `tagalong deploy billing`, check the app, and remove `automatic = false`.

A custom `path` must sit in a folder that ordinary users can't write to.

## Publish releases

Any release works if it has a semver tag, a Windows zip and a recipe in the zip or on the server. For Go and npm repositories, [the shared workflow](docs/releasing.md) builds one.

## Commands

Run `tagalong help` for all of them. The most useful:

```powershell
tagalong status
tagalong deploy billing          # newest release, and resume automatic deploys
tagalong deploy billing 0.2.0    # this version, and stay on it
tagalong rollback billing        # previous deployment, and stay on it
tagalong unpin billing           # resume automatic deploys
tagalong logs billing            # deploy log; app output is in C:\apps\billing\logs
```

`C:\apps\billing\current` points at the live deployment. A version that fails is recorded and skipped until its asset changes or you deploy it by name.

## Security

- Anyone who can publish a release in the repository can run code on the server. Protect the default branch and tags.
- The digest check catches a damaged or swapped download, not a compromised repository.
- Secrets are encrypted with DPAPI for this machine, and only administrators can read the files. WinSW needs them in plain text, so each deployment's service folder holds them, readable by administrators and that app.

## Develop

```sh
blood check && blood test          # Linux, macOS or Windows
node --test pack/pack.test.mjs
```

`e2e/run.ps1` installs Tagalong and walks it through real deployments, crashes and rollbacks. It changes the machine, so CI runs it on a throwaway Windows Server 2022.

| File | Holds |
|---|---|
| `src/releases.blood` | Which release to deploy (pure) |
| `src/score.blood`, `src/config.blood` | The two input files |
| `src/engine.blood` | Deploy stages, crash recovery, rollback |
| `src/fetch.blood`, `src/platform.blood` | curl and Windows, behind services that tests replace |
