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

Latest cumulative review through patch 0039 confirms blockers beyond source-order tests: the GMUX access-loss path still invokes CHIP_VERDE early_fini/hw_fini callbacks, and failed-resume DRM close can encounter unguarded lastclose Display Core commit plus fence/scheduler lifetime hazards. Patch 0039 is an independent fbmem registration fix and does not address those runtime-PM risks. Do not skip finalization wholesale. Runtime PM remains default-disabled and physically unqualified; the current callback-test coverage matrix is in `docs/runtime-pm-failed-resume-audit.md`.

- [x] Implement generic fbcon handoff for a registered but unmapped framebuffer. Pinned-source application, the registration/unregister call-order regression, and focused `fbcon.o` compilation pass. The regression is now part of `scripts/check-static.sh`. Keep `initcall_blacklist=sysfb_init` until upstream review and separate physical qualification; see patch 0021 and `docs/runtime-pm-analysis.md`.

- [ ] Independent Radeon display sleep/wake investigation: owner confirms revision-2 Intel Retina + Radeon HDMI Reverse PRIME works at steady state, but the X desktop freezes after display wake while VT switching and Xorg restart recover. Exact pinned 6.18.67 source maps status 28 to `DC_FAIL_DP_LINK_BANDWIDTH`, not `ENOSPC`; the HDMI/TMDS stream itself bypasses the DP link-settings branch. The warning can arise in either atomic-state construction or temporary connector `mode_valid` probing, so connected, unassigned Radeon eDP-2 remains plausible but unconfirmed. The recovered DRM state postdates Xorg restart and cannot identify the failing candidate. The owner also observed intermittent red pixels that disappeared after moving the HDMI cable; a cable/connector issue is plausible but unconfirmed and is not established as the wake/status-28 cause. DPMS/Xorg blanking remain disabled, and no further wake reproduction should be requested until cable replacement and owner authorization. Capture pre-restart connector/mode-validation and Xorg logs before proposing a fix; keep eDP available for Radeon-routed recovery. No fix or physical requalification yet; see `docs/display-wake-failure.md`.

