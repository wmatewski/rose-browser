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

mkdir -p "$TMP/mock-bin"
cat > "$TMP/mock-bin/curl" <<'MOCK_CURL'
#!/usr/bin/env bash
set -Eeuo pipefail
output=""
while (($#)); do
  if [[ "$1" == -o ]]; then output="$2"; shift 2; else shift; fi
done
cp "$FAKE_RELEASES_JSON" "$output"
MOCK_CURL
chmod +x "$TMP/mock-bin/curl"
cat > "$TMP/releases.json" <<'MOCK_MANIFEST'
{"architecture":"x86_64","channels":{"development":{"available":true,"repositories":{}}}}
MOCK_MANIFEST
if PATH="$TMP/mock-bin:$PATH" FAKE_RELEASES_JSON="$TMP/releases.json" bash "$INSTALLER" --system arch --channel development > "$TMP/no-system-repo.out" 2>&1; then
  echo 'Development must not claim system package installation without signed repository metadata' >&2
  exit 1
fi
grep -Fq 'Development is currently a signed per-user install.' "$TMP/no-system-repo.out"
grep -Fq -- '--user-install --channel development' "$TMP/no-system-repo.out"

if bash "$INSTALLER" --system > "$TMP/missing-system.out" 2>&1; then
  echo '--system without a value must be rejected' >&2
  exit 1
fi

echo 'Installer argument and pipe smoke tests passed.'
