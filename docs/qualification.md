# Qualification record and commands

Keep source review, patch applicability, config preparation, compilation, package inspection, and physical hardware qualification as separate results. The first four can be done on THICCpad; hardware results require CrackBook and are not inferred from build success.

## Source and ordered patches

The kernel archive must match `docs/source-manifest.sha256`. Check the Arch packaging tag and immutable commit in `docs/upstream-references.md`. `scripts/validate-source.sh SOURCE_DIR` requires every pinned input, checks archive, packaging, config, and patch hashes, confirms source version and absence of a duplicate DDI quirk, then cumulatively applies Arch's three downstream patches followed by the three CrackBook patches to a disposable copy. `scripts/check-static.sh` checks the default-disabled parameter, exact DMI/PCI guards, indexed GMUX restriction, PCI reference cleanup, VGA export, and package naming.

## Build

Inspect `df -h`, `free -h`, and `nproc` first. Keep `MAKEFLAGS` conservative (four jobs used on THICCpad with 11 GiB RAM). Do not use `makepkg -s` on a host with DKMS workloads unless dependency changes are separately reviewed. `scripts/build-packages.sh` builds without installing packages and records output in `build/package-build.log`.

The Arch config must preserve `CONFIG_RUST=y`, `CONFIG_DRM_I915=m`, and `CONFIG_APPLE_GMUX=m`. In this session, `rust-bindgen` and `rust-src` were absent from the host and were verified from signed Arch package archives, then extracted under the project `build/` directory; no host package was installed.

## Package checks

After package generation, run `scripts/inspect-packages.sh`. It uses `pacman -Qip`, `bsdtar`, `modinfo`, and `sha256sum`; it confirms the isolated release and parameter and compares file ownership with available `linux-lts` sync file lists. Query installed ownership read-only with `pacman -Qo` for stock paths; do not install experimental packages for a collision test.

Create an independent initramfs only as a later preparation gate, naming the `linux-crackbook` preset and loading GMUX before i915 and amdgpu. Do not install packages or boot the experimental kernel in Phase 1.

## Future hardware qualification

Before any physical test, qualify SSH recovery from another host and preserve a known-good stock boot path. Collect PCI devices by address, kernel command line, `dmesg`, `lspci -nnk`, switcheroo state, and connector/link state. No hardware qualification is recorded yet.