- [x] Add connector, signal, DC link index, candidate mode, and validation-caller diagnostics for failed Display Core stream construction (patch 0036). Cumulative applicability, the status-28 source regression, and focused `dc_state.o`/`amdgpu_dm.o` compilation pass. Instrumentation does not identify a root cause or fix the wake failure.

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
- [ ] Complete callback audit: resolve PM-core resume bookkeeping, failed-resume DRM/fence/scheduler teardown, active Display Core exclusion, practical idle eligibility, and remaining PCI/audio/PRIME/system-sleep dependencies. Source assertions and helper KUnit do not execute production callbacks.
- [x] Verify the exact PCI GPU-HDA device-link fixup, PM-core ordering, HDA runtime callbacks, and switcheroo audio-client path in Linux 6.18.67; add a hash-checked source regression and document limits. The existing stateless PM-runtime link keeps the GPU supplier active through audio resume/use/suspend; no duplicate link is needed. Stream-level HDMI audio and powered-off transitions remain unqualified.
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
- [x] Add patch 0019 to include DRM `filelist_internal` clients in the runtime-suspend busy gate. Exact Linux 6.18.67 review later established that DRM fbdev clients do call AMDGPU `.open` through `drm_client_init()` and `drm_file_alloc()`. Patch 0018's per-file PM reference therefore already covers them; the list gate is defense in depth. A persistent fbdev client still prevents practical suspend because its open reference remains held.
- [x] Recheck active GMUX client accounting in AMDGPU system `suspend`, `freeze`, and `poweroff` callbacks after the earlier `prepare` callback (patch 0020, pkgrel 9). The ordered 20-patch series, production callback source regression, and focused `amdgpu_drv.o` compile pass. Actual PM-core ordering is still unexecuted.
- [ ] Complete forced PCI removal and device-loss review, and validate system-sleep veto/PM-core bookkeeping. The guard is source-implemented but unexecuted. Full-kernel candidate build and physical PM remain gated.
- [x] Run the cumulative 14-case `apple-gmux-power-transition` KUnit suite with a QEMU x86_64 test kernel and TCG after UML execution was blocked by ptrace policy.
- [x] Bound the applesmc charge-key discovery helper's index count and data length, validate exact read lengths, and add synthetic regression fixtures. No SMC key data was written.
- [x] Recheck the applesmc helper against Linux 6.18.67 sysfs callbacks; add a best-effort post-read key-name check and a synthetic selector-change fixture. This detects common interleaving but cannot serialize the shared selector. The supplied runtime-PM evidence directory has ACPI/PCI data and no SMC key dump; owner hardware capability remains unknown.
- [x] Run ACPI inspection against the owner-supplied table directory with pinned iASL; it reports no `_PR3` nameseg in the DSDT/SSDT namespace. This agrees with prior source/evidence review and does not establish any SMC charging-key support.
- [x] Remove four stale package-inspection extraction directories after confirming no package build/transaction was active; preserve all candidate archives, the newest extraction, source archives, fingerprints, and prepared source.
- [ ] Retrieve or recover real pkgrel-2 package/image/initramfs/module inputs. No pkgrel-2 package archives were found in THICCpad's project package cache or local project search. `docs/recovery.md` now has a SHA-256-gated `scp`/extract procedure plus direct installed-file retrieval fallback. The exact CrackBook initramfs path and reachability remain owner/environment inputs; do not build a real recovery package until hashes and matching contents are verified.
- [x] Guard direct AMD Display Core IRQ set/ack/dispatch operations when AMDGPU hardware access is quarantined; return `-ENODEV` through disable callbacks. Patch 0022 ordered application, production-source regression checks, shell/static suite, and focused `amdgpu_dm_irq.o` compile pass. This does not close in-flight IRQ serialization, atomic KMS/DC shutdown, or postclose resource teardown; no physical transition is qualified. The next package release is pkgrel 11, but a full build remains gated on teardown correctness.
- [x] Implement patch 0024 GMUX DRM close/remove serialization: `drm_dev_enter()` spans complete `drm_release()` for pre-unplug closes, while post-unplug closes wait for KMS/IP and PCI teardown before software cleanup with hardware quarantined. Ordered 24-patch application, source regression, 14/14 helper KUnit tests under QEMU TCG, focused `amdgpu_device.o`/`amdgpu_drv.o` compilation, full shell regression sweep, manifest and recovery fixture passed. These checks do not execute callbacks or fence/concurrency behavior. Pending DC work and post-fini_hw resource lifetime are unresolved; no physical power transition is safe. See `docs/runtime-pm-failed-resume-audit.md` and `tests/test-gmux-remove-device-loss.sh`.
- [x] Review patch 0025 IRQ quiesce and fix the follow-on ordering defect in patch 0026: after GMUX access loss, skip IP power/clock ungate callbacks and drain host IRQ/IH work before IP teardown. The 26-patch series applies cumulatively; production-source regression and focused `amdgpu_irq.o` plus `amdgpu_device.o` compilation passed. The prepared compile tree was pkgrel 6 configuration with the exact cumulative source files overlaid; original sources, objects, and generated build metadata were restored. This is focused compile/static source qualification only. DC/IP workqueue concurrency, other direct hardware callbacks, full callback execution, and physical transitions remain open; do not build or activate a candidate until broader teardown review is complete.
- [ ] Keep close-time fence design consistent with upstream AMDGPU ownership: Linux 6.18.67 TTM reservation fencing defers non-idle BO destruction, and an upstream extra context-wide fence wait was rejected as unnecessary if page-table BO fencing is correct. Validate this invariant while addressing device-loss teardown; do not add a duplicate indefinite wait. Source and discussion are pinned in `docs/runtime-pm-failed-resume-audit.md` and `docs/upstream-references.md`.
- [ ] Design a usable yet safe idle-client contract. Source confirms the current opt-in is functionally runtime-busy on the observed CrackBook topology: connected eDP is rejected under `runpm=-1`; AMDGPU creates a persistent fbdev DRM client for nonempty connector lists; and patch 0018 holds a PM usage reference for every userspace DRM fd. Preserve these guards until open-file `mmap`/VRAM references, active work, fbdev ownership, close-time resume, and VM/BO lifetime semantics are reviewed. Do not set or force `amdgpu.runpm=-2` as a shortcut. See the source test and qualification matrix.
- [x] Trace the persistent-client runtime-PM reference chain through DRM core into the production AMDGPU `.open`/`.postclose` callbacks and extend the source regression. This proves the current reference model blocks suspend while the fbdev client exists; it does not provide a replacement idle-client design.
- [x] Verify the upstream AMDGPU DM per-active-CRTC runtime-PM reference balance fix is already included in pinned Linux 6.18.67; add an exact-source regression and immutable upstream/stable commit references. No duplicate backport is needed.
- [x] Add the recovery-package, ACPI, and GRUB generator regressions plus the GRUB generator itself to the completed-build/qualification fingerprint inputs; refresh the completed fingerprint.
- [ ] Prepare a distinct experimental entry requiring the explicit unplugged external display/audio policy. No candidate is installed or activated.
- [ ] Only after separate owner authorization, prepare hardware qualification using `docs/recovery.md`. Runtime PM, physical hotplug wake, PCI rail sequencing, and all callback behaviors remain unqualified.

Pkgrel-16 source work (2026-12-13): patch 0027 guards `amdgpu_irq_disable_all()` from invoking registered per-IP callbacks after GMUX access becomes unavailable. This follows patch 0026, which drains the host IRQ/IH work before teardown. The production-source regression now verifies the no-access return occurs before acquiring the IRQ lock or calling source callbacks. The 27-patch series applies; `amdgpu_irq.o` compiles with the cumulative source overlay; the full fail-fast applicable shell suite and 14/14 QEMU TCG helper KUnit suite pass. This is focused/source qualification only. No full build/package was run because callback lifecycle blockers remain.

Pkgrel-15 source work (2026-12-13): patch 0026 closes the reviewed `fini_hw()` order where power/clock ungate callbacks ran before the patch-25 host IRQ/IH drain after GMUX access loss. The callbacks now run only in the accessible branch; the quarantine branch drains first and skips them. Ordered 26-patch application, source regression, static checks, focused AMDGPU objects, and 14/14 QEMU TCG helper tests pass. No full kernel/package build was run because active callback-lifecycle blockers remain.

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

- [x] Add an isolated pacman/repo-add transaction regression using synthetic packages. Stable install, candidate upgrade, and primary removal preserve separately owned revision-2 recovery and stock-LTS fixture payloads. This checks transaction mechanics only, not real kernel payloads or bootability.

