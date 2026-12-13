# Roadmap and Phase 1 task tracker

## Phase 1: experimental kernel development — complete

- [x] Pin Arch `linux-lts 6.18.67-1` packaging commit and verify source/config hashes.
- [x] Verify Linux 6.18.67 source archive SHA-256.
- [x] Confirm MacBookPro11,5 four-lane quirk absent in baseline; add narrow DMI quirk.
- [x] Review T2 early GMUX patch at immutable commit; adapt for indexed pre-T2 access and exact DMI/PCI guards.
- [x] Add disabled-by-default `apple_gmux.force_igd=1` module parameter.
- [x] Preserve all three Arch downstream patches and pin all source/patch checksums.
- [x] Create separate kernel and headers package names with isolated `6.18.67-1-crackbook` module release.
- [x] Build ordered patch applicability validation against the complete pinned source using the same patch tool as PKGBUILD, then compare all changed files to the compiled tree.
- [x] Restore complete supplied hardware evidence and document AUX/panel-sequencing uncertainty.
- [x] Compile the full configured kernel and modules on THICCpad. The build produced `vmlinux`, `bzImage`, `apple-gmux.ko`, `i915.ko`, and `amdgpu.ko`; compilation is not hardware qualification.
- [x] Generate independent `linux-crackbook` and `linux-crackbook-headers` packages without installing them.
- [x] Verify source checksums, ordered cumulative patch application, static implementation guards, package release isolation, `force_igd` module parameter, and package file ownership against stock `linux-lts`.
- [x] Bind incremental build reuse and `NO_BUILD` packaging to verified inputs and completed source/config/module output fingerprints; fail closed on mismatch.
- [x] Inspect packages from fresh extraction directories, compare payloads with package staging, verify kernel/module/header tooling and nonempty stock ownership lists.
- [x] Record final package hashes and publish final qualification checkpoint.
- [x] Phase 1 software candidate is ready for independent physical hardware qualification.

Physical hardware qualification is not part of this completed software phase and has not been performed. Do not install or activate these packages as part of Phase 1.

## Phase 2 corrective candidate — complete, physical graphics qualified

- [x] Record the revision-1 Radeon-control boot and revision-2 Intel/hybrid boot separately, including verified DMI/PCI/subsystem identities.
- [x] Confirm pinned Linux values: `PCI_VENDOR_ID_ATI=0x1002`, `PCI_VENDOR_ID_AMD=0x1022`.
- [x] Correct the Radeon vendor guard, add individual identity diagnostics, and verify route/rollback register readback.
- [x] Add a compile-and-run PCI vendor regression test using the pinned `pci_ids.h` numeric values.
- [x] Increment kernel package release to `6.18.67-2-crackbook`; update release-aware inspection and recovery paths.
- [x] Reconcile the prepared build tree; verify the prior fingerprint before updating the release, rebuild the full kernel/modules, then compare all nine patched source files and record the final source/config/output fingerprint.
- [x] Generate pkgrel 2 kernel and headers packages without installing them.
- [x] Inspect the generated packages, module parameter/readback strings, release vermagic, kernel image, headers tooling, staging equivalence, and stock-package path ownership.
- [x] Publish updated evidence, hashes, and final Phase 2 corrective candidate.

Phase 2 physical result: the owner qualified the corrected Intel route, native Retina panel, Intel desktop, AMDGPU acceleration, and Radeon PRIME offload on CrackBook. The separate Radeon-default control boot is revision 1; no revision-2 Radeon-default boot is claimed. Detailed evidence and the framebuffer-console workaround are in `docs/hardware-evidence.md`. This qualification applies to pkgrel 2 hybrid graphics/PRIME behavior only; it does not qualify runtime PM.

## Phase 3 runtime PM implementation — in progress

