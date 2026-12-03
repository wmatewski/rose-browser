#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SOURCE_VERSION="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$ROOT/upstream/source.lock")"
SOURCE="$ROOT/.cache/upstream/firefox-${SOURCE_VERSION%esr}"
LOCK="$ROOT/distribution/addons.lock.json"
mkdir -p "$ROOT/.cache/addons"

python3 - "$LOCK" "$ROOT/.cache/addons" "$SOURCE/browser/app/distribution" <<'PY'
from __future__ import annotations

import hashlib
import json
import shutil
import sys
import urllib.request
import zipfile
from pathlib import Path

lock = json.loads(Path(sys.argv[1]).read_text())
cache = Path(sys.argv[2])
destination = Path(sys.argv[3])
destination.mkdir(parents=True, exist_ok=True)
for extension in lock["extensions"]:
    archive = cache / extension["filename"]
    if not archive.is_file() or hashlib.sha256(archive.read_bytes()).hexdigest() != extension["sha256"]:
        request = urllib.request.Request(extension["url"], headers={"User-Agent": "RoseBrowserBuild/0.1"})
        with urllib.request.urlopen(request, timeout=60) as response, archive.open("wb") as output:
            shutil.copyfileobj(response, output)
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    if digest != extension["sha256"]:
        raise SystemExit(f"SHA-256 mismatch for {extension['name']}")
    with zipfile.ZipFile(archive) as xpi:
        manifest = json.loads(xpi.read("manifest.json"))
        addon_id = manifest.get("browser_specific_settings", {}).get("gecko", {}).get("id")
        members = set(xpi.namelist())
        signature = {"META-INF/cose.manifest", "META-INF/cose.sig", "META-INF/mozilla.sf", "META-INF/mozilla.rsa"}
        if addon_id != extension["guid"]:
            raise SystemExit(f"Unexpected extension GUID: {addon_id!r}")
        if not signature.issubset(members):
            raise SystemExit("The AMO extension archive is missing Firefox signature files")
        # Verify the Mozilla PKCS#7 signature over its signed manifest. Firefox
        # performs signer trust and archive-content validation when loading it.
        import subprocess
        signature_dir = cache / f"{extension['guid']}.signature"
        signature_dir.mkdir(exist_ok=True)
        for member in ("META-INF/mozilla.rsa", "META-INF/mozilla.sf"):
            (signature_dir / Path(member).name).write_bytes(xpi.read(member))
        subprocess.run(
            ["openssl", "smime", "-verify", "-inform", "DER", "-in",
             str(signature_dir / "mozilla.rsa"), "-content",
             str(signature_dir / "mozilla.sf"), "-noverify", "-out", "/dev/null"],
            check=True,
            stdout=subprocess.DEVNULL,
        )
    target = destination / extension["filename"]
    shutil.copyfile(archive, target)
    print(f"Verified {extension['name']} {extension['version']} ({digest})")
PY
