# Threat model

## Goals

Reduce routine tracking, third-party cookie correlation, unwanted background activity and misleading browser marketing while preserving secure web browsing and user control.

## Out of scope

Rose Browser does not make users anonymous, hide IP addresses by itself, defeat a compromised operating system, protect against all browser zero-days, or replace Tor Browser. A distinctive customized browser can increase fingerprintability; customization therefore must avoid unnecessary per-user randomness and expose its privacy tradeoffs.

## Security boundaries

Keep Gecko site isolation/Fission, process sandboxing, TLS and certificate verification, signed WebExtensions and security updates. Treat extensions, websites, downloaded files, update metadata and build artifacts as untrusted until their signatures and provenance validate. Document each default network service and retain a way to update security data.