- [x] Add isolated source-refresh manifest generation and ordered patch-drift audit tools with synthetic fixtures; see `docs/arch-kernel-maintenance.md`. They record pinned local inputs but do not fetch moving refs or verify Arch/kernel signatures.
- [x] Add local promotion-record validation for pinned source/build inputs, package hashes, qualification status, and a separately versioned recovery artifact; test mutation and traversal rejection. This validates metadata only and does not sign, publish, or promote packages.
- [x] Add detached source-signature verification that pins both the keyring SHA-256 and expected signer fingerprint, snapshots verifier inputs, and fails closed on invalid signatures or signer mismatch. A real local signed-package check and protocol-fixture regressions pass; Arch source signature trust establishment and PKGBUILD evaluation remain open.
- [x] Add read-only Arch LTS packaging ref discovery. The helper reports `refs/heads/main` as a full commit ID and has malformed/duplicate/wrong-ref/failure fixtures; it does not fetch or establish trust. Live GitLab querying is blocked by DNS/network availability in this environment.
- [ ] Establish source-signing key trust, evaluate the full PKGBUILD, build signed stable/candidate repositories, and qualify repository promotion/rollback transactions.
- Signed stable and candidate package repositories.
- [ ] FaceTime HD camera: PR #368 remains open at immutable head `9e4102b6fbec0bc4863143b151ccc9e7ab2d32c4`, with 78 changed files at immutable head `9e4102b6fbec0bc4863143b151ccc9e7ab2d32c4`; a 2026-12-14 API recheck found no submitted reviews and no PR update after 2026-11-07. The maintainer plans to organize an upstream driver submission; OpenFTHD was acknowledged by its author as an incomplete proof of concept. CrackBook's `0000:05:00.0` label lacks numeric IDs and no stream is qualified. Next hardware evidence: read-only `lspci -nnvv -s 0000:05:00.0`; next source gate: maintainer-reviewed driver and established firmware workflow. Do not import pending driver code or Apple-extracted firmware. See `docs/facetimehd-camera.md`.
- Define integration interfaces for the separate MacControl suite: `macfand`, `maccontrold`, `macctl`, `mac-applet`, and `mac-overview`. The current standard-interface audit is in `docs/kernel-capability-interfaces.md`; a stable eligibility/state ABI remains open. Keep those userspace applications in their own repositories; this kernel repository contains only kernel interfaces and integration documentation.
- Qualify external display hotplug and system suspend/resume with both GPUs available.
- Investigate SMC battery charge-limit capability after stable power-management qualification. Current Linux lacks BCLM support; the upstream proposal has not qualified MacBookPro11,5. Owner read-only key evidence is outstanding; never write undocumented SMC keys. See `docs/battery-charge-limit.md`.

Runtime PM remains outside the completed Phase 1 baseline and unqualified on hardware.

- [x] Patch 0028 guards queued AMD Display Core idle/vblank work after GMUX access loss, keeps vblank stream/object cleanup, and adds a production-source ordering regression. The guard is deliberately limited: it does not serialize a worker already inside DC against a concurrent transition.
- [ ] Resolve remaining in-flight DC work, forced-removal VM/fence teardown, and production callback concurrency. Do not activate runtime PM while these remain open.

- [x] Trace delayed initialization IB-test work across AMDGPU suspend/resume and GMUX runtime-PM callbacks. The orderly path cancels it synchronously before switch-off and flushes it after successful resume; unexpected active-device loss while the worker runs remains unqualified.
- [ ] Add or identify a transition/removal barrier for a delayed IB test already executing during unexpected GMUX access loss; source-order regression does not execute concurrency.

Delayed IB work regression (2026-12-13): `tests/test-amdgpu-delayed-init-pm-order.sh` now runs from the static suite and is included in build fingerprints. It verifies the orderly runtime-PM cancel/queue/flush sequence on exact cumulative source; it deliberately leaves unexpected active-device loss and a running worker marked unqualified. The full static suite, shell syntax, source manifest and ordered 36-patch validation pass. This source-only update does not change pkgrel or produce a kernel package.

- [x] Correct package/build/source comparison inventory drift found before pkgrel-26 compilation: include patches 0035 and 0036 in both completed-build fingerprint and compiled-source comparison inputs. Add `tests/test-patch-inventory-consistency.sh` to compare the complete ordered 39-patch package series against validation, comparison, fingerprint, and source-hash manifests.
- [x] Re-run full source/inventory/static qualification after this correction. Static suite, shell syntax, source-manifest check, `makepkg --printsrcinfo`, and cumulative source validation pass. No pkgrel-26 full build/package has been started; runtime-PM teardown and in-flight Display Core callback blockers remain.

The corrected compiled-source comparator rejected a synthetic mutation in patch-0036's `dc_state.c`, then accepted the clean cumulative fixture with all 36 patched files matching. This validates the comparator's patch-0036 coverage only, not a compiled candidate.

- [x] Enforce the temporary THICCpad four-job build cap in `scripts/build-packages.sh`; reject invalid or over-cap `JOBS` before creating build directories. Add a no-build `--print-jobs` probe and regression cases for default, four, invalid, and over-cap settings. Static suite and shell syntax pass; no compilation was launched.

