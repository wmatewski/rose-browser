# Linux package versioning

Development and Stable use separate package identities. Development's source version is `0.1.0-dev.N` and `packaging/versioning.py` maps it to these native forms:

| Format | Development example | Stable example |
| --- | --- | --- |
| APT | `0.1.0~dev.1` | `1.0.0` |
| DNF/RPM | `Version: 0.1.0`, `Release: 0.dev.1` | `Version: 1.0.0`, `Release: 1` |
| Pacman | `pkgver=0.1.0.dev.1`, `pkgrel=1` | `pkgver=1.0.0`, `pkgrel=1` |

APT's `~` sorts a prerelease before its final version. RPM keeps the numeric upstream version separate from the `dev.N` release, and Pacman uses a dot-separated version accepted by `makepkg`. Package names remain `rose-browser-dev` and `rose-browser`, so both channels can be installed together.

Release automation must pass the previous Development version to `versioning.py --previous`. The command rejects a repeated or lower serial and a backwards base version. The Development workflow now packages the verified archive in all three formats and signs packages or repository metadata with the package signing key. See [signed Linux package repositories](package-repositories.md) for key custody and repository URLs. A Development tag is not publishable until the binary, install, signature and repository checks pass.
