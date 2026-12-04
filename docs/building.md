# Building Rose Browser

## Current status

A complete source build has not yet been validated. The upstream pin is Firefox ESR 153.8.0esr. A Linux build needs Mozilla's supported compiler/toolchain and dependencies, substantial memory, disk and build time. The current development host has 7.5 GiB RAM, 8 CPU threads and about 200 GiB free disk; this may be insufficient for a reliable local build.

## Source verification

`build/scripts/fetch-upstream.sh` downloads the source archive, Mozilla's SHA-512 manifest and its detached signature, verifies the signature against the pinned Mozilla release-key fingerprint, verifies the archive hash, and extracts it. The exact upstream commit and archive digest are recorded in `upstream/source.lock`.

## Build

Run from the repository root:

```sh
./build/scripts/fetch-upstream.sh
./build/scripts/apply-and-build.sh
```

The build script uses Mozilla Mach, downloads Mozilla's pinned compiler tools, installs the Rust version required by the pinned Firefox source into `.cache/rust` when the exact version is unavailable, configures sccache, and builds/package the browser. `MOZBUILD_STATE_PATH` can point at a persistent cache directory. It does not install system packages.

Set `ROSE_BOOTSTRAP=0` only when the Mozilla compiler tools are already present in `MOZBUILD_STATE_PATH`. Set `ROSE_BUILD_JOBS` to control parallelism; lower values reduce peak memory use. Release builds disable debug symbols to keep Rust linking memory and output size within the hosted runner budget. Generated source, toolchains and build output remain under `.cache/`.

The hosted Development workflow builds with one job on a GitHub Actions runner with 16 GiB RAM and adds 8 GiB temporary swap for Gecko linking. It restores the Gecko object directory and compiler caches at the start of each run, then explicitly saves a uniquely keyed checkpoint even when a build step fails, so a retry can continue incrementally. The configured timeout is 7 hours, although GitHub-hosted runners currently enforce a hard 6-hour maximum per job. Local compilation can exhaust RAM on workstations with about 8 GiB; use the hosted workflow for the full build instead. It publishes a Development release only after the archive launches headlessly and its checksums are signed.

A successful `mach build` alone is not a Rose Browser release. Release acceptance also requires runtime, privacy, package, signature and GUI-session testing. See [release validation](release-validation.md).