Pkgrel-17 source work (2026-12-13): patch 0028 applies cumulatively to the pinned Linux 6.18.67 tree. Checkpatch strict reports zero warnings. The fail-fast applicable shell regression sweep, source checks, ACPI inspection, synthetic package coexistence, patch hash verification and `makepkg --printsrcinfo` pass. Focused `amdgpu_dm_crtc.o` compilation passes through Kbuild's AMDGPU display include path; the retained pkgrel-6 source/object/command file were restored byte-for-byte. This is focused compilation, not a pkgrel-17 full kernel build or package. The 14-case helper KUnit suite remains the previously recorded QEMU TCG result; this patch does not change its helpers. Do not claim runtime-PM callback or hardware qualification.

- [x] Extend the failed-resume asynchronous-worker audit to VRR timing updates, DMUB notification callbacks, HPD RX offload and HDMI HPD debounce. Patch 0029 gates the identified DC work while keeping reference and work-object cleanup; add production-source regression coverage and update pkgrel to 18.
- [ ] Prove a transition/removal gate drains or serializes all currently active Display Core callbacks before hardware can become inaccessible. Readiness tests alone do not close that race.

Pkgrel-18 source work (2026-12-13): patch 0029 applies after patch 0028. Strict checkpatch reports 0 warnings; the 29-patch cumulative source validation, source manifest, shell syntax, full applicable fail-fast shell suite, async/idle work regressions, synthetic revision-2 recovery coexistence and package metadata pass. The changed `amdgpu_dm.o` compiles with the retained pkgrel-6 configuration and correct AMDGPU display include path; source/object/command and prepared config were restored byte-for-byte. Peak sampled temperature was 64°C and free disk remained 76 GiB. No full pkgrel-18 kernel build/package or physical qualification was performed. In-flight callbacks and complete DM teardown synchronization remain unresolved.

- [x] Fix the idle-worker queued-before-running teardown gap: after destroying its sole producer queue, disable the worker and `flush_work()` unconditionally before freeing the state; make worker enable/running accesses explicit with READ_ONCE/WRITE_ONCE and add ordering regression coverage.
- [ ] Continue auditing asynchronous callback lifetime and serialize any in-flight Display Core work before transitions to an unknown hardware state. The idle work item is now drained, but the broader DC callback race remains.

Pkgrel-19 source work (2026-12-13): patch 0030 fixes the pending idle-work lifetime gap in teardown. The 30-patch cumulative series, strict checkpatch, source manifest, full applicable fail-fast shell suite, static regressions and synthetic recovery ownership fixture pass. Focused `amdgpu_dm.o` and `amdgpu_dm_crtc.o` builds pass using the pkgrel-6 configuration; all overwritten source/object/command/config artifacts were restored byte-for-byte. Peak sampled temperature was 60°C; 76 GiB remained free. No full pkgrel-19 build/package was performed. Callback execution, racing teardown, runtime PM and hardware remain unqualified.

- [x] Move dynamically allocated AMDGPU DM VMIN/VRR work off global `system_wq` onto a per-device queue with normal scheduling priority, release retained streams on enqueue-unavailable fallback, unregister IRQ producers on initialization unwind, and drain the queue before connector/DC/lock teardown. Patch 0031 and a production-source ordering regression cover normal and failed-init teardown.
- [x] Drain queued VMIN/VRR work during ordinary DM suspend after DRM state/IRQ and HPD work quiesce, before setting DC to D3 (patch 0032). The production-source regression checks this ordering.
- [ ] Establish a true runtime power-transition barrier for callbacks already executing inside DC; patch 0031 only drains work at finalization and does not make a readiness flag a transition lock.

Pkgrel-20 source work (2026-12-13): patch 0031 applies after patch 0030 and drains AMDGPU DM's VMIN/VRR work before teardown. Production-source regression, cumulative patch application, and focused `amdgpu_dm.o` compilation pass; overwritten source/object/command/config files were restored byte-for-byte. Highest observed temperature sample during focused work was 65°C; 76 GiB remained free. No full pkgrel-20 build/package was performed. Static ordering and focused compilation do not execute teardown concurrency or serialize active DC callbacks against power loss; runtime PM remains unqualified.

Pkgrel-21 source work (2026-12-13): patch 0032 extends the VMIN/VRR queue lifetime fix to suspend: drain queued updates after DM state, IRQ, and HPD work quiesce and before DC enters D3. The 32-patch series, strict checkpatch, source manifest, shell syntax, `makepkg --printsrcinfo`, static suite, suspend-order regression, and applicable tooling tests pass. Focused `amdgpu_dm.o` compilation passed; the retained pkgrel-6 source, header, object, and command file were restored and hashes verified. One observed CPU package sample was 55°C; 76 GiB remained free. No full pkgrel-21 build/package or physical PM qualification was performed. The remaining in-flight DC callback and producer-barrier audit stays open.
# pkgrel 22 DM IRQ lifetime work (2026-12-13)

- [x] Backport the reviewed upstream DM IRQ handler/work lifetime correction as patch 0033, retaining the project’s already explicit init-unwind and normal teardown call sites.
- [x] Add a production-source ordering regression, update package/source/fingerprint manifests, and validate the 33-patch series.
- [x] Focused compile of `amdgpu_dm_irq.o` passed; original pkgrel-6 source/object/command/config artifacts were restored and checksummed.
- [ ] Full candidate build/package remains deferred until outstanding failed-resume cleanup, PM callback, and DC transition barriers are resolved. No IRQ callback race or physical transition has been qualified.
- [ ] Continue the failed-resume DRM teardown and practical runtime-PM lifecycle audits; runtime PM remains default-disabled.
# pkgrel 23 legacy DCE HPD work protection (2026-12-13)

