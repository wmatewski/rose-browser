#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALLER="$ROOT/installer/install.sh"
TMP="$(mktemp -d)"
trap 'python3 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$TMP"' EXIT

version="$(bash "$INSTALLER" --version)"
[[ "$version" == "0.1.0-dev" ]] || { echo "unexpected installer version: $version" >&2; exit 1; }

bash "$INSTALLER" --help > "$TMP/help.txt"
for option in '--system cachyos|arch|debian|ubuntu|fedora' '--channel stable|development' '--user-install' '--yes' '--dry-run' '--help' '--version'; do
  grep -Fq -- "$option" "$TMP/help.txt" || { echo "help is missing $option" >&2; exit 1; }
done

# The script must work when its source arrives over a pipe, without requiring stdin.
cat "$INSTALLER" | bash -s -- --version > "$TMP/piped-version.txt"
[[ "$(cat "$TMP/piped-version.txt")" == "$version" ]]

if bash "$INSTALLER" --system unsupported --channel development > "$TMP/unsupported.out" 2>&1; then
  echo 'unsupported systems must be rejected' >&2
  exit 1
fi
grep -Fq 'unsupported system family' "$TMP/unsupported.out"

if bash "$INSTALLER" --yes --system debian > "$TMP/missing-channel.out" 2>&1; then
  echo '--yes without --channel must fail before network or system changes' >&2
  exit 1
fi
grep -Fq -- '--yes requires an explicit --channel' "$TMP/missing-channel.out"

if bash "$INSTALLER" --user-install --yes > "$TMP/user-missing-channel.out" 2>&1; then
  echo '--user-install must require an explicit channel before network access' >&2
  exit 1
fi
grep -Fq -- '--user-install requires --channel' "$TMP/user-missing-channel.out"

if bash "$INSTALLER" --system > "$TMP/missing-system.out" 2>&1; then
  echo '--system without a value must be rejected' >&2
  exit 1
fi

echo 'Installer argument and pipe smoke tests passed.'
