# Patch provenance and licensing

Project patches are intended for the Linux kernel tree and are distributed under the kernel's GPL-2.0-only terms. They do not replace upstream file copyright or SPDX headers.

1. `0001-i915-macbookpro11-5-ddi-a-four-lanes.patch` is a narrow backport based on Theo Andersen Carton's v3 proposal at https://lists.openwall.net/linux-kernel/2026/09/17/2543. The proposal's `Signed-off-by` attribution and Jani Nikula review are documented at https://lists.openwall.net/linux-kernel/2026/10/30/847. The local patch hash is pinned in `docs/source-manifest.sha256`.
2. `0002-apple-gmux-indexed-igd-routing.patch` adapts the early-select idea from Orlando Chamberlain's T2 Linux patch, based on work by Kerem Karabay. It uses indexed GMUX callbacks and exact MacBookPro11,5 guards, saves/restores routing and VGA default on probe failure/removal, and exports the VGA default setter required by modular apple-gmux. The source patch is immutable at T2 commit `210dd28b751eb389c55e25689aa042d3b6d992f9`; its content hash is in `docs/upstream-references.md`.
3. `0003-apple-gmux-routing-diagnostics.patch` adds before/after route diagnostics for the opt-in selection.
4. `0004-apple-gmux-indexed-transactions.patch` adds checked indexed ready/completion handling, serialized status acknowledgements, explicit uncertain power state, checked power-on recovery, and a serialized three-register route transaction with readback and best-effort rollback. Route cache state changes only after all target register values verify. The `0x50` read is not treated as a power-state readback.
5. `0005-vga-switcheroo-power-errors.patch` propagates mux/power errors through the PM domain and blocks resume until GMUX and PCI readiness checks pass.
6. `0006-amdgpu-indexed-gmux-runtime-pm.patch` adds the separately opt-in, exact MacBookPro11,5 GMUX runtime-PM mode and PCI save/restore ordering. It retains the existing Radeon audio supplier/consumer link and does not claim hardware qualification.
7. `0007-apple-gmux-kunit-tests.patch` adds tests for shared transition policy, route partial-write/readback rollback, identities/topology, timeout/recovery, and PCI resume order.
8. `0008-amdgpu-gmux-off-access-guards.patch` adapts selected safety ideas from patches 09–12 of Atharva Tiwari and Andre Eikmeyer's November 2026 proposal: readiness checks for register helpers, runtime references around direct DP AUX access, AC/DC notification deferral while suspended, and no panel power-savings control when an eDP sink is absent. The original authors and thread are cited in `docs/upstream-references.md`; this local adaptation is not represented as their submitted patch.
9. `0009-apple-gmux-access-guard-tests.patch` tests the same register/AUX/AC event policy helpers called by the implementation. It does not simulate the full AMDGPU or hardware paths.
10. `0010-amdgpu-gmux-external-route-policy.patch` preserves the Radeon-fixed external route and requires an explicit no-external-display/audio policy before runtime PM can be enabled.
11. `0011-apple-gmux-initialize-completion-before-notify.patch` closes a GMUX completion/GPE initialization race.
12. `0012-amdgpu-detect-runtime-pm-once.patch` avoids repeating runtime mode detection after switcheroo registration.
13. `0013-amdgpu-gmux-suspend-rollback.patch` restores a partially quiesced driver while the GMUX rail remains on.
14. `0014-vga-switcheroo-gmux-only-readiness.patch` keeps the optional GMUX PCI readiness callback out of ordinary AMDGPU PX and nouveau PM domains. It corrects the switcheroo-wide callback behavior discovered during the complete-tree audit.
15. `0015-amdgpu-gmux-postclose-resume-failure.patch` uses a balanced PM reference during DRM file close and suppresses UVD/VCE close jobs when GMUX resume failed and register readiness is unavailable. It still clears per-file software handles and preserves the non-GMUX path.
16. `0016-amdgpu-gmux-postclose-access-test.patch` tests the helper that gates those close jobs. It does not invoke the complete DRM postclose callback or qualify hardware behavior.

Arch's three downstream patches are retrieved unchanged from packaging commit `94fc7f3e6f8cd776601103fbf2e679bb5882c30f` and retain their original text and hashes.

17. `0017-amdgpu-gmux-suspend-rollback-error.patch` keeps a failed PCI transition/rollback from being reported as a successful suspend.
18. `0018-amdgpu-gmux-open-file-cleanup-gate.patch` retains PM references over DRM file lifetime and prevents ordinary PM from racing close cleanup; this is intentionally conservative and currently prevents practical idle power-off with persistent desktop DRM fds.
19. `0019-amdgpu-gmux-internal-client-suspend-gate.patch` includes internal DRM clients in the fail-closed suspend gate; the configured fbdev client may keep it busy for the whole boot.
20. `0020-amdgpu-gmux-system-sleep-client-gate.patch` rejects system sleep while GMUX-managed client lifetimes remain active.
21. `0021-fbcon-select-registered-handoff.patch` adds a generic fbcon handoff from an unmapped unregistering framebuffer to another registered framebuffer; the qualified boot workaround remains until physical validation.
22. `0022-amdgpu-dm-guard-irq-on-gmux-loss.patch` gates selected DM IRQ set/ack/dispatch and queued low-priority callbacks after access loss.
23. `0023-amdgpu-skip-kms-shutdown-on-device-loss.patch` skips the top-level atomic KMS shutdown after hardware access is quarantined while retaining managed DRM cleanup.
24. `0024-amdgpu-gmux-release-remove-serialization.patch` serializes GMUX DRM closes and PCI removal across DRM unplug.
25. `0025-amdgpu-gmux-quiesce-irq-after-access-loss.patch` guards the top-level IH handler and deferred IH workers, then synchronizes/cancels them before IP teardown removes callbacks. It does not prove all DM/IP teardown callbacks hardware-safe.

26. `0026-amdgpu-gmux-skip-ip-ungate-after-access-loss.patch` skips IP clock/power-ungate callbacks on the GMUX no-access teardown path and drains IRQ/IH first. It closes only that ordering gap; other teardown callbacks and concurrent work still require review.

27. `0027-amdgpu-gmux-skip-irq-disable-callbacks-after-access-loss.patch` stops per-IP interrupt-disable callbacks when GMUX access is quarantined; it does not cover other hardware-facing teardown callbacks.

28. 0028-amdgpu-dm-guard-queued-work-after-gmux-loss.patch makes queued DC idle/vblank workers skip register-facing work after GMUX access loss while retaining stream/work cleanup. It does not serialize access loss against work already executing.

29. 0029-amdgpu-dm-guard-async-work-after-gmux-loss.patch gates queued VRR, DMUB, HPD RX and HDMI debounce workers after access loss while retaining their software cleanup; it does not serialize an in-flight worker.

30. 0030-amdgpu-dm-flush-pending-idle-work.patch disables and flushes the idle worker unconditionally after its producer queue is drained, preventing pending work from racing with work-state free.


35. `0035-amdgpu-gmux-clear-bus-master-on-resume-failure.patch` adds a checked quiesce step after PCI config restoration or `pci_enable_device()` fails during GMUX resume. `pci_enable_device()` decrements its enable count on failure but the pinned PCI core does not clear a Bus Master bit restored from saved configuration in that failure path. While the GPU is confirmed D0 and identity-checked, the AMDGPU callback clears and reads back the PCI Command Bus Master bit. If readback cannot confirm it is clear, the resume remains failed and hardware access remains quarantined. The added helper KUnit case covers callback order and cleanup failure; it does not execute PCI config I/O.
