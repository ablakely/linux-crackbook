# Qualification record and commands

Keep source review, patch applicability, config preparation, compilation, package inspection, and physical hardware qualification as separate results. The first four can be done on THICCpad; hardware results require CrackBook and are not inferred from build success.

## Source and ordered patches

The kernel archive must match `docs/source-manifest.sha256`. Check the Arch packaging tag and immutable commit in `docs/upstream-references.md`. `scripts/validate-source.sh SOURCE_DIR` requires every pinned input, checks archive, packaging, config, and patch hashes, confirms source version and absence of a duplicate DDI quirk, then cumulatively applies Arch's three downstream patches followed by the three CrackBook patches to a disposable copy. `scripts/check-static.sh` checks the default-disabled parameter, exact DMI/PCI guards, indexed GMUX restriction, PCI reference cleanup, VGA export, and package naming.

## Build

Inspect `df -h`, `free -h`, and `nproc` first. Keep `MAKEFLAGS` conservative (four jobs used on THICCpad with 11 GiB RAM). Do not use `makepkg -s` on a host with DKMS workloads unless dependency changes are separately reviewed. `scripts/build-packages.sh` builds without installing packages and records output in `build/package-build.log`.

The Arch config preserves `CONFIG_RUST=y`, `CONFIG_DRM_I915=m`, `CONFIG_DRM_AMDGPU=m`, and `CONFIG_APPLE_GMUX=m`. `rust-bindgen` and `rust-src` were verified from signed Arch package archives and extracted under the project `build/` directory; no host package was installed. The full configured kernel and module build completed on THICCpad, including the kernel image and `apple-gmux.ko`, `i915.ko`, and `amdgpu.ko`. These artifacts establish compilation only.

An earlier build attempt was interrupted after the owner observed 97°C. Following the owner's cooling overhaul and continued thermal monitoring, the full build and package generation completed. During the subsequent package-only operation the observed CPU temperature peaked at about 91°C and later fell to the mid 60s. No thermal protection was changed.

## Package checks

After package generation, run `scripts/inspect-packages.sh`. It uses `pacman -Qip`, `bsdtar`, `modinfo`, and `sha256sum`; it confirms the isolated release and parameter and compares file ownership with installed or sync `linux-lts` file lists. It passed for both generated packages on THICCpad. Query installed ownership read-only with `pacman -Qo` for stock paths; do not install experimental packages for a collision test.

Generated package artifacts (not committed):

| Package | SHA-256 |
| --- | --- |
| `linux-crackbook-6.18.67-1-x86_64.pkg.tar.zst` | `dfeb40add09772d1b937a3d33a6e47bc1c7794a4d17eebc78679c4c882bd8dee` |
| `linux-crackbook-headers-6.18.67-1-x86_64.pkg.tar.zst` | `b6539a51637f894e6a4fc55e763285aa3257637d041598ec5b8753b5c3a0af9f` |

The source archive and every patch passed `makepkg --verifysource` from the local source cache. `scripts/validate-source.sh build/pristine`, `scripts/check-static.sh`, `bash -n PKGBUILD scripts/*.sh`, `makepkg --printsrcinfo`, and `scripts/inspect-packages.sh` passed. The first `--verifysource` run omitted `SRCDEST` and attempted a network fetch; DNS was unavailable in the sandbox. Re-running with `SRCDEST="$PWD/dist"` used the pinned local inputs and passed. No hardware behavior is qualified by these checks.

Create an independent initramfs only as a later preparation gate, naming the `linux-crackbook` preset and loading GMUX before i915 and amdgpu. Do not install packages or boot the experimental kernel in Phase 1.

## Future hardware qualification

Before any physical test, qualify SSH recovery from another host and preserve a known-good stock boot path. Collect PCI devices by address, kernel command line, `dmesg`, `lspci -nnk`, switcheroo state, and connector/link state. No hardware qualification is recorded yet.
