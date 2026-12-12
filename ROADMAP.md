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

## Phase 3 boot tooling and runtime PM source investigation — in progress

- [x] Record owner-supplied Intel/eDP, framebuffer-console and PRIME benchmark results; preserve revision 2 as the working hybrid baseline.
- [x] Add a deterministic GRUB additive-entry generator for Intel hybrid and Radeon fallback boots; it only writes to stdout and never edits boot files.
- [x] Add regression coverage for deterministic output, both modes, fixed safety arguments, and malformed/injection inputs.
- [x] Review sysfb, simpledrm, fbcon unregister/register behavior in exact Linux 6.18.67 source and document a generic upstream-fix direction; keep the hardware-qualified `initcall_blacklist=sysfb_init` boot workaround.
- [x] Review exact AMDGPU auto-runtime-PM gates, switcheroo PM domain, indexed GMUX power callback, PCI IDs/ASIC compatibility, and the November 2026 reference series.
- [x] Confirm `_PR3` absence in the supplied ACPI tables and capture the AMDGPU audio-function supplier/consumer device link.
- [x] Fix GRUB generator newline/CR handling, rejected override/conflicting PM arguments, path traversal regression case, and preserve custom root/kernel arguments.
- [ ] Implement checked indexed GMUX power transactions and error propagation through VGA switcheroo, with deterministic recovery after each failure point. The current switcheroo PM wrapper ignores route and power callback errors; GMUX indexed transactions also discard ready/completion timeout results. Require an ON recovery plus completion before any GPU resume after an OFF failure.
- [ ] Implement exact-model, default-disabled AMDGPU GMUX runtime PM with PCI config restore and powered-off access guards.
- [ ] Add KUnit fault injection for route/power timeout, rollback, identity rejection, PCI restoration, powered-off register access, audio dependency, and PRIME wake.
- [x] Record read-only runtime-PM observations. Source maps `1002:6821` to Verde and the Verde BACO callback returns 0; the captured DSDT/SSDT namespace has no `_PR3` on `PEG0`, making source-derived AMDGPU `has_pr3=false`.
- [x] Review the owner-supplied DSDT/SSDT dump; `_PR3` is absent from the captured namespace on `PEG0` (`0000:00:01.0`), directly explaining source-derived `has_pr3=false`.
- [x] Collect read-only `_PR3` namespace, PCI hierarchy/configuration and audio dependency evidence; do not change runtime controls.
- [ ] Build and package the runtime-PM candidate on THICCpad, preserving revision-2 artifacts and package coexistence.
- [ ] Later, under separate hardware authorization, qualify one-time warm/cold hybrid boots, preserved stock recovery, SSH recovery, then staged runtime suspend/wake.

Phase 3 scope in this checkpoint is documentation, additive boot tooling, and source review. No kernel runtime-PM patches, package build, installation, EFI/GRUB deployment, or GPU power transition was performed.

## Future phases

4. Qualify safe Radeon runtime suspend, power-off, and wake after source, build, and recovery gates.
5. Qualify Radeon-attached external-display hotplug and system suspend/resume.
6. Investigate SMC battery charge-limit capability and battery optimization.
7. Evaluate generally useful kernel fixes for upstream submission.

## Future project roadmap (separate workstreams)

- Automated Arch LTS kernel maintenance and source refresh qualification.
- Signed stable and candidate package repositories.
- FaceTime HD camera integration research and driver qualification.
- Define integration interfaces for the separate MacControl suite: `macfand`, `maccontrold`, `macctl`, `mac-applet`, and `mac-overview`. Keep those userspace applications in their own repositories; this kernel repository contains only kernel interfaces and integration documentation.
- Qualify external display hotplug and system suspend/resume with both GPUs available.
- Investigate SMC battery charge-limit capability after stable power-management qualification.

Runtime PM remains outside the completed Phase 1 baseline and unqualified on hardware.
