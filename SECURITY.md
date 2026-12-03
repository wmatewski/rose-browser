# Security Policy

Rose Browser is under active development and is not yet a supported release. Do not rely on it for sensitive browsing until a verified release and security process are available.

## Reporting a vulnerability

Please use GitHub's **Report a vulnerability** feature for this repository when private vulnerability reporting is enabled. Do not file exploitable details in a public issue. If private reporting is unavailable, contact the repository owner through the email listed on the GitHub profile and include a concise description, impact and reproduction steps.

## Release security

Release artifacts must have SHA-256 checksums, signatures, a verified signing-key fingerprint, an SBOM and provenance tied to the source commit and workflow. Missing or invalid attestations/signatures block publication. Security fixes from Mozilla must be triaged promptly; no automatic upstream merge is permitted.
