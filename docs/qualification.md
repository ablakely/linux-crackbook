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

`scripts/gen-grub-hybrid-entries.sh` is an output-only helper for three additive entries: hybrid with runtime PM disabled, hybrid with the explicit experimental opt-in plus the fixed-external-route unplugged policy, and Radeon recovery. The latter policy requires no external display or HDMI/DP audio connection or hotplug for the entire boot; this candidate has no automatic external hotplug wake. The regression test checks repeatable output, parameter variants, UUID handling, newline/CR and injection rejection, runtime-PM/unsafe override rejection, duplicate/missing root rejection, valid-UUID traversal rejection, and preservation of ordinary owner kernel arguments. The script never writes a bootloader configuration or invokes GRUB tools. CrackBook's boot configuration was not read or changed. The generator's additive output leaves existing entries intact.

The pinned Linux 6.18.67 source review found that `fbcon_fb_unbind()` ignores registered but unmapped replacement framebuffers, while the later unregister callback updates the mapping without taking over the console. Patch 0021 addresses this generic handoff path; source application, the source-order regression, and focused `fbcon.o` compilation pass. The regression is run by `scripts/check-static.sh`. Physical console qualification and upstream review are pending. Keep the owner-qualified `initcall_blacklist=sysfb_init` workaround until a candidate with this patch passes a separate hardware test.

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

Fresh extraction inspection passed for kernel image/module release pairing, `apple_gmux.force_igd`, `amdgpu.gmux_runpm`, embedded diagnostics/rollback strings, required headers build tools, and non-overlapping ownership against both stock Arch packages. Full cumulative patch validation passed. Static and shell syntax checks passed, as did the numeric PCI vendor regression and GRUB generator regression. At the pkgrel-3 checkpoint `iasl` was unavailable; the ACPI regression has since passed using an isolated iASL 20260930 extraction under `build/acpica-review/`, with no host package installation.

The revision-3 result is source, build, and package qualification only. No candidate package was installed and no physical runtime PM operation was performed. Pkgrel-4 results below supersede the earlier statement that its source changes were uncompiled. The updated UML test kernel compiled, but execution was blocked by sandbox ptrace denial. Helper-level tests do not exercise or qualify all AMDGPU runtime callbacks; active external display/audio, PRIME wake, repeated transitions, system suspend, and powered-off register exclusion still require integration review and later separately authorized hardware qualification.

# Pkgrel-4 software build and package record — 2026-12-12

The candidate was built on THICCpad using `JOBS=8 scripts/build-packages.sh`. It produced the full configured kernel and module set, then independent kernel and headers packages for `6.18.67-4-crackbook`. The highest sampled CPU package temperature during this run was 86°C; it did not reach the owner's sustained 90°C concurrency reduction threshold. No host kernel, DKMS configuration, package database, or boot configuration was modified.

After compilation, the cumulative 13-patch series applied to the checksum-verified Linux 6.18.67 source. All 24 patched files matched the actual prepared/compiled kernel tree. The completed-build fingerprint was recorded against the source archive, patches, Arch configuration, generated release/configuration artifacts, patched files, kernel image, and built module outputs. The inspection helper was corrected to choose the current PKGBUILD release when older package files are present; the completed fingerprint was re-recorded after this helper change. Do not rely on the previous pkgrel-3 fingerprint.

Fresh extraction inspection passed. Extracted package payloads matched package staging; `vmlinuz`, kernel module directory and module vermagic matched `6.18.67-4-crackbook`; `apple_gmux.force_igd` and `amdgpu.gmux_runpm` parameters were present; headers contained `sign-file`, `modpost`, `objtool`, configuration, and symbol tooling. Kernel/headers ownership did not overlap, and package paths did not collide with nonempty installed stock `linux-lts` and `linux-lts-headers` ownership lists.

Regression outcomes: shell syntax, static guards, GRUB entry generator, numeric PCI identities, source manifest, cumulative patch application, and ACPI namespace inspection all passed. The ACPI regression used the isolated pinned iASL 20260930 binary under `build/acpica-review/`; no host package was installed. The updated UML KUnit source compiled, but test execution remains blocked by sandbox `ptrace: Operation not permitted`; no KUnit runtime pass is claimed for this candidate.

Package SHA-256:

```text
835657b8dc78457113d7aabcc8b5435fb8f9a95e7650fd17698f0cfd564481b8  linux-crackbook-6.18.67-4-x86_64.pkg.tar.zst
36bfd521c29713cbced214f820fcd33d5f676a3b56dfbf6dbdd3fffce8caa3a1  linux-crackbook-headers-6.18.67-4-x86_64.pkg.tar.zst
87c58000c7512bc5b54e78d522ebfcb569db263a6ce7624651101f76d2c5642e  completed-build.sha256
```

Pkgrel-4 patch SHA-256:

```text
edc486839643c2cc5d3894b8d2c28f5418ebde5ed28c5678604f492771584c76  patches/0010-amdgpu-gmux-external-route-policy.patch
2920e73a717a160bed2125479c18624e0f2530fcc6354098ab01351defd4db22  patches/0011-apple-gmux-initialize-completion-before-notify.patch
00685714682689028a8b1613f1b31e26c8c05be94e02c01d84795e5a533dc09e  patches/0012-amdgpu-detect-runtime-pm-once.patch
3a6df1c0b6f436f810c9b61d5faab03489bcb4d89f2275a60b09496d328c386d  patches/0013-amdgpu-gmux-suspend-rollback.patch
```

This result is software build and package qualification only. Pkgrel 4 was not installed, booted, or activated. GMUX route eligibility, external display/audio cases, physical power transitions, PRIME wake under runtime PM, system sleep, and thermal/battery effects remain unqualified on CrackBook. Preserve the physically qualified pkgrel-2 hybrid kernel and stock LTS recovery; no recovery-package installation has been performed.

# Pkgrel-5 software build and package record — 2026-12-12

Candidate: Linux `6.18.67-5-crackbook`, Arch packaging revision `pkgrel=5`. The build ran on THICCpad with `JOBS=8 scripts/build-packages.sh`. Kernel image, configured modules, kernel package, and headers package completed. No package was installed. Sampled package temperature peaked at 79°C, below the owner's 90°C concurrency reduction threshold. Disk space remained tight (about 15–17 GB free during the run); compilation and package generation completed without filling the filesystem.

The resume fingerprint matched before makepkg reused the prepared tree. After the build, cumulative patch application and source comparison passed: all 24 patched files in the actual compiled tree matched the independently prepared cumulative tree. A completed-build fingerprint was recorded and reverified. Fresh package extraction/inspection passed for package identity, release isolation (`6.18.67-5-crackbook`), kernel image, `apple_gmux.force_igd`, `amdgpu.gmux_runpm`, headers tooling, and package path coexistence with the installed stock `linux-lts` packages. The recovery fixture then passed a staged pacman transaction that installed revision 2, upgraded the primary package to revision 5 alongside the separate recovery package, removed the primary package, and confirmed revision-2 image/module files remained under the recovery package's own file list.

Generated package SHA-256:

```text
079c13ae0866183d0fe6ee0ba7210563ee762815be075b78a42c4db28a149504  linux-crackbook-6.18.67-5-x86_64.pkg.tar.zst
b63e94c82e08c9c402e37152c6809ca6deefd63f2029a5ed5eff19f73c479247  linux-crackbook-headers-6.18.67-5-x86_64.pkg.tar.zst
```

Completed-build fingerprint SHA-256 after qualification-tool inputs were included:

```text
20808411f42a19c84763b10567ae58b0c49b6f087ab21cd144fc216d3c94068c  completed-build.sha256
```

Pkgrel-5 switcheroo patch SHA-256:

```text
5300e81d075f0b0eb6c42d2cee31a8b34ddfdce3f7457eb765d3c15f78c91fa2  patches/0014-vga-switcheroo-gmux-only-readiness.patch
```

Regression outcomes: `scripts/check-static.sh`, GRUB generator regression, numeric PCI identity regression, switcheroo GMUX-domain source regression, ACPI inspection regression using the isolated iASL under `build/acpica-review/root/usr/bin/`, cumulative source validation during the build, post-build 24-file comparison, package inspection, completed fingerprint verification, and synthetic recovery-package coexistence all passed. The ACPI test did not use or install a host package. The standalone UML KUnit run is not claimed for pkgrel 5; the known helper-level suite passed on the earlier pkgrel-3 checkpoint, while full production callback coverage remains outstanding. Shell syntax validation passed for the changed recovery test; the full repository syntax sweep is rerun at this checkpoint.

The build log contains non-fatal Arch/toolchain warnings: makepkg reported the headers payload contains `$srcdir` references in Rust metadata, and fakeroot emitted `payload not recognized` while packaging those Rust files; makepkg still returned success and the fresh package content checks passed. The optional bpftool feature probe also reports `-Wformat-security` and uninitialized-value compiler warnings in its bundled libbpf sources; these did not fail the kernel, configured module, or package build. The `make -j` jobserver warning for nested bpftool builds also remains. These warnings should be reviewed in future packaging maintenance.

