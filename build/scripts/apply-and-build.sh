#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/upstream/source.lock"
VERSION="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$LOCK")"
SOURCE="$ROOT/.cache/upstream/firefox-${VERSION%esr}"
[[ -x "$SOURCE/mach" ]] || { echo "Verified Firefox source is missing; run build/scripts/fetch-upstream.sh" >&2; exit 2; }
python3 "$ROOT/build/scripts/validate-source-lock.py"
mkdir -p "$SOURCE/browser/branding/rose"
cp -a "$ROOT/browser/branding/rose/." "$SOURCE/browser/branding/rose/"
cp "$ROOT/browser/preferences/rose.js" "$SOURCE/browser/app/profile/rose.js"
for patch in $(python3 -c 'import json,sys; print(" ".join(json.load(open(sys.argv[1]))["patches"]))' "$LOCK"); do
  if ! grep -Fq '"app/profile/rose.js"' "$SOURCE/browser/moz.build"; then
    patch --dry-run -p1 -d "$SOURCE" < "$ROOT/upstream/patches/$patch"
    patch -p1 -d "$SOURCE" < "$ROOT/upstream/patches/$patch"
  fi
done
cp "$ROOT/build/mozconfig" "$SOURCE/mozconfig"
export MOZBUILD_STATE_PATH="${MOZBUILD_STATE_PATH:-$ROOT/.cache/mozbuild}"
cd "$SOURCE"
if [[ "${ROSE_BOOTSTRAP:-1}" == 1 ]]; then
  ./mach --no-interactive bootstrap --application-choice=browser --no-system-changes
fi
./mach build -j "${ROSE_BUILD_JOBS:-2}"
./mach package