- [x] Keep the Verde/DCE6 AMDGPU hotplug worker from overlapping GMUX runtime suspend or PCI removal: hold the unplug guard and an active-only runtime-PM reference; skip without waking suspended Radeon (patch 0034).
- [x] Add a production-source regression, fingerprint/manifests and qualify focused `amdgpu_display.o` compile; source/object/command/config artifacts restored and verified.
- [ ] Full package build deferred until the remaining callback/lifecycle blockers are resolved. No race execution or physical qualification; automatic external hotplug wake remains unsupported.

# Arch LTS update discovery tooling (2026-12-13)

- [x] Add `scripts/discover-arch-lts-commit.sh` to query the Arch packaging branch and emit the immutable commit as JSON; add regression coverage for success, malformed output, duplicates, wrong ref, and remote failure.
- [x] Document how discovery feeds the pinned refresh-manifest workflow and its trust limits.
- [ ] Live ref discovery could not be verified: GitLab DNS resolution failed in this environment. No current upstream commit is claimed. Source signature trust, fetch/PKGBUILD validation, signing, repository publication, and transaction rollback remain open.
- [x] Shell syntax, static suite, patch-series audit, refresh manifest, discovery fixtures, and applesmc helper fixtures passed. No kernel source or package was changed and no full kernel build was run.

## pkgrel 24 source work — PCI resume failure cleanup (in progress)

- [x] Confirm the pinned Linux PCI core's enable-failure path can leave a previously restored Bus Master bit set: `pci_enable_device_flags()` rolls back `enable_cnt`, while `do_pci_enable_device()` does not clear Command.MASTER in its error branch.
- [x] Add patch 0035 to clear and verify PCI Bus Mastering after saved-config or device-enable failure, gated on the already-completed GMUX D0 and identity checks.
- [x] Run cumulative 35-patch application, helper KUnit execution (14/14 under QEMU TCG), focused production compilation of `amdgpu_drv.o`, and source/static checks; see `docs/qualification.md`.
- [ ] Continue the separate forced-removal and AMDGPU hardware callback teardown audit. This change does not qualify runtime PM, and no pkgrel-24 package has been built.

## pkgrel 25 source work — Display Core candidate diagnostics (in progress)

- [x] Add patch 0036 after the current runtime-PM series. Failed stream allocation reports signal, link index, mode dimensions and pixel clock; AMDGPU DM logs connector identity and validation details; failed `mode_valid` probes identify their caller.
- [x] Validate the ordered 36-patch series against pinned Linux 6.18.67 and extend the status-28 regression to assert connector and mode-probe diagnostics.
- [x] Compile `dc_state.o` and `amdgpu_dm.o` against the cumulative source overlay using four jobs. All 47 source/config/object paths in the retained pkgrel-6 tree were restored byte-for-byte; peak sampled temperature was 72°C.
- [ ] Defer the full pkgrel-25 build/package while forced-removal cleanup, DC transition serialization, practical idle eligibility and production callback tests remain blockers. No physical wake reproduction was performed; DPMS stays disabled pending cable replacement and owner authorization.

## Failed-resume close/remove audit correction (2026-12-13)

- [x] Re-read cumulative patch 0024 and exact DRM 6.18.67 unplug/release paths. Correct the earlier audit: GMUX `drm_release()` is held inside DRM unplug SRCU; releases that enter after unplug wait for `gmux_remove_done`.
- [x] Strengthen `tests/test-gmux-remove-device-loss.sh` to check whole-release ordering and removal completion placement.
- [ ] Resolve the pre-unplug failure interleaving: `no_hw_access` can be set before unplug is published; a release may enter SRCU and wait for VM fences while removal waits to reach fence force-completion. The exact `drm_lastclose()` → fbdev restore → AMDGPU DM atomic commit path has no GMUX access-loss guard. Develop a tested lifecycle protocol that covers both issues.
- [x] Focused production-source regression passes. It does not execute the deadlock interleaving; runtime PM remains default-disabled and blocked from physical activation.

## Diagnostic and hardware-capability tooling follow-up (2026-12-13)

- [x] Bound PCI and DRM connector sysfs reads in the display-wake collector to two seconds and 64 KiB per attribute. A synthetic FIFO and oversized modes file exercise timeout and output caps; this is script-level qualification, not hardware execution.
- [x] Expand applesmc helper fixtures for malformed key counts, excessive count width, and malformed key data lengths. The helper still changes only the shared selector and reads key data; physical SMC support and selector serialization remain unknown.
- [x] Correct the failed-resume teardown regression's default input from an incomplete patch-validation scratch tree to the retained full cumulative `build/kunit-source` tree; document the default and retain the explicit source-tree override.
- [x] Rerun the complete applicable shell/static regression suite with the full cumulative source fixture; all invoked checks passed. Static `PARTIAL` findings remain open and do not count as production callback qualification.
- [ ] Continue production-level GMUX removal/Display Core concurrency review. A DM atomic-commit access-loss guard and a close-versus-fence-force-completion protocol are still unresolved and block any runtime power transition.
- [x] Recheck AMDGPU idle-open series v5 against the pinned source and latest thread. It remains incomplete: the author withdrew patch 3/4 on 2026-12-10, no corrected revision or maintainer review appears in the thread as of 2026-12-13, and the selective ioctl-resume prerequisite (`f90562014109`) plus trap-handler implementation are absent from Linux 6.18.67. No source patch is suitable to backport yet; details are in `docs/upstream-references.md`.
- [ ] Re-review a corrected, reviewed AMDGPU idle-open series when posted, including dependencies and close-time device-loss semantics before changing the current conservative PM references.