- [ ] Independent Radeon display sleep/wake investigation: owner confirms revision-2 Intel Retina + Radeon HDMI Reverse PRIME works at steady state, but the X desktop freezes after display wake while VT switching and Xorg restart recover. Exact pinned 6.18.67 source maps status 28 to `DC_FAIL_DP_LINK_BANDWIDTH`, not `ENOSPC`; the HDMI/TMDS stream itself bypasses the DP link-settings branch. The warning can arise in either atomic-state construction or temporary connector `mode_valid` probing, so connected, unassigned Radeon eDP-2 remains plausible but unconfirmed. The recovered DRM state postdates Xorg restart and cannot identify the failing candidate. The owner also observed intermittent red pixels that disappeared after moving the HDMI cable; a cable/connector issue is plausible but unconfirmed and is not established as the wake/status-28 cause. DPMS/Xorg blanking remain disabled, and no further wake reproduction should be requested until cable replacement and owner authorization. Capture pre-restart connector/mode-validation and Xorg logs before proposing a fix; keep eDP available for Radeon-routed recovery. No fix or physical requalification yet; see `docs/display-wake-failure.md`.

- [ ] Complete external display wake policy: pinned Linux source identifies the Thunderbolt external main link as fixed Radeon, and the indexed GMUX GPE handler does not wake AMDGPU. Keep unplugged-only policy/always-powered fallback until a deferred, lifecycle-safe wake path and per-connector routing are reviewed and physically qualified. HDMI board routing and all hotplug/audio behavior remain unmeasured. A read-only revision-2 connector collection procedure is in `docs/runtime-pm-analysis.md`.
- [x] Close the ordinary runtime-PM versus DRM-file cleanup race with patch 0018. The focused source test and AMDGPU object compile pass; the helper KUnit suite passes under QEMU. See the separate remaining forced-removal/system-sleep/device-loss gate below and `docs/runtime-pm-failed-resume-audit.md`.

