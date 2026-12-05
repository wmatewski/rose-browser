#!/usr/bin/env bash
set -Eeuo pipefail

readonly INSTALLER_VERSION="0.1.0-dev"
readonly MANIFEST_URL="https://browser.wojticore.eu/releases.json"
readonly RELEASE_VERIFY_KEY='-----BEGIN PUBLIC KEY-----
MCowBQYDK2VwAyEA/3XJvSlnefso+ypzZbM6TkaAA1gSzbhtIqDSIE0V20I=
-----END PUBLIC KEY-----'
# Pin this only to a fingerprint verified independently from the published key.
readonly TRUSTED_RELEASE_KEY_FINGERPRINT="E0802F2598E08974903D686C2F47DFEA7740DC2A"
SYSTEM=""
CHANNEL=""
ASSUME_YES=0
DRY_RUN=0
ALLOW_ARCH_FULL_UPGRADE=0
USER_INSTALL=0
TEMP_DIR=""

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  RED=$'\033[31m'; RESET=$'\033[0m'
else
  RED=""; RESET=""
fi
info() { printf 'Rose Browser: %s\n' "$*"; }
step() { printf '\n==> %s\n' "$*"; }
error() { printf '%sError:%s %s\n' "$RED" "$RESET" "$*" >&2; }
CURL_PROGRESS=()
if [[ -t 2 ]]; then CURL_PROGRESS=(--progress-bar); else CURL_PROGRESS=(--silent); fi
cleanup() {
  if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]]; then
    python3 - "$TEMP_DIR" <<'PY_CLEAN'
from pathlib import Path
import shutil, sys, tempfile
path=Path(sys.argv[1]).resolve()
parent=Path(tempfile.gettempdir()).resolve()
if path.parent == parent and path.name.startswith("rose-browser-install."):
    shutil.rmtree(path)
PY_CLEAN
  fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

usage() {
  cat <<'HELP'
Rose Browser Linux installer

Usage: install.sh [options]
  --system cachyos|arch|debian|ubuntu|fedora  Select a supported package family
  --channel stable|development Select the release channel
  --user-install              Install a signed build into this user account
  --yes                        Skip interactive selection/confirmation
  --dry-run                    Show the plan without changing the system
  --allow-system-upgrade       Permit pacman -Syu when installing on Arch
  --help                       Show this help
  --version                    Show installer version

Without --system, the installer detects the distribution and asks to confirm.
Without --channel, it asks which channel to install. It never substitutes an
unavailable channel. --user-install needs --channel and does not require root.
HELP
}

while (($#)); do
  case "$1" in
    --system) (($# >= 2)) || { error '--system requires cachyos, arch, debian, ubuntu or fedora'; exit 2; }; SYSTEM="$2"; shift 2 ;;
    --channel) (($# >= 2)) || { error '--channel requires stable or development'; exit 2; }; CHANNEL="$2"; shift 2 ;;
    --user-install) USER_INSTALL=1; shift ;;
    --yes) ASSUME_YES=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --allow-system-upgrade) ALLOW_ARCH_FULL_UPGRADE=1; shift ;;
    --help|-h) usage; exit 0 ;;
    --version) printf '%s\n' "$INSTALLER_VERSION"; exit 0 ;;
    *) error "unknown option: $1"; usage >&2; exit 2 ;;
  esac
done

detect_system() {
  [[ -r /etc/os-release ]] || return 1
  # shellcheck disable=SC1091
  . /etc/os-release
  case "${ID:-}" in
    cachyos|arch|endeavouros|manjaro) printf 'arch\n' ;;
    debian|ubuntu|linuxmint|pop) printf 'debian\n' ;;
    fedora) printf 'fedora\n' ;;
    *)
      case " ${ID_LIKE:-} " in
        *' arch '*) printf 'arch\n' ;;
        *' debian '*) printf 'debian\n' ;;
        *' fedora '*) printf 'fedora\n' ;;
        *) return 1 ;;
      esac
      ;;
  esac
}
ask() {
  local prompt="$1" answer=""
  [[ -r /dev/tty && -w /dev/tty ]] || { error "cannot ask interactively; pass $2 explicitly"; return 2; }
  printf '%s ' "$prompt" > /dev/tty
  IFS= read -r answer < /dev/tty || return 2
  printf '%s' "$answer"
}

