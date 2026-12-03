#!/usr/bin/env python3
import json
import re
import sys
from pathlib import Path

lock = json.loads(Path("upstream/source.lock").read_text())
required = ["version", "source_commit", "source_tag", "source_archive", "archive_sha512", "release_key_fingerprint", "release_primary_fingerprint"]
missing = [key for key in required if not lock.get(key) or str(lock[key]).startswith("PENDING")]
if missing:
    print("Unpinned or pending source-lock values: " + ", ".join(missing), file=sys.stderr)
    raise SystemExit(1)
for key in ("source_commit", "archive_sha512", "release_key_fingerprint", "release_primary_fingerprint"):
    if not re.fullmatch(r"[0-9a-fA-F]{40,128}", lock[key]):
        print(f"Invalid {key} in source lock", file=sys.stderr)
        raise SystemExit(1)
if lock["patches"]:
    for patch in lock["patches"]:
        p = Path("upstream/patches") / patch
        if not p.is_file():
            print(f"Missing pinned patch: {p}", file=sys.stderr)
            raise SystemExit(1)
print(f"Source lock valid: Firefox ESR {lock['version']} ({lock['source_commit']})")