The recovery-package test validates pacman ownership behavior with synthetic revision-2 files only. The real revision-2 kernel image, matching initramfs, and full module tree were not present on THICCpad; no actual recovery package has been built or installed. No pkgrel-5 physical boot or GPU power transition occurred. Revision 2 (`6.18.67-2-crackbook`) and stock Arch LTS remain the only established recovery/boot baselines. Runtime PM, external-display unplugged-policy correctness, PME/hotplug wake, audio dependencies during physical power transitions, PRIME wake under runtime PM, suspend/resume, battery impact, and real recovery bootability remain unqualified.

# Pkgrel-6 software build and package record — 2026-12-13

Candidate: `6.18.67-6-crackbook`. The complete configured kernel and module set compiled on THICCpad with eight build jobs. The kernel and headers packages were generated successfully. The slow mechanical drive extended cumulative fingerprinting and package staging; the build was left running to completion. Highest sampled CPU package temperature was 86°C during module compression; subsequent samples fell to the 50s. No 90°C sample was observed. Disk free space fell to approximately 13–15 GiB during packaging. No host package was installed and no host kernel, NVIDIA configuration, or boot setup was changed.

The cumulative ordered patch series applied successfully to the pinned Linux source. All 28 patched source files matched the actual compiled tree. The completed-build fingerprint verification passed for source, patch series, configuration, compiled source, and module outputs. Fresh extraction inspection passed for package staging equivalence, kernel image and module release `6.18.67-6-crackbook`, `apple_gmux.force_igd`, `amdgpu.gmux_runpm`, header build tooling, and non-overlapping file ownership against installed `linux-lts` and `linux-lts-headers` packages.

## Revision 7 source correction and helper test execution (2026-12-13)

Patch 0017 changes the GMUX AMDGPU runtime-suspend callback's PCI-D3hot rollback-failure branch to return the original transition error. Before this fix it returned success after driver rollback failed, which could let switcheroo remove GMUX power and report a suspended PM state. The branch retains the existing no-hardware-access quarantine. The ordered patch series, including patch 0017, applied cumulatively to the pinned Linux 6.18.67 source and passed `tests/test-gmux-suspend-rollback-error.sh`.

The helper KUnit suite ran under QEMU x86_64 rather than UML, avoiding the sandbox's ptrace denial. Command: `python3 tools/testing/kunit/kunit.py run --arch x86_64 --build_dir /home/aaron/projects/linux-crackbook/build/kunit-qemu-r7 --kunitconfig /home/aaron/projects/linux-crackbook/tests/kunitconfig --jobs 4 --timeout 180 --summary 'apple-gmux-power-transition.*'`. It passed all 13 tests. QEMU used TCG; `/dev/kvm` was unavailable. This compiled a test-focused KUnit kernel, not the configured AMDGPU production callbacks. It does not qualify GMUX I/O, the AMDGPU PM callbacks, PCI rail sequencing, or physical hardware. Spot thermal readings during/after this four-job test build were 55–65°C; sampling was not continuous, so these are observed readings rather than a peak measurement.

`tests/test-applesmc-charge-key-helper.sh` passed synthetic fixtures for decimal parsing, bounded key count and data length, exact read length, and BCLM output. Four older 491 MiB package-inspection extraction directories were removed after confirming no makepkg/pacman process was active; the newest extraction and every package archive/build fingerprint were retained. Disk space recovered from about 13 GiB to 15 GiB, then the QEMU source/output trees consumed about 2 GiB; current free space is approximately 13 GiB. No full candidate kernel build or package was produced for pkgrel 7.

At revision 6, the `amdgpu_drm_release()` hook ran before DRM `postclose` and did not hold a runtime-PM reference; it flushed/waited eviction fences and tore down userqueues. `postclose` also performed VM/scheduler/BO cleanup after a failed resume, and Verde PRT cleanup could execute `RREG32`/`WREG32`. Patch 0018 below closes the ordinary runtime-suspend lifetime gap. Forced removal, system sleep, and device-loss teardown remain unqualified. Revision 2 package archives are still unavailable locally; the real recovery package remains unbuilt.

Patch 0018 now retains a GMUX runtime-PM usage reference for each successful DRM file from AMDGPU open through DRM core release, eviction-fence/userqueue cleanup, and AMDGPU postclose VM/context/BO cleanup. The PM reference is acquired before flushing delayed IB-test work; failed opens release the acquired reference and do not transfer it to `fpriv`. A locked `filelist` check remains in runtime suspend as a defensive condition. This prevents ordinary GMUX runtime suspend while file-owned resources are live, closing the earlier open-to-list and list-removal-to-postclose windows. The lifetime policy is conservative: an application or X server retaining a Radeon DRM FD prevents idle suspension. Forced removal, system sleep, and device-loss teardown still need a verified failure contract, so the source-level blocker is narrowed but not closed.

