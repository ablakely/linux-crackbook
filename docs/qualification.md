# Qualification record and commands

Keep source review, patch applicability, config preparation, compilation, package inspection, and physical hardware qualification as separate results. The first four can be done on THICCpad; hardware results require CrackBook and are not inferred from build success.

## Source and ordered patches

The kernel archive must match `docs/source-manifest.sha256`. Check the Arch packaging tag and immutable commit in `docs/upstream-references.md`. `scripts/compare-compiled-source.sh` verifies and extracts the full pinned archive when needed, requires every patched file in that complete tree, cumulatively applies Arch's three downstream patches followed by the three CrackBook patches to a disposable copy, then byte-compares every touched file with the actual compiled tree. It passed for all nine patched files. `scripts/check-static.sh` checks the default-disabled parameter, exact DMI/PCI guards, indexed GMUX restriction, PCI reference cleanup, VGA export, and package naming.

A prior check used `build/pristine`, a partial fixture. Because it lived under the ignored `build/` directory, `git apply` silently skipped untracked ignored source paths; that result is superseded. Validation now uses the kernel's `patch -Np1` preparation method, rejects incomplete source trees, and replays every patch against a full extraction of the checksum-verified 6.18.67 archive. The resulting nine touched source files matched the compiled tree byte-for-byte.

## Build

Inspect `df -h`, `free -h`, and `nproc` first. Keep `MAKEFLAGS` conservative (four jobs used on THICCpad with 11 GiB RAM). Do not use `makepkg -s` on a host with DKMS workloads unless dependency changes are separately reviewed. `scripts/build-packages.sh` builds without installing packages and records output in `build/package-build.log`.

The Arch config preserves `CONFIG_RUST=y`, `CONFIG_DRM_I915=m`, `CONFIG_DRM_AMDGPU=m`, and `CONFIG_APPLE_GMUX=m`. `rust-bindgen` and `rust-src` were verified from signed Arch package archives and extracted under the project `build/` directory; no host package was installed. The full configured kernel and module build completed on THICCpad, including the kernel image and `apple-gmux.ko`, `i915.ko`, and `amdgpu.ko`. These artifacts establish compilation only.

Focused GMUX review: the experimental path is opt-in, checks the exact DMI and both PCI identities, and accepts only indexed GMUX. Its DDC `1` and display `2` writes match the driver's existing IGD route values. It verifies both registers before transferring VGA-default ownership; the VGA arbiter takes its own PCI reference. GMUX retains a reference to the previous default and releases both GPU references on the probe path. Probe errors and removal invoke rollback, which writes back the saved routes and default VGA device. Rollback writes are currently best-effort and do not have a second readback check; physical qualification must inspect routing after any rollback diagnostic. GMUX must load before i915/amdgpu for the early selection to affect initial probing. No broad probe-deferral changes from the T2 series were imported.

An earlier build attempt was interrupted after the owner observed 97°C. Following the owner's cooling overhaul and continued thermal monitoring, the full build and package generation completed. During the later fingerprinted package-only run, observed CPU temperature peaked at about 90°C and fell back to the 60s. No thermal protection was changed.

Incremental builds and `NO_BUILD=1` packaging require a matching `build/completed-build.sha256` fingerprint. It binds the packaging recipe, verified source archive, Arch config, ordered patches, prepared `.config`, every patched source file, key kernel outputs, and every built `.ko`. Incremental reuse compares patched source before invoking makepkg; the fingerprint is recorded only after a successful build and post-build source comparison. A package-only run passed with the fingerprint and did not compile the kernel.

## Package checks

After package generation, run `scripts/inspect-packages.sh`. Each run extracts into fresh directories, compares the full extracted payload against package staging, verifies the packaged kernel image and GMUX readback-failure string, checks module parameter and vermagic, checks required module-build tooling, and rejects empty stock ownership lists before checking collisions. It passed for both generated packages on THICCpad. Query installed ownership read-only with `pacman -Qo` for stock paths; do not install experimental packages for a collision test.

Generated package artifacts (not committed):

| Package | SHA-256 |
| --- | --- |
| `linux-crackbook-6.18.67-1-x86_64.pkg.tar.zst` | `528ef79b6cd7214e389f452d5a9d7fb83170a013fa3c921418c6f7c869c7fd02` |
| `linux-crackbook-headers-6.18.67-1-x86_64.pkg.tar.zst` | `bfac8ef9aa0aced65d70ed70a76bf4774bffadc941f6ee78e9c4ec1dad6b3842` |

The source archive and every patch passed `makepkg --verifysource` from the local source cache. Full source comparison, build fingerprint verification, `scripts/check-static.sh`, `bash -n PKGBUILD scripts/*.sh`, `makepkg --printsrcinfo`, package-only generation, and fresh package inspection passed. The first `--verifysource` run omitted `SRCDEST` and attempted a network fetch; DNS was unavailable in the sandbox. Re-running with `SRCDEST="$PWD/dist"` used the pinned local inputs and passed. No hardware behavior is qualified by these checks.

Create an independent initramfs only as a later preparation gate, naming the `linux-crackbook` preset and loading GMUX before i915 and amdgpu. Do not install packages or boot the experimental kernel in Phase 1.

## Future hardware qualification

Before any physical test, qualify SSH recovery from another host and preserve a known-good stock boot path. Collect PCI devices by address, kernel command line, `dmesg`, `lspci -nnk`, switcheroo state, and connector/link state. No hardware qualification is recorded yet.