install_user_release() {
  [[ "$USER_INSTALL" -eq 1 ]] || return 1
  [[ -z "$SYSTEM" ]] || { error '--user-install cannot be combined with --system'; exit 2; }
  command -v curl >/dev/null 2>&1 || { error 'curl is required'; exit 1; }
  command -v openssl >/dev/null 2>&1 || { error 'openssl is required'; exit 1; }
  command -v tar >/dev/null 2>&1 || { error 'tar is required'; exit 1; }
  command -v sha256sum >/dev/null 2>&1 || { error 'sha256sum is required'; exit 1; }
  TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/rose-browser-install.XXXXXXXX")"
  chmod 700 "$TEMP_DIR"
  MANIFEST="$TEMP_DIR/releases.json"
  step 'Downloading signed release information...'
  curl --fail --show-error --location --retry 2 --connect-timeout 15 "${CURL_PROGRESS[@]}" "$MANIFEST_URL" -o "$MANIFEST" || { error 'could not retrieve release metadata; no changes were made'; exit 1; }
  python3 - "$MANIFEST" "$CHANNEL" "$TEMP_DIR/release.json" <<'PY'
import json, pathlib, re, sys
manifest = json.loads(pathlib.Path(sys.argv[1]).read_text())
channel = manifest.get("channels", {}).get(sys.argv[2], {})
if manifest.get("architecture") != "x86_64" or channel.get("available") is not True:
    raise SystemExit(f"Rose Browser {sys.argv[2]} is not available for x86_64.")
version = channel.get("version")
if not isinstance(version, str) or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+-dev\.[0-9]+", version):
    raise SystemExit("The channel does not contain a supported signed Development version.")
base = f"https://github.com/wmatewski/rose-browser/releases/download/v{version}/"
package = channel.get("packages", {}).get("archive", {})
archive = package.get("name") if isinstance(package, dict) else None
urls = {
    "archive_url": package.get("url") if isinstance(package, dict) else None,
    "checksums_url": channel.get("checksums", {}).get("sha256"),
    "signature_url": channel.get("signatures", {}).get("sha256"),
}
if not isinstance(archive, str) or not re.fullmatch(r"[A-Za-z0-9._-]+\.tar\.(?:bz2|xz|zst|gz)", archive):
    raise SystemExit("Release metadata has an invalid browser archive name.")
for key, url in urls.items():
    if not isinstance(url, str) or not url.startswith(base) or ".." in url:
        raise SystemExit(f"Release metadata has an invalid {key}.")
if not urls["archive_url"].endswith("/" + archive):
    raise SystemExit("Release archive URL and name do not match.")
pathlib.Path(sys.argv[3]).write_text(json.dumps({"version":version,"archive":archive,**urls}))
PY
  RELEASE_INFO="$TEMP_DIR/release.json"
  RELEASE_VERSION="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$RELEASE_INFO")"
  ARCHIVE_NAME="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["archive"])' "$RELEASE_INFO")"
  ARCHIVE_URL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["archive_url"])' "$RELEASE_INFO")"
  CHECKSUMS_URL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["checksums_url"])' "$RELEASE_INFO")"
  SIGNATURE_URL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["signature_url"])' "$RELEASE_INFO")"
  step "Checking the signature for Rose Browser $RELEASE_VERSION..."
  curl --fail --show-error --location --retry 2 "${CURL_PROGRESS[@]}" "$CHECKSUMS_URL" -o "$TEMP_DIR/SHA256SUMS"
  curl --fail --show-error --location --retry 2 "${CURL_PROGRESS[@]}" "$SIGNATURE_URL" -o "$TEMP_DIR/SHA256SUMS.sig"
  printf '%s\n' "$RELEASE_VERIFY_KEY" > "$TEMP_DIR/release-verify-key.pem"
  openssl pkeyutl -verify -pubin -inkey "$TEMP_DIR/release-verify-key.pem" -rawin -in "$TEMP_DIR/SHA256SUMS" -sigfile "$TEMP_DIR/SHA256SUMS.sig" >/dev/null || { error 'release checksum signature is invalid; no changes were made'; exit 1; }
  step "Downloading Rose Browser $RELEASE_VERSION..."
  curl --fail --show-error --location --retry 2 "${CURL_PROGRESS[@]}" "$ARCHIVE_URL" -o "$TEMP_DIR/$ARCHIVE_NAME" || { error 'could not retrieve the signed browser archive; no changes were made'; exit 1; }
  ARCHIVE_HASH="$(python3 - "$TEMP_DIR/SHA256SUMS" "$ARCHIVE_NAME" <<'PY'
