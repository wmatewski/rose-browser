# Rose Browser

**Less browser. More freedom.**

Rose Browser is an in-progress Linux browser project based on Mozilla Firefox ESR, Gecko and SpiderMonkey. It is intended to prioritize privacy, security, a focused native browser interface and low resource use.

> **Status: early development. No usable Rose Browser build or release is published yet.** The public project site and installer are live, but the installer refuses to make system changes while no verified channel is available. The repository currently tracks a pinned upstream source release and the work required to build and validate the browser. Do not install artifacts that are not published as verified releases by this project.

## Goals

- Linux x86_64 first; CachyOS, Arch Linux, Debian, Ubuntu and Fedora are the priority systems.
- Native Firefox interface and Gecko engine. No Electron, Chromium, CEF or WebView.
- Strict privacy defaults without disabling browser security controls.
- Independent Development and Stable package identities and profiles.
- Reproducible, signed distribution with checksums, SBOM and build provenance.

## Source and build

The Firefox ESR source version and expected SHA-512 are pinned in [`upstream/source.lock`](upstream/source.lock). The source is downloaded from Mozilla and verified against Mozilla's signed checksum manifest before extraction. See [Building](docs/building.md) for the current prerequisites and procedure.

A complete Firefox build needs a supported Linux build environment, significant RAM, disk space and time. This repository does not claim that a build or a Development release is complete until the browser has been built, run, packaged and tested on the target systems. See [package versioning](docs/package-versioning.md) for the APT, DNF and Pacman version mapping.

## Installation

There is no public Development or Stable release yet. Do not configure package repositories until a signed, verified release is available. The installer is at <https://browser.wojticore.eu/install.sh>; it fails closed while release metadata marks both channels unavailable. The project site is <https://browser.wojticore.eu>.

See [Cloudflare deployment status](docs/cloudflare-deploy.md) for the Worker and the GitHub secret needed to enable automatic site deployments.

## Security and privacy

Read [SECURITY.md](SECURITY.md), [the privacy design](docs/privacy.md) and [the threat model](docs/threat-model.md). Rose Browser is not an anonymity tool and is not a replacement for Tor Browser.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Changes to `main` require a reviewed pull request and passing required checks. Security issues can be reported privately through GitHub's private vulnerability reporting when enabled.

## License

Rose-specific changes are licensed under MPL-2.0. Firefox and bundled components retain their upstream licenses and notices. See [LICENSE](LICENSE) and the component notices included with the source distribution.
