# Roadmap and Phase 1 task tracker

## Phase 1: experimental kernel development

- [x] Pin Arch `linux-lts 6.18.67-1` packaging commit and verify source/config hashes.
- [x] Verify Linux 6.18.67 source archive SHA-256.
- [x] Confirm MacBookPro11,5 four-lane quirk absent in baseline; add narrow DMI quirk.
- [x] Review T2 early GMUX patch at immutable commit; adapt for indexed pre-T2 access and exact DMI/PCI guards.
- [x] Add disabled-by-default `apple_gmux.force_igd=1` module parameter.
- [x] Preserve all three Arch downstream patches and pin all source/patch checksums.
- [x] Create separate kernel and headers package names with isolated `6.18.67-1-crackbook` module release.
- [x] Build ordered patch applicability validation and verify cumulative application.
- [x] Restore complete supplied hardware evidence and document AUX/panel-sequencing uncertainty.
- [x] Compile the full configured kernel and modules on THICCpad. The build produced `vmlinux`, `bzImage`, `apple-gmux.ko`, `i915.ko`, and `amdgpu.ko`; compilation is not hardware qualification.
- [x] Generate independent `linux-crackbook` and `linux-crackbook-headers` packages without installing them.
- [x] Verify source checksums, ordered cumulative patch application, static implementation guards, package release isolation, `force_igd` module parameter, and package file ownership against stock `linux-lts`.
- [x] Record package hashes and update the qualification record.
- [ ] Publish the completed Phase 1 implementation candidate.
- [ ] Physical hardware qualification remains a separate gate; no deployment or activation is authorized in this phase.

## Future phases

2. Qualify Intel eDP and native Retina output.
3. Qualify Intel-driven desktop with AMDGPU loaded and PRIME offloading.
4. Qualify safe Radeon runtime suspend, power-off, and wake.
5. Qualify system suspend/resume and battery optimization.
6. Evaluate generally useful fixes for upstream submission.

macfand and macfand-applet remain separate projects. Runtime PM is outside Phase 1.
