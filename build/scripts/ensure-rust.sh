#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SOURCE_CARGO="${1:?usage: ensure-rust.sh /path/to/upstream/Cargo.toml}"
MINIMUM="$(python3 - "$SOURCE_CARGO" <<'PY'
import sys, tomllib
with open(sys.argv[1], 'rb') as f:
    data = tomllib.load(f)
print(data['workspace']['package']['rust-version'])
PY
)"

version_ok() {
  python3 - "$1" "$MINIMUM" <<'PY'
import re,sys

def parts(s):
    m=re.search(r'(\d+)\.(\d+)\.(\d+)',s)
    return tuple(map(int,m.groups())) if m else (0,0,0)
sys.exit(0 if parts(sys.argv[1]) == parts(sys.argv[2]) else 1)
PY
}

if command -v rustc >/dev/null 2>&1 && version_ok "$(rustc --version)"; then
  if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    exit 0
  else
    return 0
  fi
fi

RUST_ROOT="${ROSE_RUST_ROOT:-$ROOT/.cache/rust}"
RUSTUP_HOME="$RUST_ROOT/rustup"
CARGO_HOME="$RUST_ROOT/cargo"
export RUSTUP_HOME CARGO_HOME RUSTUP_NO_UPDATE_CHECK=1
mkdir -p "$RUST_ROOT/tmp" "$CARGO_HOME/bin" "$RUSTUP_HOME"

RUSTUP_VERSION=1.23.1
RUSTUP_SHA256=ed7773edaf1d289656bdec2aacad12413b38ad0193fff54b2231f5140a4b07c5
RUSTUP_INIT="$RUST_ROOT/tmp/rustup-init-$RUSTUP_VERSION"
if [[ ! -x "$CARGO_HOME/bin/rustup" ]]; then
  python3 - "$RUSTUP_INIT" "$RUSTUP_SHA256" <<'PY'
import hashlib,sys,urllib.request
path,expected=sys.argv[1:]
url='https://static.rust-lang.org/rustup/archive/1.23.1/x86_64-unknown-linux-gnu/rustup-init'
with urllib.request.urlopen(url,timeout=60) as response, open(path,'wb') as output:
    while True:
        chunk=response.read(1024*1024)
        if not chunk: break
        output.write(chunk)
actual=hashlib.sha256(open(path,'rb').read()).hexdigest()
if actual != expected:
    raise SystemExit('Pinned rustup installer SHA-256 mismatch; refusing to execute it.')
print('Verified Mozilla-pinned rustup installer SHA-256:',actual)
PY
  chmod 700 "$RUSTUP_INIT"
  "$RUSTUP_INIT" -y --no-modify-path --default-toolchain none --profile minimal
fi
"$CARGO_HOME/bin/rustup" toolchain install "$MINIMUM" --profile minimal --component rustfmt
"$CARGO_HOME/bin/rustup" default "$MINIMUM"
