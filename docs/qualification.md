# Qualification record and commands

Keep source review, patch applicability, config preparation, compilation, package inspection, and physical hardware qualification as separate results. The first four can be done on THICCpad; hardware results require CrackBook and are not inferred from build success.

## Source and ordered patches

The kernel archive must match `docs/source-manifest.sha256`. Check the Arch packaging tag and immutable commit in `docs/upstream-references.md`. `scripts/compare-compiled-source.sh` verifies and extracts the full pinned archive when needed, requires every patched file in that complete tree, cumulatively applies Arch's three downstream patches followed by the three CrackBook patches to a disposable copy, then byte-compares every touched file with the actual compiled tree. It passed for all nine patched files. `scripts/check-static.sh` checks the default-disabled parameter, exact DMI/PCI guards, indexed GMUX restriction, PCI reference cleanup, VGA export, and package naming.

A prior check used `build/pristine`, a partial fixture. Because it lived under the ignored `build/` directory, `git apply` silently skipped untracked ignored source paths; that result is superseded. Validation now uses the kernel's `patch -Np1` preparation method, rejects incomplete source trees, and replays every patch against a full extraction of the checksum-verified 6.18.67 archive. The resulting nine touched source files matched the compiled tree byte-for-byte.

## Build

Inspect `df -h`, `free -h`, and `nproc` first. Keep `MAKEFLAGS` conservative (four jobs used on THICCpad with 11 GiB RAM). Do not use `makepkg -s` on a host with DKMS workloads unless dependency changes are separately reviewed. `scripts/build-packages.sh` builds without installing packages and records output in `build/package-build.log`.

The Arch config preserves `CONFIG_RUST=y`, `CONFIG_DRM_I915=m`, `CONFIG_DRM_AMDGPU=m`, and `CONFIG_APPLE_GMUX=m`. `rust-bindgen` and `rust-src` were verified from signed Arch package archives and extracted under the project `build/` directory; no host package was installed. The full configured kernel and module build completed on THICCpad, including the kernel image and `apple-gmux.ko`, `i915.ko`, and `amdgpu.ko`. These artifacts establish compilation only.

Focused GMUX review at the Phase 1 checkpoint: the experimental path is opt-in, checks the exact DMI and both PCI identities, and accepts only indexed GMUX. Its DDC `1` and display `2` writes match the driver's existing IGD route values. It verifies both registers before transferring VGA-default ownership; the VGA arbiter takes its own PCI reference. GMUX retains a reference to the previous default and releases both GPU references on the probe path. Probe errors and removal invoke rollback, which writes back the saved routes and default VGA device. Phase 2 adds rollback readback checks and reports success or mismatch. GMUX must load before i915/amdgpu for the early selection to affect initial probing. No broad probe-deferral changes from the T2 series were imported.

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

Before any new physical test, qualify SSH recovery from another host and preserve a known-good stock boot path. Owner-supplied pkgrel 2 Radeon-control and Intel/hybrid graphics qualification is recorded in `hardware-evidence.md`. Runtime PM remains unqualified and has not been activated.

## Phase 2 corrective candidate

Owner-supplied hardware evidence identified the Radeon guard bug: `PCI_VENDOR_ID_AMD` is `0x1022`, while this Radeon device reports PCI vendor `0x1002`, `PCI_VENDOR_ID_ATI`. The check is corrected and pinned-source numeric regression coverage compiles and runs assertions for Intel `8086:0d26`, Radeon `1002:6821`, and AMD vendor `1022` rejection. Individual DMI lookup/vendor/device and PCI lookup/vendor/device mismatches produce separate diagnostics. Register route verification reports expected and observed display/DDC values; rollback writes back the saved route and confirms or reports readback mismatch.

The full 6.18.67 kernel and configured module set compiled successfully for release `6.18.67-2-crackbook`. `scripts/compare-compiled-source.sh build/pristine-full "$PWD/build/linux-crackbook/src/linux-6.18.67"` confirmed all nine patched source files equal the ordered cumulative patch tree. The compiled `apple-gmux.ko` has release vermagic `6.18.67-2-crackbook`, exposes boolean `force_igd` with default false, and contains the individual identity, route-failure, rollback-confirmation, and rollback-mismatch diagnostics. Shell syntax checks, static checks, and the numeric PCI vendor regression passed.

Packages were generated on THICCpad without installation. The fingerprint from the prior candidate was verified before reusing the prepared tree; after the release update and rebuild, the final tree passed source comparison and received a new completed-build fingerprint. Package inspection used fresh extraction directories, matched package payloads to staging, verified kernel image and module vermagic/parameter, checked required headers build tooling, and found no ownership collision with stock `linux-lts` or `linux-lts-headers`.

| Package | SHA-256 |
| --- | --- |
| `linux-crackbook-6.18.67-2-x86_64.pkg.tar.zst` | `2dd7a1c5171b7e2d9461d79925ddd83714009dd97bd681a35bd7b897272fb86e` |
| `linux-crackbook-headers-6.18.67-2-x86_64.pkg.tar.zst` | `9a774a4373b36eff0aad26a3d65acd79a87bbf7ea609f3fe76d0b445788dd623` |

