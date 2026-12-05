#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
LOCK="$ROOT/upstream/source.lock"
CACHE="$ROOT/.cache/upstream"
mkdir -p "$CACHE/gnupg"
chmod 700 "$CACHE/gnupg"
export GNUPGHOME="$CACHE/gnupg"
VERSION="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$LOCK")"
ARCHIVE_NAME="firefox-${VERSION}.source.tar.xz"
ARCHIVE_URL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["source_archive"])' "$LOCK")"
MANIFEST_URL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["sha512_manifest"])' "$LOCK")"
SIGNATURE_URL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["sha512_signature"])' "$LOCK")"
KEY_URL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["release_key_url"])' "$LOCK")"
EXPECTED_PRIMARY="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["release_primary_fingerprint"])' "$LOCK")"
EXPECTED_SUBKEY="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["release_key_fingerprint"])' "$LOCK")"
EXPECTED_SHA512="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["archive_sha512"])' "$LOCK")"
for value in "$EXPECTED_PRIMARY" "$EXPECTED_SUBKEY" "$EXPECTED_SHA512"; do
  [[ "$value" != PENDING* && -n "$value" ]] || { echo "Source lock has an unverified value" >&2; exit 2; }
done
curl --fail --location --retry 3 --connect-timeout 20 "$KEY_URL" -o "$CACHE/mozilla-release-key.asc"
curl --fail --location --retry 3 --connect-timeout 20 "$MANIFEST_URL" -o "$CACHE/SHA512SUMS"
curl --fail --location --retry 3 --connect-timeout 20 "$SIGNATURE_URL" -o "$CACHE/SHA512SUMS.asc"
if [[ ! -s "$CACHE/$ARCHIVE_NAME" || "$(sha512sum "$CACHE/$ARCHIVE_NAME" | cut -d' ' -f1)" != "$EXPECTED_SHA512" ]]; then
  curl --fail --location --retry 3 --connect-timeout 20 "$ARCHIVE_URL" -o "$CACHE/$ARCHIVE_NAME"
fi
gpg --batch --import "$CACHE/mozilla-release-key.asc"
FINGERPRINTS="$(gpg --batch --with-colons --fingerprint --fingerprint | awk -F: '$1 == "fpr" { print $10 }')"
grep -Fxq "$EXPECTED_PRIMARY" <<<"$FINGERPRINTS" || { echo "Mozilla primary-key fingerprint mismatch" >&2; exit 3; }
grep -Fxq "$EXPECTED_SUBKEY" <<<"$FINGERPRINTS" || { echo "Mozilla release subkey fingerprint mismatch" >&2; exit 3; }
STATUS_FILE="$CACHE/signature-status.txt"
gpg --batch --status-file "$STATUS_FILE" --verify "$CACHE/SHA512SUMS.asc" "$CACHE/SHA512SUMS"
grep -F "VALIDSIG $EXPECTED_SUBKEY" "$STATUS_FILE" >/dev/null || { echo "Mozilla checksum signature is not valid under the pinned subkey" >&2; exit 4; }
ACTUAL_SHA512="$(sha512sum "$CACHE/$ARCHIVE_NAME" | cut -d' ' -f1)"
[[ "$ACTUAL_SHA512" == "$EXPECTED_SHA512" ]] || { echo "Source archive SHA-512 mismatch" >&2; exit 5; }
MANIFEST_SHA512="$(awk -v file="source/$ARCHIVE_NAME" '$2 == file { print $1 }' "$CACHE/SHA512SUMS")"
[[ "$ACTUAL_SHA512" == "$MANIFEST_SHA512" ]] || { echo "Archive digest does not match signed Mozilla manifest" >&2; exit 6; }
if [[ ! -x "$CACHE/firefox-${VERSION%esr}/mach" ]]; then
  # A failed build checkpoint may leave only obj-rose under this path. Extract
  # the verified source archive over it so the next run can resume the build.
  tar -xJf "$CACHE/$ARCHIVE_NAME" -C "$CACHE"
fi
[[ -x "$CACHE/firefox-${VERSION%esr}/mach" ]] || {
  echo "Verified source archive did not produce firefox-${VERSION%esr}/mach" >&2
  exit 7
}
printf 'Verified Firefox ESR %s source (%s)\n' "$VERSION" "$ACTUAL_SHA512"