- [x] Preserve revision 2 (`6.18.67-2-crackbook`) as the physically qualified hybrid/PRIME baseline; do not infer runtime PM qualification from it.
- [x] Complete GRUB newline/CR, override/conflict, valid-UUID traversal, additive-argument, and ACPI script regression fixes. Add separate revision-3 entries for hybrid with runtime PM disabled, explicit opt-in, and Radeon recovery.
- [x] Review exact 6.18.67 AMDGPU auto-PM gates, GMUX register handling, switcheroo PM domain, PCI/AUDIO topology, and November 14 2026 series. Direct table evidence lacks `_PR3`; source maps 1002:6821 to Verde and BACO support is false; ATPX was not detected.
- [x] Implement checked indexed GMUX access/ready/completion handling, stale-status serialization, explicit uncertain states, checked ON recovery, and diagnostic error propagation in patch 0004.
- [x] Make indexed switcheroo route changes fail on write/readback errors, verify the three route registers, and roll back partial changes with explicit rollback diagnostics; cached state changes only on verified success.
- [x] Implement switcheroo route/power error handling and driver rollback path in patch 0005.
- [x] Implement a separate, default-disabled `amdgpu.gmux_runpm=1` mode with exact DMI/board/PCI/subsystem/GMUX/routing guards, PCI resume ordering, teardown/system-sleep guards, and preservation of the existing GPU supplier/HDA consumer link in patch 0006.
- [x] Add 12 KUnit tests across patches 0007 and 0009 for route partial-write/readback rollback, identities/topology, transaction failure/timeout/interruption/recovery, unknown state, PCI resume ordering, and shared register/AUX/AC notification gates. All 12 pass under UML. They do not qualify the full runtime integration or hardware.
- [x] Run GRUB, numeric PCI ID, ACPI namespace, shell syntax, static source, manifest, and cumulative patch checks; fix the stale `pristine-full` defaults discovered after ignored build cleanup.
- [x] Resolve observed external route semantics from pinned `apple-gmux.c`: with Thunderbolt present, external route `0x03` is intentionally fixed to Radeon; indexed notify currently clears HOTPLUG without waking Radeon. Add an explicit `amdgpu.gmux_external_unplugged=1` operator assertion, retaining refusal by default and documenting that hotplug is forbidden for the entire opted-in boot.
- [x] Fix early GMUX GPE completion race by initializing `powerchange_done` before ACPI notify installation. Remove duplicate AMDGPU runtime-PM mode detection after switcheroo setup.
- [ ] Complete callback audit and resolve partial AMDGPU suspend failure rollback; trace PM-core consistency, PCI/parent bridge restoration, asynchronous work, AUX/MMIO, audio link, PRIME wake, teardown, and system sleep. Current helper KUnit does not exercise production callbacks.
- [ ] Add production-path integration tests for powered-off access exclusion, audio references, PRIME wake, active external connectors, repeated transitions, remove/unbind, and system-sleep paths. Mark hardware-only tests separately.
- [x] Finish a full kernel/modules plus headers build at eight-thread concurrency. The first link attempt exposed a built-in-to-module reference; patch 0005 now resolves the optional GMUX resume callback with `symbol_get()`/`symbol_put()`. The normal Kbuild/PKGBUILD path then completed `vmlinux`, `bzImage`, configured modules, and both packages. An optional bpftool feature probe emitted a `-Wformat-security` warning but was non-fatal; makepkg completed successfully.
- [x] Verify compiled source equality, parameters/log strings, package payload, headers build tooling, release isolation, package ownership coexistence, completed-build fingerprints, and SHA-256 hashes for both pkgrel-3 packages.
- [x] Publish the pkgrel-3 software build and package qualification checkpoint. Keep runtime-PM callback qualification and all physical gates open; do not deploy or activate.
- [x] Qualify the recovery-package ownership design with a staged pacman fixture: revision-2 recovery files remain separately owned through a pkgrel-2 to pkgrel-5 primary upgrade and removal. Actual owner revision-2 package inputs are still required to build the real recovery package.
- [x] Build pkgrel 5 (`6.18.67-5-crackbook`) kernel and headers packages with eight jobs; compare all 24 patched files, record the completed source/config/module fingerprint, and pass fresh package inspection and stock package ownership checks.
- [x] Build pkgrel 6 (`6.18.67-6-crackbook`) kernel and headers packages with eight jobs; compare all 28 patched files, verify source/config/output fingerprints, and pass fresh package inspection and stock package ownership checks.
- [x] Run GRUB, static, PCI identity, switcheroo-domain, ACPI, cumulative-source, and synthetic recovery-package regression checks for pkgrel 6.
- [x] Fix GMUX D3hot transition rollback failure reporting: return an error instead of reporting successful runtime suspend after driver rollback fails; retain quarantine and avoid PCI access in the uncertain failure branch (patch 0017).
- [x] Implement patch 0018: hold GMUX runtime-PM from each in-progress AMDGPU open through the full DRM/AMDGPU close path; acquire it before delayed IB-test work; retain eviction-fence/userqueue release; refuse runtime suspend with DRM files and system sleep while tracked client lifetimes remain. Ordered application, production-source regression, focused compilation of AMDGPU driver/KMS/device objects, and 14 QEMU KUnit helper tests passed.
- [x] Add patch 0019 to include DRM `filelist_internal` clients in the runtime-suspend busy gate. DRM fbdev clients bypass the AMDGPU user `.open` callback, so patch 0018's per-file PM reference does not cover their lifetime. Ordered application, static source regressions, manifest checks, and focused `amdgpu_drv.o` compilation pass. A persistent fbdev client can conservatively prevent runtime suspend for the whole boot.
- [x] Recheck active GMUX client accounting in AMDGPU system `suspend`, `freeze`, and `poweroff` callbacks after the earlier `prepare` callback (patch 0020, pkgrel 9). The ordered 20-patch series, production callback source regression, and focused `amdgpu_drv.o` compile pass. Actual PM-core ordering is still unexecuted.
- [ ] Complete forced PCI removal and device-loss review, and validate system-sleep veto/PM-core bookkeeping. The guard is source-implemented but unexecuted. Full-kernel candidate build and physical PM remain gated.
- [x] Run the cumulative 14-case `apple-gmux-power-transition` KUnit suite with a QEMU x86_64 test kernel and TCG after UML execution was blocked by ptrace policy.
- [x] Bound the applesmc charge-key discovery helper's index count and data length, validate exact read lengths, and add synthetic regression fixtures. No SMC key data was written.
- [x] Recheck the applesmc helper against Linux 6.18.67 sysfs callbacks; add a best-effort post-read key-name check and a synthetic selector-change fixture. This detects common interleaving but cannot serialize the shared selector. The supplied runtime-PM evidence directory has ACPI/PCI data and no SMC key dump; owner hardware capability remains unknown.
- [x] Run ACPI inspection against the owner-supplied table directory with pinned iASL; it reports no `_PR3` nameseg in the DSDT/SSDT namespace. This agrees with prior source/evidence review and does not establish any SMC charging-key support.
- [x] Remove four stale package-inspection extraction directories after confirming no package build/transaction was active; preserve all candidate archives, the newest extraction, source archives, fingerprints, and prepared source.
- [ ] Retrieve or recover real pkgrel-2 package/image/initramfs/module inputs. No pkgrel-2 package archives were found in THICCpad's project package cache or local project search. Follow the read-only CrackBook retrieval procedure in `docs/recovery.md`; do not build a real recovery package until hashes and matching contents are verified.
- [ ] Close failed-resume/unplug teardown before any physical runtime PM qualification. Source tracing confirms unguarded postclose VM/CSA/seq64/scheduler cleanup can overlap KMS/IP finalization. A second blocker is that `amdgpu_device_fini_hw()` still runs atomic shutdown and `dm_hw_fini()` runs HPD/IRQ/DC teardown when GMUX readiness is false; the DC path is mixed hardware and software cleanup. Do not skip cleanup or infer readiness from GMUX acknowledgement. Define and test ordered hardware-safe versus software-only finalization. See `docs/runtime-pm-failed-resume-audit.md` and `tests/test-gmux-remove-device-loss.sh`.
- [ ] Keep close-time fence design consistent with upstream AMDGPU ownership: Linux 6.18.67 TTM reservation fencing defers non-idle BO destruction, and an upstream extra context-wide fence wait was rejected as unnecessary if page-table BO fencing is correct. Validate this invariant while addressing device-loss teardown; do not add a duplicate indefinite wait. Source and discussion are pinned in `docs/runtime-pm-failed-resume-audit.md` and `docs/upstream-references.md`.
- [x] Add the recovery-package, ACPI, and GRUB generator regressions plus the GRUB generator itself to the completed-build/qualification fingerprint inputs; refresh the completed fingerprint.
- [ ] Prepare a distinct experimental entry requiring the explicit unplugged external display/audio policy. No candidate is installed or activated.
- [ ] Only after separate owner authorization, prepare hardware qualification using `docs/recovery.md`. Runtime PM, physical hotplug wake, PCI rail sequencing, and all callback behaviors remain unqualified.

