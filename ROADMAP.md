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
- [ ] Complete kernel, apple-gmux/i915 module compilation and package generation on THICCpad. A full Arch configuration build was started at four jobs, then interrupted with SIGINT after the owner reported 97°C CPU temperature. Compilation had reached later configured network/USB modules; the full kernel link and package generation did not complete. No package was generated. Resume only after the owner confirms the thermal service and host temperatures are stable.
- [ ] Inspect package contents, module metadata, package ownership, and coexistence against stock `linux-lts`.
- [ ] Publish complete Phase 1 candidate after build/package validation. This checkpoint publishes the implementation and records the interrupted build; it is not the completed candidate.
- [ ] Hardware qualification remains a separate later gate; do not deploy or activate in Phase 1.

## Future phases

2. Qualify Intel eDP and native Retina output.
3. Qualify Intel-driven desktop with AMDGPU loaded and PRIME offloading.
4. Qualify safe Radeon runtime suspend, power-off, and wake.
5. Qualify system suspend/resume and battery optimization.
6. Evaluate generally useful fixes for upstream submission.

macfand and macfand-applet remain separate projects. Runtime PM is outside Phase 1.