Phase 2 patch hashes: GMUX indexed routing `f74b8fed08bf8afa94e84e425b7b3a5b4c2d1ed0629f54f4ff87ad919614ce55`; GMUX diagnostics `f39d4813ef97534f0aca50db6f7169618769f5bc2b048bb31fc1ecbf139ec088`. The final completed-build fingerprint file SHA-256 is `33ad6df9e8e07c28981f5b61baa3d4c9e89a9a42c76d30f7a6d6d055901d19ae`. All pinned input hashes are recorded in `docs/source-manifest.sha256`. The Phase 2 package-only process observed 92°C peak CPU temperature during module compression; it cooled below 70°C afterward. Hardware compile and packaging do not qualify Intel routing.

The earlier Phase 2 paragraph above is historical and superseded by the owner's successful corrected Intel/hybrid test documented in `hardware-evidence.md`. That result qualifies pkgrel 2 graphics only. No runtime PM operation was performed.

## Phase 3 software qualification

`scripts/gen-grub-hybrid-entries.sh` is an output-only helper for three additive entries: hybrid with runtime PM disabled, hybrid with explicit experimental opt-in, and Radeon recovery. Its regression test checks repeatable output, all parameter variants, UUID handling, newline/CR and injection rejection, runtime-PM/unsafe override rejection, duplicate/missing root rejection, valid-UUID traversal rejection, and preservation of ordinary owner kernel arguments. The script never writes a bootloader configuration or invokes GRUB tools. The current THICCpad `/etc/grub.d/40_custom` is the stock empty template. CrackBook's `/boot/grub/grub.cfg` was not read or changed. The generator's additive output leaves any existing custom entries intact.

The pinned Linux 6.18.67 source review found fbcon's framebuffer unregister/rebind handling and documents a generic fbcon rebind direction. The physical `initcall_blacklist=sysfb_init` workaround is owner-qualified. No kernel framebuffer fix was implemented or compiled.

The source review found AMDGPU runtime-PM detection falls through to unavailable when ATPX is not usable, PCI `_PR3` is absent, and BACO is unsupported. Owner-supplied DSDT/SSDT evidence directly shows no `_PR3` nameseg on the `PEG0` root-port namespace. Linux 6.18.67 derives `has_pr3=false` from this condition; no runtime PM operation was attempted. See the full evidence hash manifest and disassembly procedure in `hardware-evidence.md` and `runtime-pm-analysis.md`.

The November 14 2026 GMUX runtime proposal is pinned by complete thread URL, Message-ID, and archive SHA-256 in `upstream-references.md`. Its T2-only power/PCI changes and review-thread concerns (including HDAU-coupled PCI state handling) require further compatibility work; its DMI list does not include MacBookPro11,5. See `runtime-pm-analysis.md` for staged design and safety gates.
# Pkgrel-3 software build record — 2026-12-12

The candidate was built on THICCpad with `JOBS=8 scripts/build-packages.sh`. The normal full Kbuild path produced Linux `6.18.67-3-crackbook`, the configured module set, and independent kernel and headers packages. The package-only script completed successfully. An optional bpftool Clang feature probe logged `-Wformat-security` during capability detection; it did not prevent kernel, module, or package generation. The highest sampled CPU package temperature during packaging was 85°C, below the owner's sustained 90°C reduction threshold.

Post-build source comparison confirmed that all 23 patched files in the compiled source tree match the cumulative validation tree. The completed fingerprint was recorded and then independently re-verified against pinned source, patch, config, compiled-source, and module-output inputs. The release string is `6.18.67-3-crackbook`.

Generated package hashes:

```text
fa9f339d9cdcdecefb31bdfe4a235f272499ebf57395a9964451ed61ae2bdb5a  linux-crackbook-6.18.67-3-x86_64.pkg.tar.zst
13298f2e67858e9a19f48b26b8640ad32c215c191c3c244bf6e96bfd4a4e8205  linux-crackbook-headers-6.18.67-3-x86_64.pkg.tar.zst
6cc52e1dc48e6a1e6b451617bc891171f9d56bfaa46ec7f976a5a30d26da2d6d  completed-build.sha256
```

Fresh extraction inspection passed for kernel image/module release pairing, `apple_gmux.force_igd`, `amdgpu.gmux_runpm`, embedded diagnostics/rollback strings, required headers build tools, and non-overlapping ownership against both stock Arch packages. Full cumulative patch validation passed. Static and shell syntax checks passed, as did the numeric PCI vendor regression and GRUB generator regression. The ACPI inspection regression could not run because `iasl` is not installed on THICCpad; it stopped at its explicit dependency check. ACPI source/evidence review remains documented separately.

This is source, build, and package qualification only. No candidate package was installed and no physical runtime PM operation was performed. The helper-level tests do not exercise or qualify all AMDGPU runtime callbacks; active external display/audio, PRIME wake, repeated transitions, system suspend, and powered-off register exclusion still require further source-level review and later separately authorized hardware qualification.