Pkgrel-4 implementation progress (2026-12-12): patches `0010`–`0013` add the fixed-route operator policy, initialize completion before notify installation, eliminate a second AMDGPU runtime-mode decision, and roll back a failed AMDGPU quiesce while the GPU remains powered. Cumulative patch application against the pinned 6.18.67 source passed. The full configured kernel and modules compiled with eight jobs; maximum sampled CPU package temperature was 86°C. Fresh package extraction, staging comparison, kernel/module release matching, required header tooling, and stock Arch ownership coexistence passed. GRUB, PCI numeric identity, static/shell, and ACPI regressions passed; ACPI used the isolated pinned iASL 20260930 extraction. The UML helper test kernel compiled, but execution remains blocked by sandbox ptrace denial (`Operation not permitted`). Package hashes and the completed-build fingerprint are in `docs/qualification.md`. This is software qualification only: no pkgrel-4 hardware boot, runtime-PM activation, or physical GPU transition occurred.

Pkgrel-5 implementation start: cumulative-tree review found that patch 0005's shared switcheroo resume wrapper required the optional apple-gmux readiness export for all runtime-PM clients, including ordinary PX and nouveau. Patch 0014 scopes that check to a dedicated GMUX PM-domain initializer; generic callbacks remain unchanged. A source-level callback-wiring regression has been added. This material source change requires package release 5 and focused compilation before candidate packaging. Physical runtime PM remains unauthorized and unqualified.

Pkgrel-5 software build result: the kernel image and all configured modules compiled, and matching kernel/headers packages were generated. Patch applicability and equality of all 24 changed files against the compiled tree passed; the completed fingerprint and package inspection passed. The staged pacman upgrade/removal regression now passes for the dedicated revision-2 recovery-package ownership model. Actual revision-2 recovery inputs are not on THICCpad, so the real recovery artifact and its physical bootability remain unqualified. See `docs/qualification.md` for hashes, warnings, thermal samples, test coverage, and physical status.