import pathlib,re,sys
for line in pathlib.Path(sys.argv[1]).read_text().splitlines():
    match=re.fullmatch(r"([0-9a-f]{64})  (.+)",line)
    if match and pathlib.PurePath(match.group(2)).name==sys.argv[2]:
        print(match.group(1)); break
else:
    raise SystemExit("signed checksums do not include the browser archive")
PY
)"
  step 'Verifying the downloaded browser archive...'
  printf '%s  %s\n' "$ARCHIVE_HASH" "$TEMP_DIR/$ARCHIVE_NAME" | sha256sum --check --status - || { error 'browser archive checksum mismatch; no changes were made'; exit 1; }
  INSTALL_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/rose-browser/$CHANNEL/$RELEASE_VERSION"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    info "Verified Rose Browser $RELEASE_VERSION. Would install it for this user at $INSTALL_DIR."
    return 0
  fi
  step 'Unpacking browser files...'
  mkdir -p "$TEMP_DIR/unpacked"
  tar -xf "$TEMP_DIR/$ARCHIVE_NAME" -C "$TEMP_DIR/unpacked" --no-same-owner
  BROWSER_BIN="$(find "$TEMP_DIR/unpacked" -type f \( -name "rose-browser-$CHANNEL" -o -name rose-browser -o -name firefox \) -perm -u+x -print -quit)"
  [[ -n "$BROWSER_BIN" ]] || { error 'signed archive does not contain an executable Rose Browser launcher'; exit 1; }
  mkdir -p "$(dirname "$INSTALL_DIR")" "${XDG_BIN_HOME:-$HOME/.local/bin}" "${XDG_DATA_HOME:-$HOME/.local/share}/applications"
  [[ ! -e "$INSTALL_DIR" ]] || { error "installation already exists at $INSTALL_DIR"; exit 1; }
  mv "$TEMP_DIR/unpacked" "$INSTALL_DIR"
  BROWSER_BIN="${BROWSER_BIN#"$TEMP_DIR/unpacked"}"
  BROWSER_BIN="$INSTALL_DIR$BROWSER_BIN"
  LAUNCHER="${XDG_BIN_HOME:-$HOME/.local/bin}/rose-browser-$CHANNEL"
  if [[ -e "$LAUNCHER" || -L "$LAUNCHER" ]]; then
    current_target="$(readlink "$LAUNCHER" 2>/dev/null || true)"
    case "$current_target" in
      "${XDG_DATA_HOME:-$HOME/.local/share}/rose-browser/$CHANNEL/"*) ;;
      *) error "refusing to replace an existing $LAUNCHER"; exit 1 ;;
    esac
  fi
  step 'Adding Rose Browser to your applications menu...'
  ln -sfn "$BROWSER_BIN" "$LAUNCHER"
  python3 - "$BROWSER_BIN" "${XDG_DATA_HOME:-$HOME/.local/share}/applications/rose-browser-$CHANNEL.desktop" "$CHANNEL" <<'PY_DESKTOP'
from pathlib import Path
import sys
binary, desktop, channel = sys.argv[1:]
def quote(value):
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"').replace("%", "%%").replace("\n", "") + '"'
icon = str(Path(binary).parent / "browser/chrome/icons/default/default128.png")
lines = [
    "[Desktop Entry]",
    "Version=1.0",
    "Type=Application",
    f"Name=Rose Browser ({channel.title()})",
    "GenericName=Web Browser",
    f"Exec={quote(binary)} %u",
    f"TryExec={binary}",
    f"Icon={icon}",
    "Terminal=false",
    "Categories=Network;WebBrowser;",
    "Keywords=rose;browser;internet;web;",
    "MimeType=text/html;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;",
    "",
]
Path(desktop).write_text("\n".join(lines))
PY_DESKTOP
  applications_dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$applications_dir" >/dev/null 2>&1 || true
  fi
  if command -v kbuildsycoca6 >/dev/null 2>&1; then
    kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
  elif command -v kbuildsycoca5 >/dev/null 2>&1; then
    kbuildsycoca5 --noincremental >/dev/null 2>&1 || true
  fi
  info "Installed Rose Browser $RELEASE_VERSION. Launch it with $LAUNCHER or from your applications menu."
}

