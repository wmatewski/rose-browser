# Release validation checklist

A Development release is blocked unless all applicable checks have real recorded results:

- Firefox ESR source signature, signing-key fingerprint and SHA-512 validated.
- Pinned patches apply and a clean, reproducible build completes.
- Browser launches and core browsing, PDF, DevTools and WebExtensions work.
- Privacy defaults and network requests are inspected; Fission, sandbox, TLS and extension signatures remain enabled.
- Built-in signed uBlock Origin is present and usable.
- `.deb`, `.rpm` and `.pkg.tar.zst` install, upgrade and uninstall without overwriting Firefox or user data.
- Real install and launch on CachyOS, Arch, Debian, Ubuntu and Fedora, with KDE Plasma/GNOME and Wayland/X11 coverage recorded separately.
- SHA-256, package signatures, verified key fingerprint, SBOM and provenance are published.
- Repository metadata is monotonic, race-safe and rollback has been rehearsed.
- Landing page, public installer, package repositories, update metadata and HTTPS are checked end-to-end.

Unrun environments must be reported as unverified, not passed.