For patch 0018, `scripts/validate-source.sh build/runtimepm-pristine` applied the full 18-patch series to a disposable cumulative tree. `tests/test-gmux-open-file-gate.sh` passed against production source and checks PM acquisition before delayed work, atomic active-client accounting on open/failure/close, retention through cleanup, runtime-suspend and system-sleep gates, and preservation of AMDGPU release-wrapper cleanup. A focused production configuration successfully compiled `amdgpu_kms.o`, `amdgpu_drv.o`, and `amdgpu_device.o`. The initial focused builds exposed two integration errors (the helper's original private-header location and a nonexistent PM usage-count API); both were corrected before the successful compile. The updated QEMU x86_64 helper KUnit suite passed 14 tests under TCG; it exercises only the shared busy-gate helper among this new code and does not execute AMDGPU open/release callbacks or atomic PM accounting. No full kernel compile, package build, or physical runtime-PM transition was performed for this source update; pkgrel 7 artifacts are not qualified. Patch 0018 SHA-256: `1515e94b80cd5f08972ba63f470d482165a38b37754017a8273f72c8780f546e`.

### pkgrel 8 implementation review — DRM internal-client guard

The source audit found that Linux 6.18.67 DRM fbdev clients are created through `drm_client_open()`, which adds their `drm_file` to `filelist_internal` without calling AMDGPU's userspace `.open` callback. Patch 0018's PM reference accounting therefore does not cover internal DRM clients. Patch 0019 checks both DRM file lists under `filelist_mutex` and refuses GMUX runtime suspend while either list is nonempty. This deliberately fails closed; AMDGPU's probe calls `drm_client_setup()` whenever its connector list is nonempty, so a persistent fbdev client may prevent Radeon runtime suspension for the entire device lifetime. That live behavior must be checked before any runtime-PM activation. The change increments `pkgrel` to 8 because it changes kernel runtime-suspend policy.

Patch 0019 SHA-256: `ad9ea3221cabc8f74efdd3884c5b89015390fd6df29fa646388532f0e73ad6a0`. The ordered 19-patch series applied cumulatively to pinned Linux 6.18.67. `tests/test-gmux-internal-client-gate.sh`, `tests/test-gmux-open-file-gate.sh`, and the GMUX rollback regression passed. Focused production compilation of `amdgpu_drv.o` passed. GRUB, PCI numeric identity, switcheroo-domain, ACPI/iASL, applesmc helper, static source, recovery ownership, shell syntax, PKGBUILD metadata, and source-manifest checks passed. No full kernel build/package or physical runtime-PM operation is claimed for pkgrel 8.

The owner-supplied ACPI/PCI evidence directory was checked for additional recovery and battery inputs. It contains no revision-2 package, initramfs/module payload, or applesmc BCLM/BFCL readout. GitHub currently has no published release or Actions artifact containing the revision-2 recovery package. Recovery-artifact construction and actual SMC capability therefore still require owner-provided inputs.

At the pkgrel-8 checkpoint, the refresh tooling was exercised against the pinned Arch packaging commit `cd91d10772197136f6f917b859b4b2b99d99b7c4`, Linux source archive SHA-256 `5101aecb9198c8153f6915b5f5186333b8e5f01b7f19ae465f39c14dc3a0a54c`, Arch config SHA-256 `97daf031987d101e996715376de23e7ffbe56d47157252adae39013017e70a9c`, and the then-current 22-patch ordered series; every patch classified `APPLIES`. The manifest helper rejected a synthetic package/source version mismatch and bad source hash. This validates the local refresh workflow for the current baseline only; it does not validate signature handling or discover a newer Arch package. The applesmc regression now detects a synthetic selector change; the real interface remains non-atomic across sysfs attributes, so the helper cannot prevent concurrent selector races.

### pkgrel 9 source-only system-sleep guard

Patch 0020 adds an AMDGPU GMUX client-count recheck in the system `suspend`, `freeze`, and `poweroff` callbacks, in addition to the earlier `prepare` veto. This covers the ordinary late-open window between `prepare` and actual device suspension. The ordered 20-patch series applied, `tests/test-gmux-system-sleep-gate.sh` passed on the cumulative production source, the open-file and internal-client source regressions passed, and a focused production compile of `amdgpu_drv.o` passed. The synthetic recovery-package coexistence test passed with pkgrel 9. The compile/test output directories are under `build/amdgpu-focused-r20` and `build/patch-validation`.

Patch 0020 SHA-256: `e21bafae509183c9c64d80f868a2b8c036aff9c39c5e51992448fe194c1b5c84`. This is not a full kernel/package build, callback execution, PM-core ordering test, or physical system-sleep/runtime-PM qualification. Forced removal/device-loss cleanup remains a source-level blocker.

The owner supplied additional revision-2 dual-display evidence: after Xorg restart/manual HDMI restore, Intel card0 pipe A drives eDP-1 at 2880x1800/337750 kHz with a 2880x2880 primary framebuffer and source offset `0x1080`; Radeon card1 CRTC 0 drives HDMI-A-3 at 1920x1080/60, 148500 kHz, XR24 linear; Radeon eDP-2 is connected but has no CRTC. The simultaneous recovered steady state passes, while display sleep/wake fails and Xorg restart recovers. The supplied boot arguments do not request GMUX runtime PM. Exact pinned source confirms DC status 28 and shows both connector mode validation and active atomic-state construction can reach the stream-add path. This makes eDP mode probing plausible but does not identify which path ran or establish root cause. `tests/test-amd-dc-status-mapping.sh` passes as a source regression; no display patch, new candidate package, or hardware fix is claimed. See `docs/display-wake-failure.md` and `docs/hardware-evidence.md`.

The source regressions `tests/test-gmux-remove-device-loss.sh` and `tests/test-amd-dc-status-mapping.sh` pass against the cumulative pinned tree. The former verifies removal ordering, unplugged fence completion, common MMIO guards, and Verde indirect accessor use of those guards; the latter checks the status mapping and eDP mode-probe source path. Both are static tests, not callback execution. Existing applicable shell/source tests, patch-series audit, source-refresh manifest fixtures, GRUB regression, numeric PCI regression, switcheroo-domain regression, applesmc helper, and ACPI inspection using the isolated pinned iASL 20260930 binary passed. These changes do not alter kernel source beyond the already described pkgrel-9 patch series. No full kernel rebuild was started; pkgrel-9 remains focused-object compiled only, and the pkgrel-6 packages remain the latest complete software-qualified candidate.

## Generic framebuffer handoff work — 2026-12-13

Pinned-source review found a missing fbcon handoff when `fbcon_fb_unbind()` sees no console-mapped alternative even though another framebuffer is already registered. The later unregister callback updates `info_idx` and the mapping but does not rebind fbcon. Added separate patch 0021, pinned it in PKGBUILD and `docs/source-manifest.sha256`, added cumulative-series coverage, and advanced the next kernel release to `6.18.67-10-crackbook`.

The test applies patch 0021 to the verified Linux 6.18.67 source file and confirms the actual `fbmem.c` unbind/remove/unregister ordering. Cumulative application of all 21 patches passed. `checkpatch.pl --no-tree --strict` reports zero errors, warnings, or checks. The focused `drivers/video/fbdev/core/fbcon.o` target compiled with the configured kernel tree and eight jobs. The prepared pkgrel-6 tree's original fbcon source, object and command file were restored byte-for-byte afterward. Kbuild had also synchronized generated config files without the prepared Rust environment; `.config`, `version`, `Module.symvers`, `include/config/auto.conf`, `include/config/auto.conf.cmd`, `include/generated/autoconf.h`, and `include/generated/compile.h` were restored from the retained pkgrel-6 headers payload. The five build-fingerprint configuration/output hashes match their recorded values. A fresh completed-build fingerprint verification rejected incremental reuse after PKGBUILD/patch inputs changed, as required. Shell syntax, source manifest, static checks, GRUB/ACPI/PCI/runtime-PM, recovery fixture, display-wake, HDA-link, and source-refresh regressions passed. The synthetic recovery fixture now models pkgrel 10 replacing pkgrel 2.

This is source/application/object-build qualification only. The generic fix has not been upstream-reviewed, full-kernel compiled, packaged, or physically qualified. Keep `initcall_blacklist=sysfb_init`; no CrackBook framebuffer boot with this patch has occurred. Latest fully compiled/package-inspected candidate remains pkgrel 6; pkgrel 9 remains source-qualified/focused AMDGPU object compiled, and pkgrel 10 is not yet built.

Regression outcomes: `bash -n PKGBUILD scripts/*.sh tests/*.sh`, `scripts/check-static.sh`, GRUB generator, PCI numeric identity, switcheroo-domain source wiring, ACPI inspection using the isolated iASL 20260930 tool, cumulative source/patch validation, compiled-source equality, completed-build fingerprint verification, fresh package inspection, and staged recovery-package upgrade/removal all passed. The recovery fixture uses synthetic revision-2 files; extraction emitted expected ownership warnings under the unprivileged sandbox. The UML KUnit suite was not rerun in this build batch; prior attempted execution was blocked by sandbox ptrace denial, so this record does not claim a KUnit runtime pass. These tests do not exercise physical rails or the full AMDGPU/switcheroo callbacks.

The build log contains non-fatal nested bpftool probe diagnostics (`-Wformat-security` rejected by `-Werror` during feature detection, plus bundled libbpf maybe-uninitialized warnings), nested make jobserver warnings, expected package checks for the absent `/doesnt/exist` modules-install staging path, and Rust header payload `$srcdir`/fakeroot warnings. The top-level build and package command returned success; fresh package verification passed.

## 2026-12-13 follow-up: GPU HDA PM dependency and regression sweep

The exact Linux 6.18.67 PCI fixup, PM core, and HDA controller were reviewed after checking the captured CrackBook device link. The PCI final fixup links same-slot HDA function 1 to display function 0 with `DL_FLAG_STATELESS | DL_FLAG_PM_RUNTIME`; it permits runtime PM on the consumer. The PM core obtains the linked supplier reference before the consumer resume callback and releases it after consumer suspend. The AMD/ATI HDA controller recognizes a function-1 client on a function-0 GPU through GMUX detection, enables its runtime-PM path, and registers the audio client with switcheroo. HDA suspend touches the controller before the PM core releases the GPU supplier; HDA resume runs after supplier resume. Its idle check refuses suspend while a codec is powered. The GMUX GPU PM-domain callback does not invoke the manual switcheroo audio callback, so the device link is the runtime supplier dependency; no duplicate AMDGPU-specific link is justified. This is source-level ordering evidence, not proof of all audio stream lifetimes or powered-off audio behavior. The expanded `tests/test-gpu-hda-runtime-link.sh` verifies the source archive hash and checks the PCI fixup, PM-core supplier sequence, HDA callbacks, and switcheroo runtime path.

The applicable shell/source suite passed on 2026-12-13: shell syntax, static guards, display collector bounds, GRUB entries, PCI numeric identities, switcheroo domain, GPU-HDA PM link, applesmc synthetic fixtures, open/internal-client/system-sleep/remove gates, AMD Display Core status mapping, suspend blockers and rollback, ordered patch audit, refresh manifest, staged recovery coexistence, ACPI inspection using pinned iASL, and every source-manifest checksum. The two `REVIEW BLOCKER` messages from the removal regression are expected and remain unresolved: the GMUX-unready remove path can enter atomic/DC/HPD/IRQ teardown, and postclose VM/CSA/seq64 cleanup can overlap KMS/IP finalization.

No kernel source patch changed, so no full kernel build or package rebuild was started. Pkgrel 6 remains the latest fully compiled and package-inspected candidate; pkgrel 9 remains focused-object compiled only. Revision-6 package archives are present in `packages/` and their hashes match the records above. The revision-2 package/module recovery inputs remain absent from the THICCpad home search; the real recovery package is still unavailable. Free space was 78 GiB after the regression run; no compilation temperatures apply to this source/test-only work.

Package SHA-256:

```text
572a91da1a7016005a67524ec7b9191fcf4afe84e5bdc4ae1777761bdf6e8daf  linux-crackbook-6.18.67-6-x86_64.pkg.tar.zst
3836399369c3657a88c7227c769ce8ffc70956d25e9afe6c4f456a37a135a42c  linux-crackbook-headers-6.18.67-6-x86_64.pkg.tar.zst
44a10f35b1a7ca6d3e890af12cab2e9197e4210bc656f17be7bd2d6838bc8abf  completed-build.sha256
```

This is source, build, and package qualification only. Pkgrel 6 was not installed, activated, or physically booted. The runtime-PM opt-in remains unqualified on hardware. External-display wake, HDMI routing/audio dependencies, PRIME wake with the Radeon suspended, actual rail state, repeated transitions, suspend/resume, and battery behavior remain open. A further source audit found that the current failed-resume postclose handling suppresses UVD/VCE close-job submission but does not quarantine all subsequent CSA/seq64/VM teardown and fence waits. This is a source-level blocker for physical runtime-PM qualification; it must be resolved and compiled in a new package release before any transition test. Revision 2 and stock LTS remain the only established recovery boot baselines.



# Failed-resume Display Manager IRQ guard — pkgrel 11 source checkpoint

Patch 0022 (`sha256 5b1f4c30ac40a78f3cda07c71262bc445e59331ad4209475749f16ebaa66d1ba`) places the existing AMDGPU hardware-readiness predicate ahead of Display Core interrupt set, acknowledgement, generic IRQ dispatch, and already-queued low-priority handler work, and propagates `-ENODEV` through interrupt-disable callbacks. `amdgpu_dm_irq.o` focused compilation passed against the retained pkgrel-6 configured source tree with the isolated Rust/bindgen toolchain. The original pkgrel-6 source file, object and command file were restored and compared after compilation. Peak sampled CPU package temperature during the final focused compile was 59°C. Earlier attempts remained below 60°C.

The 22-patch cumulative source application, PCI numeric identities, static suite, production-source IRQ guard checks, recovery-package synthetic fixture updated for pkgrel 11, shell syntax, source manifest, and `makepkg --printsrcinfo` passed. The production-source checks do not execute interrupt callbacks. Two initial focused-build attempts failed before reaching C compilation because the isolated `bindgen` was absent from PATH, then because direct Kbuild target selection omitted AMD display include context; the corrected invocation used the isolated toolchain and the AMDGPU composite-object path and compiled successfully.

This is source, application, static regression, and focused-object qualification only. The full kernel and packages were not rebuilt; package release 11 cannot reuse old build outputs because source fingerprints changed. Atomic/DC shutdown on failed resume and postclose-versus-`fini_hw` resource teardown remain blockers. No candidate was installed or physically activated; runtime PM remains unqualified.

# Failed-resume KMS shutdown gate — pkgrel 12 source checkpoint

Patch 0023 (`sha256 52678257e0da1018bcf9c9a6c2b41e151a74fd4d4a153d3be60caac609229138`) skips `drm_helper_force_disable_all()` and `drm_atomic_helper_shutdown()` in `amdgpu_device_fini_hw()` when AMDGPU's existing hardware-access quarantine predicate is true. The ordinary hardware-ready shutdown path is preserved. The pinned DRM core registers managed mode-config cleanup, and the production-source regression verifies the registration plus encoder, connector, plane, CRTC, blob, framebuffer and deferred connector-work cleanup operations.

The cumulative 23-patch source application passed against `build/fbcon-pristine-full`. The expanded production-source regression passed after applying patch 0023 to the cumulative KUnit source fixture. The check covers source ordering and presence, not runtime callback execution, concurrency, all driver-specific destroy callbacks, or physical power sequencing. A focused `amdgpu_device.o` compile passed after applying only patch 0023's hunk to the retained pkgrel-6 configured source tree; its original source, object, and Kbuild command file were restored and compared byte-for-byte.

No full kernel build or package generation was performed. Pkgrel 6 is still the latest full build and package candidate; pkgrel 12 is source-qualified and focused-object compiled only. The postclose VM/CSA/seq64 versus KMS/IP finalization race remains unresolved. Runtime PM remains unqualified; no candidate was installed or activated and no physical Radeon power transition occurred.

# GMUX close/remove ordering — pkgrel 13 source checkpoint

Patch 0024 (`sha256 6d58b663c73d3001563fd16d92fa8d4895c39851c2188884e2f4a2d092d74bc0`) serializes the AMDGPU GMUX file-release/postclose lifecycle with PCI removal. Closes already inside `drm_dev_enter()` keep the guard through `drm_release()`. New closes after unplug wait for a completion signaled after KMS/IP and PCI teardown, with GMUX hardware access marked unavailable before late cleanup begins. Non-GMUX behavior remains unchanged.

The cumulative 24-patch application passed against the pinned pristine Linux 6.18.67 source. The production-source regression covers remove/release ordering, managed DRM cleanup, completion setup and signal placement, force completion before IP teardown, UVD/VCE hardware-job guards, and mapping-unlink operations. It is static and does not execute the close/remove race, callbacks, or fence behavior. The helper KUnit suite ran 14/14 under QEMU x86_64 TCG using four build jobs; `/dev/kvm` was unavailable. This suite exercises shared helper code, not AMDGPU/DRM release callbacks.

Focused configured-tree compilation of `amdgpu_device.o` and `amdgpu_drv.o` passed; original source, object and Kbuild command outputs were restored and byte-compared after the check. Peak sampled CPU package temperature was 59°C; disk free space was 76 GiB. `tests/test-recovery-package-coexistence.sh` passed for pkgrel 13 using a synthetic revision-2 fixture. The complete shell regression sweep, ACPI test with pinned isolated iASL, static checks, source manifest, `makepkg --printsrcinfo`, cumulative 24-patch validation and recovery fixture passed. Pacman/fakeroot emitted expected ownership warnings in the unprivileged staged root.

Pkgrel 13 is not fully compiled or packaged. Pkgrel 6 remains the last complete kernel and headers package. Source policy is currently fail-closed but practically prevents idle suspension on the observed display topology: connected Radeon eDP, configured AMDGPU fbdev internal client, and the lifetime PM reference for open DRM files each block runtime suspend. These gates must not be weakened until mmap/VRAM use, idle client handling, fbdev, and close-time cleanup have a coherent PM contract. No package was installed, no experimental boot was attempted, and no physical Radeon transition occurred.

# Failed-resume IRQ quiesce — pkgrel 14 source checkpoint

Patch 0025 (`sha256 c6e873c7474674f3920fb8fffcc51e1d46d239f18d5b3bd2d126a1c6888538b6`) gates the hard IRQ and three deferred IH workers before `amdgpu_ih_process()` can read interrupt registers. On the GMUX access-loss path, `amdgpu_device_fini_hw()` synchronizes the host IRQ and cancels the IH work before IP teardown removes registered callbacks. Normal non-GMUX interrupt handling is unchanged.

The patch applies to the cumulative patch-24 source fixture, and `tests/test-gmux-remove-device-loss.sh` statically checks the production guard and ordering. Patch review and compilation remain in progress; no full kernel build or package was produced for pkgrel 14. The patch does not cover all asynchronous DC/IP work or independently prove all late VM/BO cleanup safe. No package was installed, no experimental boot occurred, and no physical power transition was performed.


# Failed-resume teardown source correction — pkgrel 15

Patch 0026 (`sha256 c0eec29b7ef4e020005075b0e636d555ca4fd41bd6b7ca9e5c71181a41b29fc4`) corrects patch 0025's `fini_hw()` ordering: in the GMUX no-access quarantine branch, it drains host IRQ/deferred IH work first and skips IP power/clock ungate callbacks. The accessible branch retains the ordinary ungate callbacks. The ordered 26-patch series applies to the verified Linux 6.18.67 source.

Checks completed: shell syntax; source-manifest SHA-256 validation; cumulative patch application; `test-gmux-remove-device-loss.sh` static production-source assertions; `scripts/check-static.sh`; the applicable shell regression suite; `makepkg --printsrcinfo`; and the QEMU TCG `apple-gmux-power-transition` KUnit suite (14/14 pass). Focused `amdgpu_irq.o` and `amdgpu_device.o` compilation succeeded. That object compile used the existing pkgrel-6 configuration with current cumulative patched source files temporarily overlaid; source files, objects and command records were restored, and generated configuration files were restored from the matching pkgrel-6 headers payload. This is not a full pkgrel-15 kernel build, package, or fingerprint.

Patch/source tests are static and do not execute teardown concurrency or callbacks. No full kernel or package build was run, no package was generated or installed, and no physical runtime PM or display test occurred. DC/IP work cancellation, remaining hardware-facing callbacks, DRM postclose fence/VM lifetime, and PM-core state remain blockers.


# IRQ teardown callback guard — pkgrel 16 source work

Patch 0027 (`sha256 097b295f340471ba624f3917cfb75fba7ee4924775f006a6d61c584e17fcba8e`) prevents `amdgpu_irq_disable_all()` from invoking registered per-IP interrupt callbacks after GMUX access is quarantined. Its guard executes before taking `adev->irq.lock`; normal accessible-device behavior is unchanged. A production-source assertion covers this ordering. The ordered 27-patch source validation, source-manifest verification, production-source regression, focused `amdgpu_irq.o` compile, `makepkg --printsrcinfo`, and QEMU TCG helper KUnit suite (14/14 pass) succeeded. The focused compile used the pkgrel-6 prepared configuration with the current patched source overlaid temporarily, then restored source, target object/command file, and generated config. No full pkgrel-16 build/package or physical test has been performed.

# Pkgrel 17 — queued Display Core work guard (source/focused-object qualification)

Patch 0028 (`sha256 2c8da2b03e1a78588bac1929aa66b9c88183cdd66cc555631965fee41df73d20`) adds GMUX access-quarantine checks to the queued AMD Display Core idle-optimization and vblank-control workers. The vblank worker still releases its retained stream and work allocation on the guarded exit. This prevents a queued worker that observes the access-loss state from proceeding into the guarded DC calls; it does **not** serialize a transition racing a worker already executing inside DC.

`perl build/fbcon-pristine-full/scripts/checkpatch.pl --strict --no-signoff` reported 0 errors and 0 warnings. The 28-patch ordered series applied to the disposable full Linux 6.18.67 source. Source-manifest verification, the production-source work-guard and failed-resume regressions, the complete fail-fast applicable shell suite (including ACPI inspection using the isolated pinned iASL, promotion validation and synthetic recovery-package coexistence), `bash -n`, and `makepkg --printsrcinfo` passed. The synthetic pacman fixture retained the revision-2 recovery files while replacing the primary package with pkgrel 17; it is not the real recovery artifact.

A focused `amdgpu_dm_crtc.o` compile passed using the retained pkgrel-6 prepared configuration. Kbuild was invoked through `drivers/gpu/drm/amd/amdgpu/../display/...` so the actual AMD display include flags were present. The pkgrel-6 source, object, command file, and configuration were backed up and restored byte-for-byte. Peak sampled package temperature during the focused compile was 59°C. Free disk space remained approximately 76 GiB.

No full pkgrel-17 kernel/modules build or package generation was performed. Do not reuse pkgrel-6 package hashes for this source. The previous complete package candidate remains pkgrel 6; pkgrel 17 is source-applied and one changed production object is focused-compiled only. The helper KUnit suite has a previously recorded 14/14 QEMU TCG result; it was not rerun because patch 0028 does not alter its tested helpers. Static checks do not execute DC workers, removal callbacks, races, fence handling, actual GMUX transitions, or hardware. Runtime PM remains default-disabled and physically unqualified.

# Pkgrel 18 — asynchronous Display Core worker guards

Patch 0029 (`sha256 ad881d6c37d26a3b0045e594f658dbea09d962ae6d0d00c53b6212e61c12e838`) checks the GMUX access-quarantine predicate in four asynchronous paths in `amdgpu_dm.c`: VRR timing adjustment, DMUB notification dispatch, HPD RX offload, and HDMI HPD debounce. Existing retained-stream/sink/work cleanup remains in place. The checks gate callbacks when they observe inaccessible hardware; they do not cancel or serialize a callback that already passed its check.

Strict checkpatch: 0 errors, 0 warnings. The ordered 29-patch series applies against the pinned full Linux source. The complete fail-fast applicable shell regression suite passed, including new work-path source assertions, existing failed-resume/IRQ/idle-worker checks, ACPI/iASL, patch drift, refresh manifest, promotion metadata and synthetic recovery package coexistence. The source manifest and shell syntax passed. `makepkg --printsrcinfo` reports `6.18.67-18`.

Focused `amdgpu_dm.o` compilation passed through Kbuild's AMDGPU display object path. The retained pkgrel-6 source, object, command file, and prepared configuration were restored and byte-compared. Peak sampled CPU package temperature was 64°C; available disk remained 76 GiB. This was a one-object focused compile, not a full kernel/modules build or package.

No pkgrel-18 package hashes exist because no packages were generated. The latest full kernel/packages remain pkgrel 6. Static source tests do not exercise callback execution or concurrent removal. Experimental PM is still default-disabled, source integration is incomplete, and hardware power transitions remain unqualified and unauthorized.

# Pkgrel 19 — drain pending idle worker before freeing

Patch 0030 (`sha256 a870523a2bc5db1ac6f830e0b74f1dce086f863481c9b5c134b0fd64581282f7`) fixes a work-state lifetime gap in `amdgpu_dm_fini()`. Its prior `running`-flag conditional could miss a queued item whose callback had not started and set `running=true`; teardown now destroys the vblank workqueue (the idle-work producer), clears `enable`, and unconditionally flushes the idle work before freeing its container. Worker state is read/written with READ_ONCE/WRITE_ONCE. The source regression checks the producer/disable/flush/free ordering.

The ordered 30-patch cumulative source application, strict checkpatch (0 warnings), source manifest, shell syntax, complete applicable fail-fast shell regression suite, all three Display Core work/teardown regressions, ACPI/iASL inspection, and synthetic recovery package coexistence pass. `makepkg --printsrcinfo` reports `6.18.67-19`.

Focused Kbuild compiled `amdgpu_dm.o` and `amdgpu_dm_crtc.o` using the retained pkgrel-6 prepared configuration and correct AMDGPU display target paths. Source files, existing objects, command files and configuration were restored and byte-compared. Peak sampled package temperature was 60°C; free disk remained about 76 GiB.

This is not a full kernel/modules build or package. No pkgrel-19 package hashes exist. Static work-order tests do not execute queue/teardown interleavings. The fix closes the identified pending idle-work free race but does not serialize other in-flight DC callbacks against hardware loss. Runtime PM remains default-disabled, physically unqualified and not ready for installation.
## Detached signature verifier tooling

`scripts/verify-detached-signature.sh` verifies a detached signature with real `gpgv` only after the caller supplies an independently trusted keyring SHA-256 and signer fingerprint. It copies the keyring, payload, and signature into a private temporary directory, checks the keyring digest, and requires exactly one `VALIDSIG` whose signing or primary fingerprint matches the pin. `tests/test-detached-signature.sh` exercises fail-closed status parsing and mutation cases with a mocked `gpgv` protocol fixture; it does not provide cryptographic qualification.

Real cryptographic smoke check: the helper successfully verified the locally cached signed `acpica-20260930-2-x86_64.pkg.tar.zst` using `/etc/pacman.d/gnupg/pubring.gpg`, keyring SHA-256 `b13f8f72036caf8d4e5a6c274990b27e717d1ac5b4b2b38d2a7cd71240a7e79d`, and primary signer fingerprint `991F6E3F0765CF6295888586139B09DA5BF0D338`. This validates the helper against real `gpgv`; it does not validate the provenance of an Arch kernel source signing key or the Arch package-signature workflow.

## VRR workqueue lifetime correction — pkgrel 20 source qualification

Patch 0031 moves dynamically allocated VMIN/VRR timing updates from global `system_wq` to a per-device queue with normal scheduling priority. The workqueue is allocated before DC callback registration; IRQ producer callbacks are unregistered on both initialization unwind and normal DM hardware teardown; queue destruction drains retained stream work before connector, DC, and `dc_lock` destruction. If queue allocation is unavailable, the enqueue path releases the stream reference and work allocations. Patch SHA-256: `b4220c1b8e1c98cd99fdf8df7698222062846bc54eac3f8825b75f0e7cbd4503`.

`tests/test-gmux-vrr-work-drain.sh` passed against the cumulative production-source tree. The complete 31-patch series applied to the pinned Linux 6.18.67 source. Focused `amdgpu_dm.o` compilation passed using the retained pkgrel-6 configured source/output tree and isolated Rust toolchain; prior source, header, object, Kbuild command file, and configuration hashes were restored and verified. An earlier invocation with the wrong target path failed to find `dm_services_types.h`; the corrected AMDGPU object alias compiled successfully. No full kernel build or packages were generated at pkgrel 20.

This closes the identified asynchronous work use-after-free window at final teardown. It does not serialize a callback already executing in DC against an independent runtime power transition or surprise hardware loss. No runtime PM was enabled and no hardware transition occurred.


## VMIN/VRR suspend-time queue drain — pkgrel 21 source qualification

Patch 0032 (`57454088f2cb7cfcda1b38ef2c78dd8681901fb98408727343f587c67f288999`) drains the per-device VMIN/VRR queue after DM cached display state, IRQ suspend and HPD RX work flush, before `dc_set_power_state(...D3)`. The production-source regression checks this call ordering. Strict checkpatch reported 0 errors/warnings/checks; all 32 patches applied cumulatively to pinned Linux 6.18.67; source-manifest, shell syntax, package metadata, `scripts/check-static.sh`, and applicable tool regressions passed. Focused Kbuild compiled `amdgpu_dm.o` using the retained pkgrel-6 configured tree with cumulative patched source overlaid. The original source, header, object, and command file were restored and SHA-256 verified. An observed CPU package sample during the focused build was 55°C; available storage was 76 GiB. No full pkgrel-21 build or packages were generated. This does not prove concurrent producer exclusion or cover all DC callbacks; no runtime PM or physical hardware qualification is claimed.

## AMDGPU DM IRQ handler lifetime backport — pkgrel 22 source checkpoint

Patch 0033 backports upstream commit `0d6453fd6e17aa091da6ca24ce8b1a6dbc94b7ad` (Geoffrey McRae, Reviewed-by Leo Li, committed by Alex Deucher). It serializes low-context work scheduling with IRQ-table removal, cancels work before freeing handler state, detaches tables under the lock during finalization, and disables HPD/HPDRX sources before flushing suspend work. Existing patch 0031 already calls IRQ finalization on init unwind and normal hardware teardown, so the upstream call-site move was not duplicated. Patch SHA-256: `60b945ad78401768a6ed96c57a046a18c5712978042a28e4d907a6ffdabfa76f`.

The ordered 33-patch series applies to the pinned source. The production-source ordering regression passes. Strict checkpatch reports zero errors, warnings, or checks. The changed `amdgpu_dm_irq.o` compiled with the pkgrel-6 configured tree after enabling the isolated pinned bindgen and rust-src tools; the original source, object, command file and configuration artifacts were restored and their hashes verified. Two initial compile attempts failed before C compilation due to missing bindgen/Rust source environment; one direct target invocation lacked AMD display include context. The corrected composite-path invocation succeeded. Peak sampled CPU package temperature was 59°C; available disk remained 76 GiB. This is source/application/focused-object qualification only: no full pkgrel-22 build or package exists, no callbacks/races were executed, and no physical GPU transition was performed.

## Legacy DCE HPD work guard — pkgrel 23 source checkpoint

Patch 0034 (`59d6cdea5e5e3340f6ba4e4b19aa1ab342dc2a944821d22049453697ce5f146e`) protects the target Verde/DCE6 delayed HPD worker in GMUX mode. It holds DRM's unplug guard and an active-only PM usage reference across connector probing/event delivery, skips probing if Radeon is suspended or access is unavailable, and does not wake Radeon for external hotplug. The other AMDGPU modes retain prior behavior.

The ordered 34-patch series applies. Both IRQ and HPD production-source ordering regressions pass; strict checkpatch for patches 0033 and 0034 has zero errors, warnings, or checks; source manifest, shell syntax, package metadata, and full static suite pass. The changed `amdgpu_display.o` compiles using the retained pkgrel-6 configured tree; original source/object/command/config artifacts were restored and checksummed. Peak sampled CPU package temperature was 60°C and available disk remained 76 GiB. This does not execute runtime-PM/removal races or qualify physical hotplug. No full pkgrel-23 kernel or package build was performed.

## pkgrel 24 PCI resume failure cleanup — source checkpoint (2026-12-13)

Patch 0035 addresses a specific PCI failure path found by reading pinned Linux 6.18.67 `drivers/pci/pci.c`: after `pci_restore_state()` restores Command.MASTER, a failing `pci_enable_device()` rolls back `enable_cnt` but its failure branch does not clear bus mastering. The GMUX resume helper now calls AMDGPU's fail-path quiesce callback after config-restore or enable failure, only after the D0 request and exact PCI identity check. It clears PCI Command.MASTER and reads it back. A readback failure is reported as a resume error; the driver leaves `no_hw_access` asserted. Normal resume and non-GMUX PM are unchanged.

Qualification completed:

- The ordered 35-patch series applied cumulatively to the pinned Linux 6.18.67 source; `scripts/validate-source.sh build/runtimepm-pristine` passed.
- `tests/test-gmux-pci-resume-quiesce.sh build/patch-validation` passed, checking production callback ordering, BME cleanup/readback, and that AMDGPU access stays gated until helper success.
- The helper KUnit suite ran under QEMU TCG with eight build jobs: 14/14 passed. The first run passed 13/14 and exposed that the helper hid the quiesce callback's error; the helper now propagates that cleanup error, and the rerun passed.
- Focused `amdgpu_drv.o` compilation passed against the retained pkgrel-6 configuration with current cumulative AMDGPU sources overlaid. Source, object, and Kbuild command files were restored and their hashes matched their pre-compile backups. The isolated Rust toolchain and `RUST_LIB_SRC` were supplied from the repository's existing extraction; no host package was installed.
- Static regressions, shell syntax, package metadata generation, and all source-manifest hashes passed. The PKGBUILD patch checksum list was also corrected to include the already-present patch 0033 source checksum before patch 0034.

Observed temperature samples during the KUnit build and focused compile were 55–56°C; these were spot samples, not a continuous peak measurement. Available disk was 76 GiB. No full pkgrel-24 kernel build or package was produced. These tests do not execute real PCI configuration failures, AMDGPU PM callbacks, GPU power transitions, or physical hardware. Runtime PM remains disabled by default and unqualified. The independent AMDGPU forced-removal, teardown-callback, and Display Core transition barriers remain open.

## pkgrel 25 Display Core diagnostic instrumentation — source and focused-object qualification (2026-12-13)

Patch 0036 adds diagnostic context in `dc_state_add_stream()`, AMDGPU DM stream validation, and `amdgpu_dm_connector_mode_valid()`. It records signal, link index, candidate mode, connector, and whether a failed candidate was rejected by the `mode_valid` caller. It performs no additional AUX, MMIO, or power operation. PKGBUILD now reports pkgrel 25; no pkgrel-25 package or full build has been produced.

The ordered 36-patch series applied to pinned Linux 6.18.67. The extended `tests/test-amd-dc-status-mapping.sh` passed and continues to distinguish `DC_FAIL_DP_LINK_BANDWIDTH` from errno 28. `scripts/check-static.sh`, source-manifest verification, shell syntax, and `makepkg --printsrcinfo` passed. Focused Kbuild compiled `dc_state.o` and `amdgpu_dm.o` with four jobs and the retained isolated Rust/bindgen environment. The full cumulative overlay was used because the old pkgrel-6 build tree lacked later AMDGPU DM header changes. All 47 backed-up source/config/object paths were byte-verified after restoration. Peak sampled temperature was 75°C, below the 90°C limit. No package was generated or installed and no physical display wake was attempted. This instrumentation does not identify or fix the wake-freeze cause. Runtime PM remains default-disabled, blocked on source-level lifecycle issues, and not physically qualified.

## Persistent DRM-client runtime-PM veto — source regression

Exact Linux 6.18.67 call-path review established that `drm_client_init()` opens the kernel fbdev client through `drm_client_open()` and `drm_file_alloc()`, which calls the AMDGPU driver `.open()` hook. In GMUX mode, patch 0018 retains that PM usage reference in `fpriv->gmux_runtime_ref` until `.postclose()`. The configured persistent fbdev client therefore prevents the runtime-suspend callback from being reached for its lifetime; patch 0019's `filelist_internal` test is an additional veto. `tests/test-gmux-suspend-static-blockers.sh` now asserts this production source chain and passes under `scripts/check-static.sh`. It does not execute the callback or qualify an alternative idle-client model. No guard was weakened. Runtime PM remains opt-in, source-limited, and physically unqualified.

The independently reviewed AMDGPU DM CRTC reference-count fix (`b456f591f925fbd6b33770d0eec1b51c2f9d41c1`, stable backport `ec01397e6c4082f78e1a40e0baff7c8979653dda`) is already present in the pinned Linux 6.18.67 source. `tests/test-amdgpu-display-runpm-ref-count.sh` and the complete static suite pass, confirming refs are paired to CRTC on/off transitions and not acquired again for an active modeset. This source regression does not execute atomic callbacks or alter the persistent DRM-client veto.

The AMDGPU idle-open v5 series was rechecked against `build/runtimepm-pristine` and its complete mailing-list thread on 2026-12-13. The author withdrew its VM-clear patch 3/4 on December 10 and no corrected revision/review appears in that thread. The pinned 6.18.67 baseline lacks the selective ioctl-resume infrastructure named as a v5 prerequisite, lacks the newer trap-handler source used by another v5 patch, still holds runtime PM around every AMDGPU DRM ioctl, and clears VM roots during open. Do not remove CrackBook's conservative per-file PM references from this incomplete proposal. No code was imported and no kernel source/build/package changed in this research update.

## Failed-resume close/remove source-audit correction (2026-12-13)

The current cumulative patch 0024 keeps GMUX `drm_release()` inside DRM unplug SRCU, and a release that cannot enter waits until `gmux_remove_done`. The former audit incorrectly said SRCU was exited before `drm_release()`; that described an earlier intermediate implementation. `tests/test-gmux-remove-device-loss.sh` now checks the current production ordering and completion placement. It passes against the cumulative `build/kunit-source` tree.

The protocol still has an unresolved pre-unplug hazard. On failed resume, AMDGPU sets `no_hw_access` before `drm_dev_unplug()` publishes `unplugged`. A release can enter the SRCU section in between; `amdgpu_vm_fini()` may then wait for VM fences, while remove cannot reach the fence force-completion phase until the SRCU reader exits. Last-close internal DRM client restoration may also run in this interval. This is a source-derived deadlock/access-risk hypothesis, not an observed callback failure. The static regression does not execute it. Runtime PM remains default-disabled and physically unqualified; no full build or package was produced for this audit update.

The follow-up exact-source trace confirmed the last-close path: DRM restore dispatch reaches `drm_fbdev_client_restore()`, atomic client modeset, and `amdgpu_dm_atomic_commit_tail()`. The cumulative AMDGPU DM commit tail contains no GMUX `no_hw_access` guard. Because removal sets `no_hw_access` before publishing `unplugged`, a concurrent lastclose can attempt an atomic restore during this interval. `tests/test-gmux-remove-device-loss.sh` now checks and reports this source path and the missing guard. This remains static call-path evidence, not executed callback or hardware evidence, and is an additional implementation blocker. No kernel source patch or compilation was made.

## pkgrel 26 source correction — framebuffer handoff failure path (2026-12-13)

Patch 0021 now checks the return from `set_con2fb_map()` during framebuffer removal. If mapping a registered replacement fails, fbcon logs the failed handoff, switches to the existing cleanup/unbind path, clears remaining mappings to the departing framebuffer, and does not leave those consoles referencing an `fb_info` being unregistered. The source regression verifies the production function's failure-to-cleanup ordering and the framebuffer core's unbind, registry removal, and notification ordering.

The patch applies to the pinned Linux 6.18.67 source; cumulative ordered validation of all 36 patches passed. `tests/test-fbcon-registered-handoff.sh`, `scripts/check-static.sh`, shell syntax, source-manifest verification and `makepkg --printsrcinfo` passed. Strict checkpatch reports zero errors, warnings, or checks. A focused `fbcon.o` compile passed using four jobs and the isolated repository Rust/bindgen toolchain. Its initial attempt stopped before compilation because the isolated `bindgen` directory was missing from `PATH`; the corrected invocation succeeded. The retained pkgrel-6 source, object, command file and configuration inputs were restored and byte-checked after compilation. A spot CPU package temperature was 63°C during the attempt and 58°C afterward; samples were not continuous. Available disk was 76 GiB.

This is source-application, static-regression, and focused-object qualification. No full pkgrel-26 kernel build or package was made. The generic fbcon patch has not been upstream-reviewed or physically qualified; keep the known-good `initcall_blacklist=sysfb_init` boot workaround. The runtime-PM removal/postclose and DC callback lifetime blockers remain open; no runtime-PM physical transition is permitted.

## GMUX failed-resume fence backing audit (2026-12-13)

The expanded `tests/test-gmux-remove-device-loss.sh` now follows the exact pinned call path from GMUX access loss through `amdgpu_device_fini_hw()`, `amdgpu_fence_driver_hw_fini()`, force completion, the Verde UVD firmware BO, `amdgpu_bo_kmap()`, and TTM's I/O-memory mapping branch. It confirms that existing force completion writes and reads `fence_drv.cpu_addr` before deleting the fence fallback timer. On the pre-UVD-5 path, the UVD BO is allocated in VRAM, so the kernel mapping may access GPU BAR-backed memory after GMUX power is uncertain. This is a source-derived unsafe possibility, not measured physical behavior.

The static suite passes and explicitly reports this as a partial safety blocker. No kernel patch or build was produced. A software-only fence teardown must first account for scheduler callbacks, pending BO/VM references, timer cancellation, and removal ordering; moving the existing helper earlier could race new submissions or signal callbacks without preserving cleanup ownership. Runtime PM remains default-disabled and not physically qualified.

## Delayed initialization IB-test transition audit (2026-12-13)

`tests/test-amdgpu-delayed-init-pm-order.sh` traces the pinned production worker through `amdgpu_ib_ring_tests()` and verifies that AMDGPU suspend synchronously cancels the delayed work before IP/fence suspend, while successful resume queues it after IP late init and flushes it before returning. The GMUX runtime-suspend callback calls the checked suspend path before marking the hardware unavailable. The regression is part of `scripts/check-static.sh` and both completed-build and resumable-build fingerprints.

The regression passed, as did the complete applicable static suite, shell syntax checks, `makepkg --printsrcinfo` (pkgrel 26), source-manifest verification, and ordered application of all 36 patches to the disposable tree from the pinned pristine source. It reports a partial limitation: `amdgpu_device_fini_hw()` flushes rather than cancels this work before setting shutdown, so unexpected access loss while a delayed IB test is already executing still lacks an execution-level transition/removal proof. No kernel patch, full build/package, install, or physical power transition was performed.

The build wrapper historically enforced a temporary four-job THICCpad limit. On 2026-12-14, the owner raised the temporary limit to eight jobs. The wrapper now defaults to eight and rejects values outside 1–8 before creating build directories or invoking makepkg. `scripts/build-packages.sh --print-jobs` reports the validated setting without starting a build. The regression covers default eight, explicit four/eight, malformed values, zero, and over-cap nine. The 90°C sustained reduction threshold and 20 GiB minimum free-space requirement remain in force. No compilation was started for this limit change.

## DRM scheduler failed-resume cancellation audit (2026-12-13)

The removal regression now checks pinned Linux 6.18.67 `drm_sched_stop()`, `drm_sched_fini()`, and the AMDGPU backend operations. AMDGPU does not implement `cancel_job`; scheduler finalization only cancels pending jobs when that hook exists, while the reset-only stop helper may wait without timeout for a hardware-dependent finished fence. AMDGPU's emergency `amdgpu_job_stop_all_jobs_on_sched()` only signals fences and lacks scheduler/workqueue/DMA quiescence, so it is not a safe remove or lost-power cancel primitive.

The focused production-source regression passed and the full `scripts/check-static.sh` suite passed. These checks are static call/operation assertions: they do not execute scheduler callbacks, establish that a possibly powered GPU has stopped DMA, or qualify concurrent postclose/removal. No kernel patch, focused/full compile, package, installation, or hardware transition was performed. Failed-resume teardown and physical runtime PM remain blocked. See `docs/runtime-pm-failed-resume-audit.md` for the lifetime reasoning and next safety requirements.

The existing generic DRM scheduler KUnit suite was also examined as an execution option. Its `.kunitconfig` includes `drm_sched_basic_cancel_tests`, which tests the generic optional `cancel_job` backend behavior; it does not exercise AMDGPU's missing hook or lost-GPU safety. An isolated x86_64 test kernel was built from the pinned cumulative source in `build/drm-scheduler-kunit` and booted with QEMU TCG. The focused `drm_sched_basic_cancel_tests` run passed 1/1, followed by the complete matching `drm_sched_*` suite passing **13/13** across basic submission, entity queueing, timeout, reset skip, cancellation, priority, scheduler modification, and credits cases. This validates generic DRM scheduler behavior and its mock-backend cancellation path only; it does not execute AMDGPU's production backend or lost-device cleanup. Earlier attempts at four jobs reached two consecutive 90°C CPU-package samples and were stopped; resumed runs at three and two jobs were interrupted without a test result. The successful build and full scheduler suite used one job. The peak observed sample during the attempts was 90°C; temperature fell to 57°C after testing. Filesystem availability remained 76 GiB.

## Patch inventory/fingerprint correction (2026-12-13)

Before any pkgrel-26 full build, review found `scripts/build-fingerprint.sh` and `scripts/compare-compiled-source.sh` listed only through patch 0034, while `PKGBUILD`, source validation, and the manifest contained patches 0035 and 0036. Those two patches would therefore have been applied by makepkg but omitted from completed-build reuse fingerprints and patched-file/source comparisons. Both inventories now include 0035 and 0036. `tests/test-patch-inventory-consistency.sh` compares the full ordered 39-patch PKGBUILD list against validation, compiled-source comparison, build fingerprints, and the cryptographic source manifest; it is part of the static suite and both completed/resumable fingerprint inputs. This was caught before a pkgrel-26 build, so no claimed candidate artifact was produced under the incomplete helper inventories. Full runtime-PM teardown and Display Core callback blockers remain; the 4-job limit applies to any future compile.

The compiled-source comparator was then exercised with a disposable cumulative-source fixture: a deliberate edit to `dc_state.c` (touched by patch 0036) was rejected, and an unmodified copy passed with all 36 patched source files matching. This checks comparator coverage using a synthetic fixture only; it does not compare against an actual pkgrel-26 compiled tree, which does not exist.

## System-sleep PM-core unwind source check (2026-12-13)

`tests/test-gmux-system-sleep-pm-unwind.sh` checks the exact pinned 6.18.67 PM core and cumulative AMDGPU driver source. It verifies that devices are put on the suspended list before suspend callbacks, that system-suspend callback failures go through platform recovery and `dpm_resume_end(PMSG_RESUME)`, and that hibernation freeze failures use `dpm_resume(PMSG_RECOVER)`. It also checks that AMDGPU's GMUX client veto precedes the system suspend/freeze/poweroff call and that errors are returned.

The original focused regression established PM-core resume dispatch and identified that generic PM clears its suspended marker before the callback, while AMDGPU cleared S0ix/S3 state even when device resume failed. Patch 0038 below resolves the AMDGPU-local mismatch in the opt-in GMUX mode; the generic PM-core behavior remains. These are source checks, not executed callback failures. The test does not execute PM callbacks or prove safe rollback of every partial IP suspend.

## pkgrel 27 suspend-stage rollback source qualification (2026-12-13)

Patch 0037 (`c435e68c01634bf91230cd149bfb651f4c8c8c4045afb31d4db2047abdea7a8a`) scopes phase-1/phase-2 IP suspend error propagation, partial phase-1 block recovery state, fence IRQ stage tracking, and manual switcheroo-OFF refusal to the opt-in GMUX mode. The 40-patch series applies cumulatively to pinned Linux 6.18.67; `test-patch-inventory-consistency.sh`, source manifest SHA-256 verification, `makepkg --printsrcinfo` (`6.18.67-27`), focused source regression, and strict checkpatch (0 warnings/errors) pass.

Focused Kbuild compiled `drivers/gpu/drm/amd/amdgpu/amdgpu_device.o` with `-j4` using the retained pkgrel-6 configuration and the complete cumulative patch-source overlay. The compilation succeeded. The target source files, object, and command record were restored byte-for-byte (38 saved source/output files). Kbuild synchronized generated configuration files during the focused build; these were restored from the preserved pkgrel-6 headers package staging tree and `.config` again matches `config.x86_64`. Peak sampled CPU package temperature during this focused compile was 73°C; a post-build sample was 63°C. Available disk was 76 GiB.

The full applicable `scripts/check-static.sh` suite passed, including the new GMUX suspend-stage static regression. The test does not execute the callbacks, inject phase failures, prove fence IRQ reference accounting or callback concurrency, or establish physical rail state. This is not a full pkgrel-27 build/package. No package was installed, and no physical GPU power transition was attempted. Runtime PM remains default-disabled and blocked on failed-resume teardown, PM-core bookkeeping, active Display Core transition exclusion, practical idle eligibility, and hardware qualification.

## pkgrel 28 failed-resume state consistency (2026-12-13)

Patch 0038 (`a2993dac093613f792e1f173459e6e473f13b7681a80e9c5890fffa07c03662b`) preserves AMDGPU S3/S0ix state after a failed resume in GMUX mode. Successful and non-GMUX behavior remains unchanged. The source regression passes and confirms the separate generic PM-core `is_suspended` behavior remains an open partial finding. The 41-patch cumulative source validation, package inventory/hash checks, package metadata (`6.18.67-28`), full applicable static suite, and strict checkpatch (0 warnings/errors) pass.

Focused Kbuild compiled `drivers/gpu/drm/amd/amdgpu/amdgpu_drv.o` with four-job maximum using the retained pkgrel-6 configuration and cumulative source overlay. The compile succeeded; source and object files were restored byte-for-byte, and generated configuration was restored from the preserved pkgrel-6 headers staging tree. A post-compile CPU package sample was 67°C; 76 GiB remained free. This is not a full pkgrel-28 kernel build or package. No package installation or physical transition occurred.

## Regression revalidation and runner (2026-12-13)

Added `scripts/run-tests.sh` so the shell suite can be run reproducibly with the intended pristine, cumulative-patch, and KUnit fixtures. It uses system `iasl` when available or the pinned isolated ACPICA executable under `build/acpica-review`; it does not install host packages. Several individual tests had mismatched or mandatory source-fixture arguments, so their defaults now select the maintained `build/patch-validation` tree. Two trial suite runs with the wrong fixture produced parser failures; the corrected runner maps tests to their intended fixture and exits on the first actual failure.

Results: `scripts/run-tests.sh` passed **37/37** shell tests; `scripts/check-static.sh` passed; `scripts/validate-source.sh build/runtimepm-pristine` applied all **41** patches cumulatively to pinned Linux 6.18.67; and the QEMU TCG `apple-gmux-power-transition` KUnit suite passed **14/14**. QEMU used the existing `build/kunit-qemu-r7` output with four build jobs; its 26-second invocation completed successfully. These tests exercise helper logic, source guards, scripts, and synthetic fixtures. They do not exercise AMDGPU PM callbacks, close/remove concurrency, physical rail sequencing, or CrackBook hardware. The run reported no temperature sample; filesystem free space remained **76 GiB**. No kernel/package build or physical transition was performed.

Follow-up source comparison found the retained KUnit fixture initially differed from the current cumulative source in eight of 36 patch-touched files. Those eight source files were backed up under ignored `build/kunit-source-before-pkgrel28-sync/` and synchronized from the freshly validated patch tree. `scripts/compare-compiled-source.sh build/runtimepm-pristine build/kunit-source` then confirmed byte equality for all 36 patch-touched paths. The QEMU KUnit suite was rebuilt incrementally and rerun against that synchronized source: **14/14 passed** in 6.7 seconds with four jobs. Its config enables `APPLE_GMUX_KUNIT_TEST` but not the apple-gmux or AMDGPU production drivers; it executes the shared policy helpers only. This closes source-fixture identity for the helper tests, not production callback or hardware coverage.

## Indexed GMUX locking source regression

Added `tests/test-gmux-indexed-locking.sh` to protect the reviewed source structure: the full indexed transition/recovery runs under `power_lock`; status reset and both power command writes are contiguous under `index_lock`; the indexed notify handler consumes and clears status before completing waiters under that same lock; and route transactions hold `index_lock` separately from the power mutex. The test reports its limit explicitly: it does not execute lock contention, ACPI interrupt timing, callbacks, indexed GMUX I/O, or rail sequencing. It also cannot associate a late POWER completion with a specific request; AMDGPU's PCI readiness check remains mandatory. `scripts/check-static.sh` passed, and `scripts/run-tests.sh` passed **38/38**. `bash -n PKGBUILD scripts/*.sh tests/*.sh`, `makepkg --printsrcinfo`, source-manifest SHA-256 validation, and whitespace validation passed. This is a test/documentation-only change; no kernel build or package was run.

Follow-up fingerprint review found `scripts/check-static.sh` was in the completed-build fingerprint but missing from the resumable-build fingerprint. Added it to the resumable input list and extended `tests/test-patch-inventory-consistency.sh` to require both the static-suite driver and GMUX locking regression in resumable inputs. The focused inventory regression passed; the full static and shell suites subsequently passed, with **38/38** shell tests. This changes qualification/build-reuse metadata only and does not require kernel recompilation; any resume now rejects the prior input fingerprint.

## Switcheroo PM error-path source review

Corrected the earlier description that still said switcheroo ignored route/power failures. The pinned cumulative source now checks the IGD route before GMUX OFF, propagates the original OFF error after successful ON/driver recovery, and leaves the driver suspended and access quarantined with a diagnostic if recovery fails. On resume, failed GMUX ON or PCI readiness prevents `pci_resume_bus()` and AMDGPU resume. Expanded `tests/test-switcheroo-gmux-domain.sh` to assert these production-source control-flow relationships, and wired it into the static suite, resumable fingerprint, and fingerprint inventory regression. The test passed against `build/kunit-source`; full static/shell rerun passed with **38/38**. It does not execute callbacks, inject PM/PCI errors, validate PM-core status under these failures, or establish physical rail state.


## Cumulative helper KUnit rerun (2026-12-14)

Revalidated all 41 ordered patches against the pinned Linux 6.18.67 source. `scripts/compare-compiled-source.sh build/runtimepm-pristine build/kunit-source` then verified byte equality for all 36 patch-touched paths in the KUnit fixture. Rebuilt and ran the helper suite with:

```sh
python3 tools/testing/kunit/kunit.py run --arch x86_64 \
  --build_dir /home/aaron/projects/linux-crackbook/build/kunit-qemu-r7 \
  --kunitconfig /home/aaron/projects/linux-crackbook/tests/kunitconfig \
  --jobs 4 --timeout 180 --summary 'apple-gmux-power-transition.*'
```

The first invocation used the pristine Linux source tree by mistake; it failed closed because that tree does not define `CONFIG_APPLE_GMUX_KUNIT_TEST`. The corrected invocation used `build/kunit-source`, rebuilt the isolated x86_64 KUnit kernel at four jobs, and passed **14/14** tests under QEMU TCG. Build time was 258.9 seconds, test execution 2.4 seconds. The highest sampled CPU package temperature during the run was 84°C; sampling was periodic, not continuous. Filesystem availability remained 75 GiB. This is helper-level qualification only: the KUnit configuration does not include the production apple-gmux or AMDGPU runtime callbacks, and it does not exercise real GMUX I/O, rail sequencing, DRM close/remove races, or CrackBook hardware. No production kernel/package build, installation, or physical GPU transition occurred.


## pkgrel 29 patch 0039 source and focused-build qualification (2026-12-14)

Patch 0039 backports upstream-accepted fbmem registration behavior: after the framebuffer is registered, an auxiliary `fbcon_fb_registered()` takeover error does not turn registration into failure. SHA-256: `a58a731c29783b9b8146fa95f75a0146205ad4f0ca78514c061bff3a245bb39c`. It applies cumulatively to pinned Linux 6.18.67. The regression checks the post-registration case and continued propagation of earlier registration failures. All 42 ordered patches applied; `scripts/check-static.sh` passed; `scripts/run-tests.sh` passed **39/39**; source-manifest hashes, shell syntax and `makepkg --printsrcinfo` passed.

Focused Kbuild compiled `drivers/video/fbdev/core/fbmem.o` into isolated `build/fbmem-focused-pkgrel29` using four jobs. CPU package sample after completion: 68°C; free space: 75 GiB. No full kernel/module build or package was performed. This backport does not replace the physical `initcall_blacklist=sysfb_init` workaround and is not hardware-qualified. Runtime-PM teardown and Display Core serialization blockers still preclude a new candidate.


Checkpatch was run in patch mode (`checkpatch.pl --strict PATCH`): zero errors and one warning that the `Fixes:` commit ID is unknown. The pinned kernel source is a source archive without Git metadata, so checkpatch could not resolve that historical commit locally. A separate `-f` invocation was discarded because it treats patch text as a source file and misreports context blank lines.
