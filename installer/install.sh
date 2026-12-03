#!/usr/bin/env bash
set -Eeuo pipefail

readonly INSTALLER_VERSION="0.1.0-dev"
readonly MANIFEST_URL="https://browser.wojticore.eu/releases.json"
# Pin this only to a fingerprint verified independently from the published key.
readonly TRUSTED_RELEASE_KEY_FINGERPRINT=""
SYSTEM=""
CHANNEL=""
ASSUME_YES=0
DRY_RUN=0
ALLOW_ARCH_FULL_UPGRADE=0
TEMP_DIR=""

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  RED=$'\033[31m'; RESET=$'\033[0m'
else
  RED=""; RESET=""
fi
info() { printf '%s\n' "$*"; }
error() { printf '%sError:%s %s\n' "$RED" "$RESET" "$*" >&2; }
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
  --yes                        Skip interactive selection/confirmation
  --dry-run                    Show the plan without changing the system
  --allow-system-upgrade       Permit pacman -Syu when installing on Arch
  --help                       Show this help
  --version                    Show installer version

Without --system, the installer detects the distribution and asks to confirm.
Without --channel, it asks which channel to install. It never substitutes an
unavailable channel. See the project site for a manual-download procedure.
HELP
}

while (($#)); do
  case "$1" in
    --system) (($# >= 2)) || { error '--system requires cachyos, arch, debian, ubuntu or fedora'; exit 2; }; SYSTEM="$2"; shift 2 ;;
    --channel) (($# >= 2)) || { error '--channel requires stable or development'; exit 2; }; CHANNEL="$2"; shift 2 ;;
    --yes) ASSUME_YES=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --allow-system-upgrade) ALLOW_ARCH_FULL_UPGRADE=1; shift ;;
    --help|-h) usage; exit 0 ;;
    --version) info "$INSTALLER_VERSION"; exit 0 ;;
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

if [[ -z "$SYSTEM" ]]; then
  SYSTEM="$(detect_system)" || { error 'unsupported or unknown Linux distribution; use --system cachyos, arch, debian, ubuntu or fedora'; exit 2; }
  [[ "$ASSUME_YES" -eq 0 ]] || { error '--yes requires explicit --system and --channel options'; exit 2; }
  answer="$(ask "Detected package family '$SYSTEM'. Continue? [y/N]" --system)" || exit $?
  [[ "$answer" == [yY] || "$answer" == [yY][eE][sS] ]] || { info 'Installation cancelled.'; exit 0; }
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
curl --fail --silent --show-error --location --retry 2 --connect-timeout 15 "$MANIFEST_URL" -o "$MANIFEST" || { error 'could not retrieve release metadata; no changes were made'; exit 1; }
if ! python3 - "$MANIFEST" "$CHANNEL" "$SYSTEM" <<'PY'
import json,sys
m=json.load(open(sys.argv[1])); c=m.get("channels",{}).get(sys.argv[2],{})
if not c.get("available"):
    print(f"Rose Browser {sys.argv[2]} is not published. No other channel will be selected.",file=sys.stderr); raise SystemExit(1)
if m.get("architecture") != "x86_64":
    print("No release is available for this architecture.",file=sys.stderr); raise SystemExit(1)
r=c.get("repositories",{}).get(sys.argv[3])
if not isinstance(r,dict) or not r.get("url") or not r.get("keyUrl") or not r.get("keyFingerprint"):
    print("Release metadata is missing signed repository configuration.",file=sys.stderr); raise SystemExit(1)
PY
then
  error 'release metadata did not authorize installation'; exit 1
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
curl --fail --silent --show-error --location --retry 2 "$KEY_URL" -o "$TEMP_DIR/rose-release-key.asc"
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
    if ! grep -Fq "[$REPO_NAME]" /etc/pacman.conf; then
      printf "\n[%s]\nServer = %s/\$arch\nSigLevel = Required DatabaseRequired\n" "$REPO_NAME" "$REPO_URL" | sudo tee -a /etc/pacman.conf >/dev/null
    fi
    sudo pacman -Syu --needed "$PACKAGE"
    ;;
esac
info "Rose Browser $CHANNEL installation completed. Launch with $PACKAGE."