## pkgrel 26 source work — fbcon failed-handoff recovery (2026-12-13)

- [x] Make patch 0021 check replacement mapping failure and fall back through fbcon's existing console-unbind cleanup instead of leaving mappings to an unregistering framebuffer.
- [x] Extend the pinned-source regression for the mapping error, diagnostic, and fallback cleanup; retain verification of framebuffer unregister ordering.
- [x] Validate all 36 patches cumulatively, pass strict checkpatch, static/shell/source-metadata checks, and compile `fbcon.o` with four jobs. Restore and verify the retained pkgrel-6 source/object/config artifacts.
- [ ] Full pkgrel-26 build/package remains deferred. Runtime-PM failed-resume release races and Display Core transition barriers are unresolved; the fbcon patch also awaits upstream review and physical console qualification.

## Failed-resume fence-access audit update (2026-12-13)

- [x] Trace the exact GMUX-loss `fini_hw` path into `amdgpu_fence_driver_hw_fini()`, `amdgpu_fence_driver_force_completion()`, UVD Verde fence backing storage, and TTM kernel mapping. Extend the production-source regression to assert the force-complete-before-timer-delete order and possible VRAM I/O mapping.
- [ ] Replace unsafe ring-memory fence completion only after a scheduler stop/cancel protocol preserves pending job, BO, and VM cleanup ownership. The existing close/remove fence deadlock means simply moving force completion earlier is not safe. This is an additional runtime-PM blocker; no hardware transition or full candidate build is allowed.

## DRM scheduler cancellation audit update (2026-12-13)

- [x] Extend the failed-resume removal regression to inspect pinned Linux `drm_sched_stop()`, `drm_sched_fini()`, `drm_sched_cancel_remaining_jobs()`, and AMDGPU `amdgpu_sched_ops`.
- [x] Confirm AMDGPU has no `cancel_job` backend; scheduler fini only drains remaining jobs through that optional callback, and scheduler stop can wait indefinitely for a hardware-dependent finished fence.
- [x] Review the emergency reset `amdgpu_job_stop_all_jobs_on_sched()` helper. It signals scheduler finished fences but does not provide an execution/workqueue/DMA cancellation barrier, so it is not reusable as teardown cancellation.
- [ ] Design removal that guarantees job producers and GPU DMA are quiesced before canceling/freeing pending IB, BO, VM, and fence state, while allowing close/remove to make progress without a circular wait. No safe generic patch is justified yet; static regression and full static suite pass but do not execute callback races.
- [x] Execute existing DRM scheduler KUnit as generic execution coverage. The full `drm_sched_*` suite passed 13/13 under x86_64/QEMU TCG from an isolated build, including the generic scheduler cancellation test. It does not qualify AMDGPU lost-device teardown. Four-job compilation hit sustained 90°C and was stopped; the successful resumed build/test used one job. See `docs/qualification.md`.

## PM-core unwind follow-up (2026-12-13)

- [x] Verify exact Linux 6.18.67 system-suspend and hibernation failure unwind: the PM core resumes devices whose suspend callback returned an error. Add `tests/test-gmux-system-sleep-pm-unwind.sh` covering PM-core and AMDGPU source order.
- [ ] Resolve resume-error state divergence: PM core clears `is_suspended` before calling resume and leaves it cleared on error; AMDGPU also clears `in_s0ix`/`in_s3` after a failed resume while `in_suspend` remains set. Design recovery consistent with PM-core and AMDGPU device-loss semantics, then add production-path fault tests.
- [ ] Establish callback-level rollback correctness for failures at each AMDGPU system suspend/freeze stage; source control flow does not prove partial IP teardown is recoverable.
- [ ] Continue full runtime-PM/removal blockers. Runtime PM remains default-disabled; no full candidate build, package, installation, or physical power transition was performed.

## pkgrel 27 source work — suspend-stage rollback (2026-12-13)

- [x] Propagate phase-1 and phase-2 IP suspend failures in the opt-in GMUX mode so the PM rollback path runs before switcheroo may remove power.
- [x] Mark a phase-1 IP block as needing resume when its suspend callback fails after a possible partial transition; preserve phase-2 callback errors rather than returning success.
- [x] Track whether fence hardware teardown actually dropped its IRQ references, avoiding duplicate fence IRQ initialization after early suspend failures.
- [x] Reject manual VGA switcheroo power-off requests while GMUX runtime PM owns power transitions.
- [x] Add a production-source ordering regression; all 40 patches apply cumulatively, source manifests and package metadata validate, checkpatch reports no warnings, and focused `amdgpu_device.o` compilation passes with four-job maximum using the retained pkgrel-6 configuration and cumulative source overlay.
- [ ] The regression is static and does not inject failures into AMDGPU PM callbacks or test IRQ reference counts. PM-core error bookkeeping, failed-resume removal/postclose/fence safety, active DC callback exclusion, practical idle eligibility, and physical rail qualification remain blockers. No full pkgrel-27 kernel build/package or installation was performed.


## pkgrel 28 source work — failed-resume sleep-state consistency (2026-12-13)