if [[ -z "$SYSTEM" ]]; then
  if [[ "$USER_INSTALL" -eq 1 ]]; then
    [[ -n "$CHANNEL" ]] || { error '--user-install requires --channel'; exit 2; }
  else
  SYSTEM="$(detect_system)" || { error 'unsupported or unknown Linux distribution; use --system cachyos, arch, debian, ubuntu or fedora'; exit 2; }
  [[ "$ASSUME_YES" -eq 0 ]] || { error '--yes requires explicit --system and --channel options'; exit 2; }
  answer="$(ask "Detected package family '$SYSTEM'. Continue? [y/N]" --system)" || exit $?
  [[ "$answer" == [yY] || "$answer" == [yY][eE][sS] ]] || { info 'Installation cancelled.'; exit 0; }
  fi
fi
if [[ "$USER_INSTALL" -eq 1 ]]; then
  case "$CHANNEL" in stable|development) ;; *) error "unsupported channel: $CHANNEL"; exit 2 ;; esac
  install_user_release
  exit $?
fi
case "$SYSTEM" in cachyos) SYSTEM=arch ;; ubuntu) SYSTEM=debian ;; esac
case "$SYSTEM" in arch|debian|fedora) ;; *) error "unsupported system family: $SYSTEM"; exit 2 ;; esac
if [[ -z "$CHANNEL" ]]; then
  [[ "$ASSUME_YES" -eq 0 ]] || { error '--yes requires an explicit --channel'; exit 2; }
  CHANNEL="$(ask 'Choose channel (stable/development):' --channel)" || exit $?
fi
case "$CHANNEL" in stable|development) ;; *) error "unsupported channel: $CHANNEL"; exit 2 ;; esac

TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/rose-browser-install.XXXXXXXX")"
chmod 700 "$TEMP_DIR"
MANIFEST="$TEMP_DIR/releases.json"
command -v curl >/dev/null 2>&1 || { error 'curl is required'; exit 1; }
step 'Downloading signed repository information...'
curl --fail --show-error --location --retry 2 --connect-timeout 15 "${CURL_PROGRESS[@]}" "$MANIFEST_URL" -o "$MANIFEST" || { error 'could not retrieve release metadata; no changes were made'; exit 1; }
if ! python3 - "$MANIFEST" "$CHANNEL" "$SYSTEM" <<'PY'
import json,sys
m=json.load(open(sys.argv[1])); c=m.get("channels",{}).get(sys.argv[2],{})
if not c.get("available"):
    print(f"Rose Browser {sys.argv[2]} is not published. No other channel will be selected.",file=sys.stderr); raise SystemExit(1)
if m.get("architecture") != "x86_64":
    print("No release is available for this architecture.",file=sys.stderr); raise SystemExit(1)
r=c.get("repositories",{}).get(sys.argv[3])
if not isinstance(r,dict) or not r.get("url") or not r.get("keyUrl") or not r.get("keyFingerprint"):
    print("Signed system repositories are not published for this release channel.",file=sys.stderr); raise SystemExit(1)
PY
then
  if [[ "$CHANNEL" == development ]]; then
    error 'Development is currently a signed per-user install. Run: curl -fsSL https://browser.wojticore.eu/install.sh | bash -s -- --user-install --channel development'
  else
    error 'signed system repository metadata is unavailable; no changes were made'
  fi
  exit 1
fi
if [[ -z "$TRUSTED_RELEASE_KEY_FINGERPRINT" ]]; then
  error 'installer has no independently pinned Rose signing-key fingerprint; no system changes were made'
  exit 1
fi
python3 - "$MANIFEST" "$CHANNEL" "$SYSTEM" > "$TEMP_DIR/repository.json" <<'PY'
import json,sys
m=json.load(open(sys.argv[1])); print(json.dumps(m["channels"][sys.argv[2]]["repositories"][sys.argv[3]]))
PY
REPO_URL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["url"])' "$TEMP_DIR/repository.json")"
KEY_URL="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["keyUrl"])' "$TEMP_DIR/repository.json")"
REPO_KEY_FINGERPRINT="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["keyFingerprint"])' "$TEMP_DIR/repository.json")"
REPO_SUITE="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("suite", sys.argv[2]))' "$TEMP_DIR/repository.json" "$CHANNEL")"
[[ "$REPO_KEY_FINGERPRINT" == "$TRUSTED_RELEASE_KEY_FINGERPRINT" ]] || { error 'release key fingerprint does not match the installer pin'; exit 1; }
step 'Verifying the repository signing key...'
curl --fail --show-error --location --retry 2 "${CURL_PROGRESS[@]}" "$KEY_URL" -o "$TEMP_DIR/rose-release-key.asc"
ACTUAL_FINGERPRINT="$(gpg --batch --with-colons --show-keys "$TEMP_DIR/rose-release-key.asc" 2>/dev/null | awk -F: '$1=="fpr" {print $10; exit}')"
[[ "$ACTUAL_FINGERPRINT" == "$TRUSTED_RELEASE_KEY_FINGERPRINT" ]] || { error 'downloaded public key fingerprint mismatch'; exit 1; }

