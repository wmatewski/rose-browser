#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ARCHIVE="${1:?usage: package-linux-release.sh ARCHIVE OUTPUT VERSION CHANNEL}"
OUT="${2:?usage: package-linux-release.sh ARCHIVE OUTPUT VERSION CHANNEL}"
VERSION="${3:?usage: package-linux-release.sh ARCHIVE OUTPUT VERSION CHANNEL}"
CHANNEL="${4:?usage: package-linux-release.sh ARCHIVE OUTPUT VERSION CHANNEL}"
KEY_FILE="${ROSE_PACKAGE_SIGNING_KEY_FILE:?ROSE_PACKAGE_SIGNING_KEY_FILE is required}"
PASSPHRASE="${ROSE_PACKAGE_SIGNING_PASSPHRASE:?ROSE_PACKAGE_SIGNING_PASSPHRASE is required}"
FINGERPRINT="E0802F2598E08974903D686C2F47DFEA7740DC2A"
KEY_URL="https://browser.wojticore.eu/keys/rose-browser-package-signing.asc"
export NFPM_DEB_PASSPHRASE="$PASSPHRASE" NFPM_RPM_PASSPHRASE="$PASSPHRASE"

case "$CHANNEL" in
  development) package=rose-browser-dev; appdir=rose-browser-dev; executable=rose-browser-development; repo=rose-browser-development ;;
  stable) package=rose-browser; appdir=rose-browser; executable=rose-browser-stable; repo=rose-browser-stable ;;
  *) echo "Unsupported channel: $CHANNEL" >&2; exit 2 ;;
esac

mkdir -p "$OUT"
work="$(mktemp -d "${TMPDIR:-/tmp}/rose-packages.XXXXXXXX")"
trap 'python3 -c '\''import pathlib,shutil,sys; shutil.rmtree(pathlib.Path(sys.argv[1]),ignore_errors=True)'\'' "$work"' EXIT
stage="$work/stage"
tree="$stage/opt/$appdir"
repos="$work/repos"
mkdir -p "$tree" "$stage/usr/share/applications" "$stage/usr/share/icons/hicolor/128x128/apps" "$repos"

python3 - "$ARCHIVE" "$tree" "$executable" "$appdir" <<'PY'
import pathlib, sys, tarfile
archive, destination, executable, appdir = sys.argv[1:]
root = pathlib.Path(destination).resolve()
with tarfile.open(archive, "r:*") as source:
    source.extractall(root, filter="data")
binary = next((path for name in (executable, "rose-browser", "firefox") for path in root.rglob(name) if path.is_file() and path.stat().st_mode & 0o111), None)
if binary is None:
    raise SystemExit(f"Browser launcher missing from archive: {executable}, rose-browser, or firefox")
launcher = root / "rose-browser-launcher"
relative_binary = binary.relative_to(root).as_posix()
launcher.write_text(f"#!/bin/sh\nexec /opt/{appdir}/{relative_binary} \"$@\"\n")
launcher.chmod(0o755)
icon = next(root.rglob("default128.png"), None)
if icon is None:
    raise SystemExit("Browser archive has no default128.png icon")
PY

firefox_esr="$(python3 - "$ROOT/upstream/source.lock" <<'PY_ESR'
import json, pathlib, sys
print(json.loads(pathlib.Path(sys.argv[1]).read_text())["version"])
PY_ESR
)"
langpack="$work/langpack-pl.xpi"
curl --fail --show-error --location --retry 2 "https://releases.mozilla.org/pub/firefox/releases/$firefox_esr/linux-x86_64/xpi/pl.xpi" -o "$langpack"
python3 - "$langpack" <<'PY_LANGPACK'
import json, sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as archive:
    manifest = json.loads(archive.read("manifest.json"))
    gecko = manifest.get("browser_specific_settings", {}).get("gecko", {})
    names = {name.lower() for name in archive.namelist()}
    if manifest.get("langpack_id") != "langpack-pl@firefox.mozilla.org" or gecko.get("id") != "langpack-pl@firefox.mozilla.org":
        raise SystemExit("Mozilla language pack has an unexpected extension identity.")
    if "meta-inf/mozilla.rsa" not in names or "meta-inf/mozilla.sf" not in names:
        raise SystemExit("Mozilla language pack is not signed.")
