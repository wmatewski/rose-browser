# Privacy design

Rose Browser must preserve Firefox's security services while disabling telemetry, marketing, sponsored content and unnecessary network suggestions. Safety services such as certificate validation, phishing/malware protection, signed extension verification and security updates must not be disabled merely because they use network connections.

## Protection profiles

- **Standard:** built-in signed uBlock Origin, tracking protection, cookie/site-state isolation and HTTPS-Only with compatibility-oriented exceptions.
- **Strict:** Standard plus stronger Gecko fingerprinting protections, stricter cookies, WebRTC restrictions and reduced speculative connections. This is the intended default only after compatibility validation.
- **Maximum:** Strict plus session-data clearing, stricter fingerprinting and WebRTC controls, optional JavaScript blocking and compatibility warnings.

These are the target profiles; the in-browser profile selector and per-site exception UI are not implemented yet. The initial uBlock Origin package is pinned in [`distribution/addons.lock.json`](../distribution/addons.lock.json). The build checks its SHA-256 and extension ID and cryptographically verifies the AMO PKCS#7 signature over the signed manifest before including the original XPI. It does not independently establish the signing certificate's trust chain; Firefox's acceptance still needs confirmation in a built browser.

The first implementation must map profiles to existing Gecko controls and must not invent randomized fingerprints. A readable privacy panel must expose profile choice and site exceptions. DoH, HTTP/HTTPS/SOCKS5 proxy, Global Privacy Control and permission controls must remain user-configurable.

The project must publish an inventory of default network requests and their purpose. Rose Browser does not promise anonymity and does not replace Tor Browser.