- [x] Keep `in_s0ix`/`in_s3` set after failed AMDGPU resume only in opt-in GMUX mode; successful resume and other run-PM modes retain historical behavior.
- [x] Update the PM-core unwind regression to verify the production wrapper and preserve the generic-PM partial finding.
- [x] Validate 41 ordered patches, hashes/manifests, package metadata, full static suite, strict checkpatch, and focused `amdgpu_drv.o` compile at four-job maximum; restore source/object and pkgrel-6 generated configuration from preserved headers staging. Peak sampled package temperature was 67°C; 76 GiB free.
- [ ] No full pkgrel-28 kernel build/package. PM-core state divergence, failed-resume teardown, active Display Core callback exclusion, practical idle eligibility, and physical qualification remain open.

## Regression-suite reproducibility follow-up (2026-12-13)

- [x] Add `scripts/run-tests.sh` to execute all 37 shell regressions sequentially with explicit source fixtures and isolated iASL discovery.
- [x] Correct standalone defaults for the DM worker, DM IRQ lifetime, PCI resume-quiesce, and Radeon HPD work source tests; the maintained cumulative source fixtures differ by patch stage and must be selected deliberately.
- [x] Run the complete shell suite: 37/37 passed. Run `scripts/check-static.sh`: passed. Re-run the QEMU TCG `apple-gmux-power-transition` suite: 14/14 passed.
- [x] Refresh the 41-patch cumulative source validation against pinned Linux 6.18.67; all ordered patches apply.
- [x] Compare the KUnit test source fixture against the cumulative source. Back up and synchronize eight stale patch-touched files, verify all 36/36 patch-touched paths byte-for-byte, rebuild the test kernel incrementally with four jobs, and rerun 14/14 helper tests. The KUnit config excludes the production GMUX and AMDGPU drivers, so callback integration remains untested.
- [ ] These are source/helper regressions only. Failed-resume DRM teardown, Display Core transition exclusion, PM-core resume bookkeeping, practical suspend eligibility, and physical GMUX/PCI power qualification remain unresolved; do not build or activate pkgrel 29 until source safety blockers close.

## Indexed GMUX serialization review (2026-12-13)

- [x] Reviewed the cumulative indexed transaction path: `power_lock` covers the entire power request/wait/recovery sequence; `index_lock` serializes status clear and both command writes against the ACPI notify handler. The route transaction holds `index_lock` across read/write/readback/rollback but is intentionally independent of `power_lock`.
- [x] Recorded an evidence limit: POWER completion has no transaction identifier. A delayed interrupt after a timed-out operation cannot be associated with a particular command from source alone. Resume still requires exact live PCI identity/readiness before PCI restoration or GPU access; an acknowledgement is not measured rail state.
- [ ] Exercise completion timeout followed by delayed old completion using a production-path-capable mock or KUnit seam. Existing helper KUnit tests model callback acknowledgements but do not exercise GMUX indexed I/O, the ACPI notify handler, or this late-event interleaving.
- [ ] Runtime PM remains default-disabled. Failed-resume DRM cleanup, Display Core transition exclusion, PM-core callback consistency, persistent-client idle eligibility, and real revision-2 recovery payload remain open. No pkgrel-29 build/package or physical transition was performed.

## Indexed GMUX locking regression (2026-12-13)

- [x] Added `tests/test-gmux-indexed-locking.sh`, a production-source structural regression for the indexed power/notify/route mutex boundaries. Wired it into `scripts/check-static.sh`, the all-tests runner via its existing `test-gmux-*` fixture mapping, and completed/resumable build fingerprints.
- [x] The focused test passes. `scripts/check-static.sh` passes and the complete runner passes **38/38** shell regressions, including the new production-source lock-boundary check. Shell syntax, `makepkg --printsrcinfo`, source-manifest hashes, and whitespace checks pass.
- [x] Closed a resumable-fingerprint gap: `scripts/check-static.sh` is now part of resumable-build inputs, and the patch-inventory regression verifies both it and the indexed-locking test are fingerprinted. The focused inventory regression passes.
- [ ] The test cannot prove runtime lock behavior, interrupt timing, power-rail state, or late-completion attribution. No kernel patch, build, package, install, or physical transition is part of this test-only change.

## Switcheroo runtime-PM error-path coverage (2026-12-13)

- [x] Corrected stale documentation that described the original 6.18.67 switcheroo implementation. Cumulative patches 0005/0014 now check the IGD route and GMUX power-on errors, gate PCI/driver resume on readiness, and explicitly handle failed OFF and rollback states.
- [x] Expanded `tests/test-switcheroo-gmux-domain.sh` to assert production-source resume and suspend error ordering and guarded rollback. Wired it into `scripts/check-static.sh`, resumable fingerprints, and the fingerprint inventory regression; focused test passes.
- [ ] These remain source-order assertions, not PM callback fault injection or execution. PM-core state after rollback errors, and physical power transitions, remain unqualified.


## Cumulative helper KUnit rerun (2026-12-14)