PY_LANGPACK
install -D -m 0644 "$langpack" "$tree/distribution/extensions/langpack-pl@firefox.mozilla.org.xpi"

desktop="$stage/usr/share/applications/$package.desktop"
if [[ "$CHANNEL" == development ]]; then
  cp "$ROOT/packaging/common/rose-browser-dev.desktop" "$desktop"
else
  sed -e 's/rose-browser-dev/rose-browser/g' -e 's/Rose Browser Development/Rose Browser Stable/g' \
    "$ROOT/packaging/common/rose-browser-dev.desktop" > "$desktop"
fi
icon="$(find "$tree" -type f -path '*/browser/chrome/icons/default/default128.png' -print -quit)"
install -m 0644 "$icon" "$stage/usr/share/icons/hicolor/128x128/apps/$package.png"

versions="$(python3 "$ROOT/packaging/versioning.py" "$VERSION")"
deb_version="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["apt"])' "$versions")"
rpm_version="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["rpm_version"])' "$versions")"
rpm_release="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["rpm_release"])' "$versions")"
arch_version="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["pacman_pkgver"])' "$versions")"

python3 - "$work" "$stage" "$package" "$appdir" "$executable" "$deb_version" "$rpm_version" "$rpm_release" "$arch_version" "$KEY_FILE" <<'PY'
import json, pathlib, sys
work, stage, package, appdir, executable, deb, rpm, rpm_release, arch, key = sys.argv[1:]
contents = [
    {"src": f"{stage}/opt/{appdir}/", "dst": f"/opt/{appdir}", "type": "tree"},
    {"src": f"{stage}/usr/share/applications/{package}.desktop", "dst": f"/usr/share/applications/{package}.desktop"},
    {"src": f"{stage}/usr/share/icons/hicolor/128x128/apps/{package}.png", "dst": f"/usr/share/icons/hicolor/128x128/apps/{package}.png"},
    {"src": f"/opt/{appdir}/rose-browser-launcher", "dst": f"/usr/bin/{package}", "type": "symlink"},
]
base = {
    "name": package, "arch": "amd64", "platform": "linux", "maintainer": "Rose Browser <packages@browser.wojticore.eu>",
    "description": f"Privacy-focused Gecko browser ({package} channel)", "homepage": "https://browser.wojticore.eu", "release": rpm_release,
    "license": "MPL-2.0", "contents": contents,
    "deb": {"signature": {"method": "debsign", "key_file": key, "signer": "Rose Browser <packages@browser.wojticore.eu>"}},
    "rpm": {"signature": {"key_file": key}},
    "archlinux": {"arch": "x86_64", "pkgbase": package, "packager": "Rose Browser <packages@browser.wojticore.eu>"},
}
for packager, version in (("deb", deb), ("rpm", rpm), ("archlinux", arch)):
    config = dict(base, version=version)
    pathlib.Path(work, f"nfpm-{packager}.json").write_text(json.dumps(config))
PY

for packager in deb rpm archlinux; do
  nfpm package --config "$work/nfpm-$packager.json" --packager "$packager" --target "$OUT"
done

gpg --batch --import "$KEY_FILE" >/dev/null 2>&1
arch_package="$(find "$OUT" -maxdepth 1 -type f -name '*.pkg.tar.zst' -print -quit)"
[[ -n "$arch_package" ]] || { echo 'nFPM did not create an Arch package' >&2; exit 1; }
gpg --batch --yes --pinentry-mode loopback --passphrase "$PASSPHRASE" --local-user "$FINGERPRINT" --detach-sign --output "$arch_package.sig" "$arch_package"

