#!/usr/bin/env python3
import json
import urllib.request
from pathlib import Path

lock = json.loads(Path("upstream/source.lock").read_text())
with urllib.request.urlopen("https://product-details.mozilla.org/1.0/firefox_versions.json", timeout=30) as response:
    feed = json.load(response)
latest = feed.get("FIREFOX_ESR", "")
print(f"Pinned ESR: {lock['version']}; Mozilla latest ESR: {latest}")
if latest != lock["version"]:
    print("Mozilla has published a newer ESR. A reviewed upstream update is required; this check does not merge or publish it.")
    raise SystemExit(1)