PACKAGE="rose-browser"
[[ "$CHANNEL" != development ]] || PACKAGE="rose-browser-dev"
if [[ "$SYSTEM" == arch && "$DRY_RUN" -eq 0 && "$ALLOW_ARCH_FULL_UPGRADE" -ne 1 ]]; then
  if [[ "$ASSUME_YES" -eq 1 ]]; then error 'Arch requires a full system upgrade; pass --allow-system-upgrade to authorize it'; exit 2; fi
  answer="$(ask 'Arch repository synchronization requires a full system upgrade (pacman -Syu). Continue? [y/N]' --allow-system-upgrade)" || exit $?
  [[ "$answer" == [yY] || "$answer" == [yY][eE][sS] ]] || { info 'Installation cancelled.'; exit 0; }
  ALLOW_ARCH_FULL_UPGRADE=1
fi
if [[ "$DRY_RUN" -eq 1 ]]; then
  info "Would configure signed $SYSTEM repository $REPO_URL and install $PACKAGE."
  exit 0
fi
step "Installing Rose Browser $CHANNEL through the signed $SYSTEM repository..."
sudo -v
case "$SYSTEM" in
  debian)
    gpg --batch --dearmor --output "$TEMP_DIR/rose-browser.gpg" "$TEMP_DIR/rose-release-key.asc"
    sudo install -D -m 0644 "$TEMP_DIR/rose-browser.gpg" /usr/share/keyrings/rose-browser.gpg
    sudo install -D -m 0644 /dev/stdin /etc/apt/sources.list.d/rose-browser.sources <<EOF_REPO
Types: deb
URIs: $REPO_URL
Suites: $REPO_SUITE
Components: main
Signed-By: /usr/share/keyrings/rose-browser.gpg
EOF_REPO
    sudo apt-get update
    sudo apt-get install -y "$PACKAGE"
    ;;
  fedora)
    sudo install -D -m 0644 "$TEMP_DIR/rose-release-key.asc" /etc/pki/rpm-gpg/RPM-GPG-KEY-rose-browser
    sudo rpm --import /etc/pki/rpm-gpg/RPM-GPG-KEY-rose-browser
    sudo install -D -m 0644 /dev/stdin /etc/yum.repos.d/rose-browser.repo <<EOF_REPO
[rose-browser-$CHANNEL]
name=Rose Browser $CHANNEL
baseurl=$REPO_URL
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-rose-browser
metadata_expire=5m
EOF_REPO
    sudo dnf install -y "$PACKAGE"
    ;;
  arch)
    REPO_NAME="rose-browser-$CHANNEL"
    if ! sudo pacman-key --finger "$REPO_KEY_FINGERPRINT" >/dev/null 2>&1; then
      sudo pacman-key --add "$TEMP_DIR/rose-release-key.asc"
      sudo pacman-key --lsign-key "$REPO_KEY_FINGERPRINT"
    fi
    # Replace only our repository section so reruns repair stale URLs while
    # preserving every other pacman repository and setting.
    python3 - /etc/pacman.conf "$TEMP_DIR/pacman.conf" "$REPO_NAME" "$REPO_URL" <<'PY_PACMAN'
import pathlib, sys
source, destination = map(pathlib.Path, sys.argv[1:3])
repo, url = sys.argv[3:]
url = url.rstrip("/")
if not url.endswith("/$arch"):
    url += "/$arch"
lines = source.read_text().splitlines()
result = []
skip = False
for line in lines:
    if line.strip() == f"[{repo}]":
        skip = True
        continue
    if skip and line.lstrip().startswith("["):
        skip = False
    if not skip:
        result.append(line)
result.extend(["", f"[{repo}]", f"Server = {url}", "SigLevel = Required DatabaseRequired"])
destination.write_text("\n".join(result) + "\n")
PY_PACMAN
    sudo install -o root -g root -m "$(stat -c '%a' /etc/pacman.conf)" "$TEMP_DIR/pacman.conf" /etc/pacman.conf
    sudo pacman -Syu --needed --noconfirm "$PACKAGE"
    ;;
esac
info "Rose Browser $CHANNEL installation completed. Launch with $PACKAGE."
