# Signed Linux package repositories

The package workflow runs after a successful Development build and verifies the archive's signed checksums before creating signed `.deb`, `.rpm`, and `.pkg.tar.zst` packages. It signs APT and RPM repository metadata and the Arch packages and database. GitHub Releases stores the immutable package files; the browser Worker resolves the stable repository paths under `https://browser.wojticore.eu/packages/` and redirects package downloads to those release assets.

## Signing key

The package signing public key is [`distribution/keys/rose-browser-package-signing.asc`](../distribution/keys/rose-browser-package-signing.asc), also served at `https://browser.wojticore.eu/keys/rose-browser-package-signing.asc` after the landing Worker deployment. Its primary fingerprint is `E0802F2598E08974903D686C2F47DFEA7740DC2A`. The installer pins this fingerprint before it configures a system repository.

The private key is not stored in Git. GitHub Actions receives it from the `ROSE_PACKAGE_SIGNING_KEY_ASC` and `ROSE_PACKAGE_SIGNING_PASSPHRASE` repository secrets. An encrypted private-key backup and its passphrase are stored as separate mode-0600 files outside the repository. Rotate the key before its 2028 expiration and update the public key, installer fingerprint, and repository manifests together.

## Repository paths

- APT: `https://browser.wojticore.eu/packages/debian/<channel>` with the matching channel suite.
- DNF: `https://browser.wojticore.eu/packages/rpm/<channel>/x86_64` with both package and repository signature checks enabled.
- Pacman: `https://browser.wojticore.eu/packages/arch/<channel>/$arch` with package and database signatures required.

The release manifest advertises these repositories only after the package workflow has created their metadata and assets. The installer refuses a repository whose key fingerprint differs from its pinned value.

## Publishing prerequisites

The repository currently has no `CLOUDFLARE_API_TOKEN` GitHub Actions secret. The `Landing page deployment` workflow can build the Worker, but it skips deployment without that secret. The package workflow checks `/packages/health` and the live public-key fingerprint before it publishes repository metadata. Until a successful Worker deployment includes the package routes and public key, package publication stops safely and system repository URLs are not live. Configure a dedicated token limited to Workers Scripts:Edit on the Wojticore Group account and add it as that repository secret. Do not reuse Wrangler's local OAuth credentials.
