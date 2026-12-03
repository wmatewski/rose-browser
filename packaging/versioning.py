#!/usr/bin/env python3
"""Translate Rose release versions into native Linux package versions."""

from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import asdict, dataclass

STABLE = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$")
DEVELOPMENT = re.compile(
    r"^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)-dev\.(0|[1-9]\d*)$"
)


@dataclass(frozen=True)
class PackageVersions:
    channel: str
    source_version: str
    package_name: str
    apt: str
    rpm_version: str
    rpm_release: str
    pacman_pkgver: str
    pacman_pkgrel: str = "1"


def native_versions(version: str) -> PackageVersions:
    development = DEVELOPMENT.fullmatch(version)
    stable = STABLE.fullmatch(version)
    if development:
        major, minor, patch, serial = development.groups()
        base = f"{major}.{minor}.{patch}"
        return PackageVersions(
            channel="development",
            source_version=version,
            package_name="rose-browser-dev",
            apt=f"{base}~dev.{serial}",
            rpm_version=base,
            rpm_release=f"0.dev.{serial}",
            pacman_pkgver=f"{base}.dev.{serial}",
        )
    if stable:
        base = ".".join(stable.groups())
        return PackageVersions(
            channel="stable",
            source_version=version,
            package_name="rose-browser",
            apt=base,
            rpm_version=base,
            rpm_release="1",
            pacman_pkgver=base,
        )
    raise ValueError("version must be stable X.Y.Z or development X.Y.Z-dev.N")


def ensure_monotonic(current: PackageVersions, previous: str | None) -> None:
    if previous is None:
        return
    prior = native_versions(previous)
    if current.channel != prior.channel:
        raise ValueError("cannot compare package versions from different channels")
    if current.channel == "stable":
        current_parts = tuple(map(int, STABLE.fullmatch(current.source_version).groups()))
        prior_parts = tuple(map(int, STABLE.fullmatch(prior.source_version).groups()))
        if current_parts <= prior_parts:
            raise ValueError("stable version must increase monotonically")
        return
    current_parts = tuple(map(int, DEVELOPMENT.fullmatch(current.source_version).groups()))
    prior_parts = tuple(map(int, DEVELOPMENT.fullmatch(prior.source_version).groups()))
    if current_parts[:3] < prior_parts[:3]:
        raise ValueError("development base version cannot move backwards")
    if current_parts[:3] == prior_parts[:3] and current_parts[3] <= prior_parts[3]:
        raise ValueError("development serial must increase monotonically")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("--previous", help="previous Development version to enforce monotonicity")
    args = parser.parse_args()
    try:
        versions = native_versions(args.version)
        ensure_monotonic(versions, args.previous)
    except ValueError as exc:
        print(f"version error: {exc}", file=sys.stderr)
        return 2
    print(json.dumps(asdict(versions), sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
