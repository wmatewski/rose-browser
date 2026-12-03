#!/usr/bin/env python3
"""Validate the pinned browser add-on lock file without downloading it."""

import json
import re
from pathlib import Path
from urllib.parse import urlparse

root = Path(__file__).resolve().parents[2]
lock = json.loads((root / "distribution/addons.lock.json").read_text())
if lock.get("schema") != 1 or not lock.get("extensions"):
    raise SystemExit("invalid add-on lock schema")
for extension in lock["extensions"]:
    url = urlparse(extension.get("url", ""))
    if url.scheme != "https" or url.hostname != "addons.mozilla.org":
        raise SystemExit(f"extension source must be AMO HTTPS: {extension.get('name')}")
    if not re.fullmatch(r"[0-9a-f]{64}", extension.get("sha256", "")):
        raise SystemExit(f"invalid SHA-256 pin: {extension.get('name')}")
    if not extension.get("guid") or not extension.get("version") or not extension.get("filename", "").endswith(".xpi"):
        raise SystemExit(f"incomplete extension pin: {extension.get('name')}")
    if extension["filename"] != f"{extension['guid']}.xpi":
        raise SystemExit(f"extension filename must use its GUID: {extension.get('name')}")
print("Add-on lock valid:", ", ".join(f"{item['name']} {item['version']}" for item in lock["extensions"]))