mkdir -p "$repos/debian/pool" "$repos/debian/dists/$CHANNEL/main/binary-amd64" "$repos/rpm/Packages" "$repos/arch/x86_64"
cp "$OUT"/*.deb "$repos/debian/pool/"
cp "$OUT"/*.rpm "$repos/rpm/Packages/"
cp "$arch_package" "$arch_package.sig" "$repos/arch/x86_64/"
(
  cd "$repos/debian"
  dpkg-scanpackages --multiversion pool /dev/null > "dists/$CHANNEL/main/binary-amd64/Packages"
  gzip -n -9 -c "dists/$CHANNEL/main/binary-amd64/Packages" > "dists/$CHANNEL/main/binary-amd64/Packages.gz"
  apt-ftparchive release "dists/$CHANNEL" > "dists/$CHANNEL/Release"
  gpg --batch --yes --pinentry-mode loopback --passphrase "$PASSPHRASE" --local-user "$FINGERPRINT" --clearsign --digest-algo SHA512 --output "dists/$CHANNEL/InRelease" "dists/$CHANNEL/Release"
  gpg --batch --yes --pinentry-mode loopback --passphrase "$PASSPHRASE" --local-user "$FINGERPRINT" --armor --detach-sign --output "dists/$CHANNEL/Release.gpg" "dists/$CHANNEL/Release"
)
createrepo_c --database "$repos/rpm"
gpg --batch --yes --pinentry-mode loopback --passphrase "$PASSPHRASE" --local-user "$FINGERPRINT" --armor --detach-sign --output "$repos/rpm/repodata/repomd.xml.asc" "$repos/rpm/repodata/repomd.xml"

docker run --rm -v "$repos/arch/x86_64:/repo" archlinux:base-devel bash -lc \
  "pacman -Sy --noconfirm pacman-contrib >/dev/null && repo-add /repo/$repo.db.tar.zst /repo/*.pkg.tar.zst"
gpg --batch --yes --pinentry-mode loopback --passphrase "$PASSPHRASE" --local-user "$FINGERPRINT" --detach-sign --output "$repos/arch/x86_64/$repo.db.sig" "$repos/arch/x86_64/$repo.db"

python3 - "$repos" "$OUT" "$CHANNEL" "$repo" "$FINGERPRINT" "$KEY_URL" <<'PY'
import json, pathlib, shutil, sys
repos, out, channel, repo, fingerprint, key_url = sys.argv[1:]
root, target = pathlib.Path(repos), pathlib.Path(out)
asset_map = {}
for system, base in (("debian", pathlib.Path("debian")), ("rpm", pathlib.Path("rpm")), ("arch", pathlib.Path("arch/x86_64"))):
    for file in sorted(path for path in (root / base).rglob("*") if path.is_file()):
        relative = file.relative_to(root / base).as_posix()
        if relative.endswith((".deb", ".rpm")):
            continue
        if system == "arch" and relative.endswith(".pkg.tar.zst") or system == "arch" and relative.endswith(".pkg.tar.zst.sig"):
            continue
        asset = "rose-repo-" + system + "-" + relative.replace("/", "_")
        shutil.copy2(file, target / asset)
        route = f"debian/{channel}/{relative}" if system == "debian" else f"rpm/{channel}/x86_64/{relative}" if system == "rpm" else f"arch/{channel}/x86_64/{relative}"
        asset_map[route] = asset
index = {
    "repositories": {
        "arch": {"url": f"https://browser.wojticore.eu/packages/arch/{channel}/$arch", "keyUrl": key_url, "keyFingerprint": fingerprint},
        "debian": {"url": f"https://browser.wojticore.eu/packages/debian/{channel}", "suite": channel, "keyUrl": key_url, "keyFingerprint": fingerprint},
        "fedora": {"url": f"https://browser.wojticore.eu/packages/rpm/{channel}/x86_64", "keyUrl": key_url, "keyFingerprint": fingerprint},
    },
    "repositoryAssets": asset_map,
}
(target / "repository-index.json").write_text(json.dumps(index, indent=2) + "\n")
PY