- [x] Reapply and validate all 41 ordered patches against pinned Linux 6.18.67; cumulative patch validation passes.
- [x] Verify all 36 patched source paths in the synchronized KUnit fixture match the cumulative validated tree byte-for-byte.
- [x] Rebuild and run `apple-gmux-power-transition` under QEMU TCG with four jobs: **14/14 pass**. The first attempt selected the pristine tree and correctly failed because the test Kconfig symbol was absent; the corrected run used `build/kunit-source`.
- [x] Record 258.9-second test-kernel rebuild, 2.4-second QEMU execution, highest sampled CPU package temperature 84°C, and 75 GiB free. Temperature sampling was periodic.
- [ ] These helper tests still exclude production apple-gmux/AMDGPU callback integration. Failed-resume DRM removal/postclose/fence lifetime and active Display Core transition exclusion remain unresolved; no pkgrel-29 full build/package, installation, or physical transition is authorized.


## pkgrel 29 source work — fbmem registration lifetime (2026-12-14)

- [x] Backport upstream-accepted fbmem behavior as independent patch 0039; preserve original attribution and record patch SHA-256 in the source manifest.
- [x] Validate all 42 ordered patches against pinned Linux 6.18.67; patch inventory and source hashes pass.
- [x] Add regression for ignored post-registration fbcon takeover error while preserving earlier error propagation.
- [x] Focused `fbmem.o` compile completed with four jobs; CPU package sample 68°C; 75 GiB free. This was not a full kernel/module build or package.
- [x] Full shell suite 39/39 and static suite passed; shell syntax and `makepkg --printsrcinfo` passed.
- [ ] Failed-resume DRM/fence/scheduler lifetime, in-flight Display Core exclusion, practical Radeon idle eligibility, production callback execution, real revision-2 recovery payload, and physical qualification remain open. Do not build or activate pkgrel 29 until source safety blockers close.


## Verde failed-resume finalizer inventory (2026-12-14)

- [x] Inspected the exact Linux 6.18.67 CHIP_VERDE IP registration and each selected `hw_fini` callback. GMC v6, SI IH, GFX v6, SI DMA, legacy DPM, Display Core and UVD have hardware-facing or mixed finalizers; SI common is a no-op; VCE is not registered for Verde.
- [x] Added `tests/test-verde-failed-fini-inventory.sh` to check the production registration and reviewed callback operation shape, and included the test in static checks, the full runner, and completed/resumable build fingerprints.
- [x] `scripts/check-static.sh` passed; the complete shell regression suite passed **40/40**. Peak observed CPU package temperature after source tests: 59°C; free space: 75 GiB. No compile was needed or run.
- [ ] This is a static inventory only. Callback execution, transition/removal races, PCI/rail state and physical runtime PM remain unqualified. The failure-safe teardown design is still open; do not build or activate pkgrel 29 runtime PM until the blocker closes.


### Finalizer ordering and error bookkeeping follow-up

- [x] Extended the cumulative-source regression to assert the early-fini → KFD/userqueue → SMU shutdown → reverse hardware-fini order and the generic `hw_fini` wrapper's error handling.
- [x] Confirmed the Verde order starts with SI DPM shutdown before the reverse walk, then UVD, Display Core, SI DMA, GFX, IH, GMC and SI common. The wrapper currently logs callback errors but unconditionally clears `status.hw`, so that flag cannot prove a finalizer succeeded.
- [x] Traced SI DPM under `no_hw_access`: guarded reads return zero, but the SI SMC-running predicate interprets zero reset/clock fields as running and may enter bounded 200 ms/1 s command-response polling with writes discarded. This is a false-state/wasted-wait issue, not evidence of unguarded MMIO.
- [x] Extended the cumulative source regression into `amdgpu_device_ip_fini()` software teardown, including UVD scheduler/BO/ring cleanup, DMUB BO cleanup, and GMC VM/GEM/TTM cleanup entry points.
- [ ] Those cleanup calls retain job/fence/BO/DRM-file dependencies and are only structurally checked. Do not skip callbacks or force fence signals; close/remove synchronization and device-loss resource lifetime still require a production-path design and concurrency qualification.
- [x] Re-ran the full shell suite after adding those production-source assertions: **40/40 passed**. Post-suite CPU package temperature was 60°C; 75 GiB remained free.
- [x] Re-ran the complete shell regression suite with the test mapped to the cumulative KUnit source fixture: **40/40 passed**. Shell syntax and `makepkg --printsrcinfo` passed; post-test CPU package sample was 62°C and 75 GiB remained free.
- [ ] This improves source evidence only. No callback failure, GPU accessibility, or concurrent teardown is executed; no runtime-PM teardown patch is safe until error-aware software/hardware finalization is designed and tested.


## THICCpad build limit update (2026-12-14)

- [x] Owner raised the temporary build concurrency cap to eight jobs. `scripts/build-packages.sh` defaults to eight, accepts 1–8, and rejects invalid or over-cap values before creating build directories.
- [x] Updated `tests/test-build-jobs-cap.sh`, `AGENTS.md`, and `docs/qualification.md`. Focused regression and static suite passed; no compilation was started.
- [x] Full shell suite passed **40/40** with the new cap; wrapper syntax and PKGBUILD metadata passed. Post-test CPU package sample was 62°C and 75 GiB remained free. No compilation was run.
- [x] Full shell regression suite passed **40/40** with the new cap; wrapper syntax and PKGBUILD metadata passed. Post-test CPU package sample was 62°C and 75 GiB remained free. No compilation was run.
- [ ] The completed-build fingerprint now correctly differs because the build wrapper and its regression changed. Do not reuse existing build outputs unless the fingerprint is re-established; the full pkgrel-29 build remains deferred by the runtime-PM teardown blocker.
