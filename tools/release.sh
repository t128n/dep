#!/bin/sh
set -eu
if [ -z "${PREBUILT:-}" ]; then echo "dep.exe is built and tested on Windows; merge the release pull request instead" >&2; exit 1; fi
if ! grep -aqF "$REL_VERSION" "$PREBUILT/dep.exe"; then echo "$PREBUILT/dep.exe isn't dep $REL_VERSION" >&2; exit 1; fi
mkdir -p dist
cp "$PREBUILT/dep.exe" dist/
