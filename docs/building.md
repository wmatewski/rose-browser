# Building Rose Browser

## Current status

A complete source build has not yet been validated. The upstream pin is Firefox ESR 153.8.0esr. A Linux build needs Mozilla's supported compiler/toolchain and dependencies, substantial memory, disk and build time. The current development host has 7.5 GiB RAM, 8 CPU threads and about 200 GiB free disk; this may be insufficient for a reliable local build.

## Source verification

`build/scripts/fetch-upstream.sh` downloads the source archive, Mozilla's SHA-512 manifest and its detached signature, verifies the signature against the pinned Mozilla release-key fingerprint, verifies the archive hash, and extracts it. The exact upstream commit and archive digest are recorded in `upstream/source.lock`.

## Build

After prerequisites are available:

```sh
./build/scripts/fetch-upstream.sh
cd .cache/upstream/firefox-153.8.0
../../../../build/scripts/apply-and-build.sh
```

A successful `mach build` alone is not a Rose Browser release. Release acceptance also requires runtime, privacy, package, signature and GUI-session testing. See [release validation](release-validation.md).