Pkgrel-6 software build result (2026-12-13): the complete configured kernel and modules compiled with eight jobs, and matching kernel/headers packages were generated. All 28 patched files matched the independently validated cumulative tree. Completed-build fingerprint verification passed for pinned source, patches, configuration, compiled source, and outputs. Fresh package extraction and stock package coexistence checks passed; GRUB, static guards, numeric PCI identities, switcheroo-domain wiring, ACPI inspection, and synthetic recovery-package ownership tests passed. Peak sampled CPU package temperature was 86°C; no sustained 90°C reading occurred. This establishes software build/package qualification only. Runtime PM, physical external routing behavior, recovery-package bootability, and full production callback integration remain unqualified. Failed-resume removal retains both postclose VM/CSA/seq64 cleanup ordering and unguarded atomic/DC/HPD/IRQ finalization blockers; keep physical transitions gated.

Failed-resume lifecycle review update (2026-12-13): the remove regression now asserts the actual DM atomic, HPD, IRQ, DC destruction and PRT callback paths against the cumulative pinned tree. Source review confirms the standard AMDGPU `fini_hw`/`fini_sw` lifetime split and TTM delayed BO release, and records the maintainer-reviewed objection to adding a duplicate context-wide HW-fence wait. The test prints the current unguarded display-finalization and postclose concurrency blockers intentionally. The complete applicable shell/static suite and the 14-case QEMU TCG helper KUnit suite passed. No kernel sources or packages changed and no full build was run; pkgrel 9 remains focused-object compiled only, pkgrel 6 remains latest full package, and no hardware runtime PM was activated.

Pkgrel-3 software build result (2026-12-12): `6.18.67-3-crackbook` and matching headers packages were generated on THICCpad and were not installed. Eight build jobs were used. The highest sampled package temperature was 85°C; no sustained 90°C reading occurred. The completed fingerprint re-verification passed, and all 23 patched files in the compiled tree match the independently validated cumulative tree. Package ownership checks found no collisions with stock `linux-lts` or `linux-lts-headers`. Package SHA-256 hashes and detailed inspection output are recorded in `docs/qualification.md`. Runtime PM remains entirely unqualified on hardware; the outstanding integration-path review/tests and all physical gates remain open.

No runtime power-off or runtime resume transition has been attempted. Package installation, GRUB/EFI edits, and CrackBook deployment are not part of this authorized development batch.

## Future phases

4. Qualify safe Radeon runtime suspend, power-off, and wake after source, build, and recovery gates.
5. Qualify Radeon-attached external-display hotplug and system suspend/resume.
6. Investigate SMC battery charge-limit capability and battery optimization.
7. Evaluate generally useful kernel fixes for upstream submission.

## Future project roadmap (separate workstreams)

- [x] Add isolated source-refresh manifest generation and ordered patch-drift audit tools with synthetic fixtures; see `docs/arch-kernel-maintenance.md`. They record pinned local inputs but do not fetch moving refs or verify Arch/kernel signatures.
- Automated Arch LTS update discovery, detached signature verification, full PKGBUILD evaluation, signed stable/candidate repositories, and promotion/rollback fixtures.
- Signed stable and candidate package repositories.
- FaceTime HD camera integration research and driver qualification. The Nov 2026 in-tree submission is unmerged and the existing driver maintainer objected to its submission/firmware completeness; monitor accepted upstream work and keep extracted Apple firmware out of this repository. See `docs/upstream-references.md`.
- Define integration interfaces for the separate MacControl suite: `macfand`, `maccontrold`, `macctl`, `mac-applet`, and `mac-overview`. The current standard-interface audit is in `docs/kernel-capability-interfaces.md`; a stable eligibility/state ABI remains open. Keep those userspace applications in their own repositories; this kernel repository contains only kernel interfaces and integration documentation.
- Qualify external display hotplug and system suspend/resume with both GPUs available.
- Investigate SMC battery charge-limit capability after stable power-management qualification. Current Linux lacks BCLM support; the upstream proposal has not qualified MacBookPro11,5. Owner read-only key evidence is outstanding; never write undocumented SMC keys. See `docs/battery-charge-limit.md`.

Runtime PM remains outside the completed Phase 1 baseline and unqualified on hardware.
