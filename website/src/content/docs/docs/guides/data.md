---
title: Keep data
description: Volumes, the release command and moving an existing app.
---

Each version gets a new folder, and the app can't write to it. What must outlive a version goes into a **volume**.

```yaml
containers:
  app:
    image: "."
    command: [./billing.exe]
    volumes:
      uploads: { source: "${resources.uploads}" }
resources:
  uploads: { type: volume }
```

The app sees its volume as the folder `uploads` next to its files. Files that the first release ships in that folder become the volume's first content. After that, dep never writes to it.

For files that don't belong to a volume, the app can use the folder in the variable `DATA_DIR`. It outlives versions too.

## Put a volume on another drive

Set its path in the [app's settings](../../reference/app-settings/) before the first deployment:

```toml
[resources.uploads]
path = "D:\\data\\billing\\uploads"
```

Ordinary users must not be able to write to the folder around it.

## Run a migration

```yaml
metadata:
  name: billing
  annotations:
    dep/release-command: ./billing.exe migrate
```

The release command runs before the old version stops, with an account of its own. If it fails, the old version just keeps running. Make it safe to repeat, and make sure that the old version works with the changed data.

## Move an existing app to dep

1. Add the app's settings with `automatic = false`.
2. Stop the old app.
3. Import its data:

   ```powershell
   dep volume import billing uploads D:\old\uploads
   ```

4. Run `dep deploy billing`.
5. Remove `automatic = false`.

The import copies the data. It never overwrites a volume.
