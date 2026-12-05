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
cp "$ROOT/browser/policies.json" "$SOURCE/browser/app/distribution/policies.json"
cp "$ROOT/browser/preferences/rose.js" "$SOURCE/browser/app/profile/rose.js"
CHANNEL="${ROSE_CHANNEL:-development}"
case "$CHANNEL" in development|stable) ;; *) echo "Unsupported release channel: $CHANNEL" >&2; exit 2 ;; esac
for patch_file in $(python3 -c 'import json,sys; print(" ".join(json.load(open(sys.argv[1]))["patches"]))' "$LOCK"); do
  case "$patch_file" in
    0001-add-rose-preferences.patch)
      applied="$(grep -Fq '"app/profile/rose.js"' "$SOURCE/browser/moz.build" && echo yes || echo no)" ;;
    0002-rose-application-identity.patch)
      applied="$(grep -Fq 'Rose Browser Project' "$SOURCE/browser/moz.configure" && echo yes || echo no)" ;;
    0003-bundle-signed-ublock-origin.patch)
      applied="$(grep -Fq 'uBlock0@raymondhill.net.xpi' "$SOURCE/browser/app/distribution/moz.build" && echo yes || echo no)" ;;
    0004-rose-start-page-and-addon-package.patch)
      applied="$(grep -Fq 'ROSE_START_URL = "https://browser.wojticore.eu/start"' "$SOURCE/browser/modules/AboutNewTab.sys.mjs" && grep -Fq '@RESPATH@/distribution/extensions/*.xpi' "$SOURCE/browser/installer/package-manifest.in" && grep -Fq '@RESPATH@/distribution/policies.json' "$SOURCE/browser/installer/package-manifest.in" && grep -Fq '"policies.json"' "$SOURCE/browser/app/distribution/moz.build" && echo yes || echo no)" ;;
    0005-keep-extensions-panel-open.patch)
      applied="$(grep -Fq 'Rose Browser keeps the extensions panel available even when all' "$SOURCE/browser/base/content/browser-addons.js" && echo yes || echo no)" ;;
    *) echo "No idempotency check defined for $patch_file" >&2; exit 2 ;;
  esac
  if [[ "$applied" != yes ]]; then
    patch --dry-run -p1 -d "$SOURCE" < "$ROOT/upstream/patches/$patch_file"
    patch -p1 -d "$SOURCE" < "$ROOT/upstream/patches/$patch_file"
  fi
done
"$ROOT/build/scripts/fetch-addon.sh"
python3 - "$SOURCE/browser/moz.configure" "$SOURCE/browser/branding/rose/configure.sh" "$CHANNEL" <<'PY_CHANNEL'
from pathlib import Path
import sys
configure=Path(sys.argv[1]); branding=Path(sys.argv[2]); channel=sys.argv[3]
dev_profile='rose-browser-development'; stable_profile='rose-browser-stable'
dev_id='{6db792c5-275b-4e31-b0bc-4f1669e82241}'; stable_id='{ce01a66b-8076-4d61-9a9d-c509ed8cb8e4}'
profile, app_id = (stable_profile, stable_id) if channel == 'stable' else (dev_profile, dev_id)
s=configure.read_text().replace(dev_profile, profile).replace(stable_profile, profile).replace(dev_id, app_id).replace(stable_id, app_id)
configure.write_text(s)
s=branding.read_text().replace(dev_profile, profile).replace(stable_profile, profile)
branding.write_text(s)
PY_CHANNEL
mkdir -p "$SOURCE/browser/app/profile/chrome"
cp "$ROOT/browser/branding/rose/profile/chrome/userChrome.css" "$SOURCE/browser/app/profile/chrome/userChrome.css"
cp "$ROOT/build/mozconfig" "$SOURCE/mozconfig"
export MOZBUILD_STATE_PATH="${MOZBUILD_STATE_PATH:-$ROOT/.cache/mozbuild}"
export SCCACHE_DIR="${SCCACHE_DIR:-$ROOT/.cache/sccache}"
export SCCACHE_CACHE_SIZE="${SCCACHE_CACHE_SIZE:-3G}"
mkdir -p "$SCCACHE_DIR"
cd "$SOURCE"
if [[ "${ROSE_BOOTSTRAP:-1}" == 1 ]]; then
  ./mach --no-interactive bootstrap --application-choice=browser --no-system-changes
fi
source "$ROOT/build/scripts/ensure-rust.sh" "$SOURCE/Cargo.toml"
if [[ -n "${CARGO_HOME:-}" ]]; then export PATH="$CARGO_HOME/bin:$PATH"; fi
# The object cache can retain an old browser.jar locale alias after a branding
# manifest changes. Rebuild just the chrome jars and their manifests from the
# current jar.mn files before packaging, without discarding compiled objects.
OBJECT_DIR="$SOURCE/obj-rose"
[[ "$CHANNEL" != stable ]] || OBJECT_DIR="$SOURCE/obj-rose-stable"
CHROME_DIR="$OBJECT_DIR/dist/bin/browser/chrome"
for generated in browser.jar browser.manifest en-US.jar en-US.manifest; do
  [[ ! -e "$CHROME_DIR/$generated" ]] || rm "$CHROME_DIR/$generated"
done
./mach build -j "${ROSE_BUILD_JOBS:-2}"
./mach package
if [[ -x "$MOZBUILD_STATE_PATH/sccache/sccache" ]]; then "$MOZBUILD_STATE_PATH/sccache/sccache" --show-stats; fi
