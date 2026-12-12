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

- [x] Record owner-supplied Radeon-control and Intel-experimental boot results, including verified DMI/PCI/subsystem identities.
- [x] Confirm pinned Linux values: `PCI_VENDOR_ID_ATI=0x1002`, `PCI_VENDOR_ID_AMD=0x1022`.
- [x] Correct the Radeon vendor guard, add individual identity diagnostics, and verify route/rollback register readback.
- [x] Add a compile-and-run PCI vendor regression test using the pinned `pci_ids.h` numeric values.
- [x] Increment kernel package release to `6.18.67-2-crackbook`; update release-aware inspection and recovery paths.
- [x] Reconcile the prepared build tree; verify the prior fingerprint before updating the release, rebuild the full kernel/modules, then compare all nine patched source files and record the final source/config/output fingerprint.
- [x] Generate pkgrel 2 kernel and headers packages without installing them.
- [x] Inspect the generated packages, module parameter/readback strings, release vermagic, kernel image, headers tooling, staging equivalence, and stock-package path ownership.
- [x] Publish updated evidence, hashes, and final Phase 2 corrective candidate.

Phase 2 physical result: the owner qualified the corrected Intel route, native Retina panel, Intel desktop, AMDGPU acceleration, and Radeon PRIME offload on CrackBook. Detailed evidence and the framebuffer-console workaround are in `docs/hardware-evidence.md`. This qualification applies to pkgrel 2 graphics behavior only; it does not qualify runtime PM.

## Phase 3 boot tooling and runtime PM source investigation — in progress

- [x] Record owner-supplied Intel/eDP, framebuffer-console and PRIME benchmark results; preserve revision 2 as the working hybrid baseline.
- [x] Add a deterministic GRUB additive-entry generator for Intel hybrid and Radeon fallback boots; it only writes to stdout and never edits boot files.
- [x] Add regression coverage for deterministic output, both modes, fixed safety arguments, and malformed/injection inputs.
- [x] Review sysfb, simpledrm, fbcon unregister/register behavior in exact Linux 6.18.67 source and document a generic upstream-fix direction; keep the hardware-qualified `initcall_blacklist=sysfb_init` boot workaround.
- [x] Review exact AMDGPU auto-runtime-PM gates, switcheroo PM domain, indexed GMUX power callback, PCI IDs/ASIC compatibility, and the November 2026 reference series.
- [x] Record read-only runtime-PM observations. Source maps `1002:6821` to Verde and the Verde BACO callback returns 0; absent ATPX plus enabled PCIe hotplug makes ACPI `_PR3` the remaining auto-PM gate, pending direct confirmation.
- [ ] On CrackBook, collect read-only `_PR3`/`has_pr3`, PCI hierarchy/configuration and audio dependency evidence; do not change runtime controls.
- [ ] Prepare a separately reviewable, opt-in, exact-model/indexed-GMUX runtime-PM design only after all source dependencies and error/rollback semantics are resolved. No runtime PM implementation is enabled in this candidate.
- [ ] Later, under separate hardware authorization, qualify one-time warm/cold hybrid boots, preserved stock recovery, SSH recovery, then staged runtime suspend/wake.

Phase 3 scope in this checkpoint is documentation, additive boot tooling, and source review. No kernel runtime-PM patches, package build, installation, EFI/GRUB deployment, or GPU power transition was performed.

## Future phases

4. Qualify safe Radeon runtime suspend, power-off, and wake after source and recovery gates.
5. Qualify system suspend/resume and battery optimization.
6. Evaluate generally useful fixes for upstream submission.

macfand and macfand-applet remain separate projects. Runtime PM is outside Phase 1.
