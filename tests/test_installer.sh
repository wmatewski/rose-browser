#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALLER="$ROOT/installer/install.sh"
TMP="$(mktemp -d)"
trap 'python3 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$TMP"' EXIT

version="$(bash "$INSTALLER" --version)"
[[ "$version" == "0.1.0-dev" ]] || { echo "unexpected installer version: $version" >&2; exit 1; }

bash "$INSTALLER" --help > "$TMP/help.txt"
for option in '--channel stable|development' '--language pl|en' '--help' '--version'; do
  grep -Fq -- "$option" "$TMP/help.txt" || { echo "help is missing $option" >&2; exit 1; }
done
if grep -Eq -- '--system|--user-install' "$TMP/help.txt"; then
  echo 'the installer must detect the system and install mode automatically' >&2
  exit 1
fi

# The script must work when its source arrives over a pipe, without requiring stdin.
cat "$INSTALLER" | bash -s -- --version > "$TMP/piped-version.txt"
[[ "$(cat "$TMP/piped-version.txt")" == "$version" ]]

if bash "$INSTALLER" --channel invalid --language en > "$TMP/unsupported-channel.out" 2>&1; then
  echo 'unsupported release channels must be rejected' >&2
  exit 1
fi
grep -Fq 'unsupported channel' "$TMP/unsupported-channel.out"

if bash "$INSTALLER" --channel development --language french > "$TMP/unsupported-language.out" 2>&1; then
  echo 'unsupported languages must be rejected before network access' >&2
  exit 1
fi
grep -Fq 'language must be pl or en' "$TMP/unsupported-language.out"

for option in '--system' '--user-install' '--yes'; do
  if bash "$INSTALLER" "$option" > "$TMP/removed-option.out" 2>&1; then
    echo "removed option $option must be rejected" >&2
    exit 1
  fi
done

echo 'Installer interface smoke tests passed.'
