# MacBookPro11,5 Radeon runtime PM: source review and gates

This is source analysis and a development plan, not a hardware qualification. No Radeon suspend/power-off was attempted. Keep the successful `6.18.67-2-crackbook` hybrid graphics baseline intact.

## Observed state

The owner reports Intel `0000:00:02.0` on `power/control=auto` and active; Radeon `0000:01:00.0` on `power/control=on`, active, with zero runtime-suspended time; Radeon audio `0000:01:00.1` on `auto` and suspended. `amdgpu.runpm=-1`; AMDGPU logs “Runtime PM not available.” ATIF v1 is detected; ATPX is not. Switcheroo sees IGD active and both GPUs powered. GMUX is indexed v4.0.20. These readings do not prove what happens when Radeon rail power is removed.

## Exact 6.18.67 source behavior

The pinned `drivers/gpu/drm/amd/amdgpu/amdgpu_device.c` initializes `rpm_mode` to `AMDGPU_RUNPM_NONE`. With `runpm=-1`, it selects PX when AMDGPU detects ATPX, BOCO when the device has PCI ACPI `_PR3` (and PCIe hotplug support is configured), or BACO/BAMACO when the ASIC reports support and passthrough/ASIC restrictions permit it. Otherwise it logs “Runtime PM not available.”

The exact source maps `1002:6821` to `CHIP_VERDE`. Its `si_asic_supports_baco()` returns zero, so Verde has no BACO path here. The pinned x86_64 config has `CONFIG_HOTPLUG_PCI_PCIE=y`; with ATPX absent and BACO false, the automatic path therefore depends on `adev->has_pr3`. The strongest source-based explanation for the message is that ACPI `_PR3` was not detected. Confirm with read-only ACPI/driver diagnostics before treating that as a measured hardware fact. Gather the existing AMDGPU mode-detection lines, `lspci -vv -s 01:00.0`, parent bridge runtime-PM attributes, ACPI `_PR3` presence, and a debug build's read-only `has_pr3` result. Do not force `runpm=1/2` to discover capability.

Apple GMUX already registers a VGA switcheroo power-state callback. On indexed hardware it writes the discrete-power register in a two-step sequence for on/off and waits up to 200 ms for a GPE completion. In 6.18.67 a GPE timeout is only warned about and the callback still returns success. This behavior is not sufficient evidence that power state changed. A runtime-PM implementation must propagate timeout/failure, verify device presence/configuration after power-on, and define rollback if a sequence or verification step fails.

`vga_switcheroo_init_domain_pm_ops()` wraps the PCI bus runtime suspend/resume functions so the platform handler controls power after driver suspend and restores power before driver resume. The T2 proposal uses this for GMUX, registers AMDGPU as driver-power-controlled, and adds probe deferral to respect switcheroo prerequisites. PRIME-triggered opens/jobs should cause runtime resume through normal device/runtime-PM references, but this needs explicit end-to-end qualification with concurrent display, audio, and external-display use.

## November 14, 2026 proposal: useful architecture, not a drop-in patch

The preferred reference is `[PATCH v2 00/12] Fixes for apple-gmux and runtime support`, Message-ID `<20261114160731.3756-1-atharvatiwarilinuxdev@gmail.com>`, posted 2026-11-14. Its AMDGPU runtime patch introduces `AMDGPU_RUNPM_GMUX`, model detection, switcheroo domain PM, runtime suspend/resume changes, PCI state save/restore, and system-sleep flags. The series states testing on MacBookPro15,1/16,1/16,4. Its allowlist excludes MacBookPro11,5; it does not qualify this machine.

The proposal's separate patches address hazards that must be reviewed together with the runtime mode: guard register accesses while GMUX has removed GPU power; refuse DP AUX transactions for an inactive GMUX GPU; skip AC/DC notifications while suspended; and skip panel power-saving work when no panel exists. AMD Display Core's inactive eDP detection can probe an AUX path that the mux has routed away; retaining a fail-safe connected sink can keep the dGPU runtime-busy. The proposal marks relevant eDP disconnected before DC creation and skips initial inactive-link detection. CrackBook's current qualified desktop is Intel-driven, but Radeon PRIME and any external display attached through Radeon still need wake and hotplug behavior.

The series also contains changes specifically for T2 MMIO GMUX (MMIO power, interface, interrupts, EFI switch-state writes, and FSS handling), plus PCI root-port quirks. These are not prerequisites to copy blindly for this pre-T2 indexed GMUX. Review every patch dependency against `apple-gmux.c` indexed callbacks, register semantics, power completion, and the actual PCI topology. In particular, the indexed power path is not the T2 MMIO implementation.

### MacBookPro11,5 compatibility questions

- **GPU generation:** Radeon R9 M370X is Southern Islands / Verde-family hardware. Verify what `amdgpu_asic_supports_baco()` returns for PCI `1002:6821` in the exact kernel; do not assume modern ASIC BACO support. T2 runtime mode was needed precisely because normal ATPX/`_PR3`/BACO detection was insufficient on its tested machines.
- **Panel routing:** This machine's internal Retina panel is now qualified on Intel eDP. The AMDGPU link was previously observed at four lanes/HBR2. Determine which external connectors and panel AUX paths remain physically routed to Radeon under GMUX switching. Avoid forcing inactive eDP detection or panel operations while its AUX path is inaccessible.
- **Power sequencing and PCI state:** GMUX must sequence the rails; PCI D3 state alone is not a substitute. Confirm save/restore ordering, bridge/root-port behavior, config-space validity after power-on, BAR and bus mastering restoration, and error recovery before allowing a runtime transition.
- **Audio function:** `01:00.1` is a separate HDA PCI function and is currently runtime-suspended, which is helpful but not sufficient. Establish a device link or equivalent parent dependency so audio cannot be used while the GPU is off and so wake powers the GMUX/device before HDA register access. Test audio playback, HDMI/DP audio and stream teardown before testing GPU idle. Ensure audio's runtime state cannot falsely permit power-off while another function is busy.
- **PRIME and switcheroo:** Validate that an explicit `DRI_PRIME=pci-0000_01_00_0` client resumes the card before any MMIO, prevents suspend while buffers/fences/display leases are active, and returns it to idle after close. Hotplug and switcheroo clients must not access powered-off registers.
- **Default safety:** Any new mode must be opt-in and exact-model + exact GPU + indexed-GMUX guarded. Missing option or false must preserve today's always-on Radeon behavior. No generic DMI allowlist expansion.

## Framebuffer handoff review

The owner-qualified `initcall_blacklist=sysfb_init` workaround prevents firmware sysfb/simpledrm from registering the initial framebuffer, allowing i915 to claim fb0. In the pinned source, `fbcon_fb_unregistered()` maps consoles away from the removed fb to the first remaining registered framebuffer, but the observed failure indicates timing/registration state in this system does not result in the desired i915 console binding. The least invasive path remains the per-entry workaround while collecting complete ordered logs from a normal boot.

An upstream fix should be generic fbcon takeover/rebind behavior when a primary framebuffer disappears and a usable registered framebuffer remains, with locking and deferred-takeover semantics respected. Before proposing code, reproduce from logs and a minimal test setup, then compare fbcon registration/unregistration order and `con2fb_map` transitions. Avoid a MacBook DMI quirk in sysfb unless source evidence proves the firmware framebuffer's association is wrong. The boot generator does not modify GRUB files; it prints two additive entries and applies the workaround only to the Intel entry.

## Staged plan and hard gates

1. **Read-only baseline:** capture the diagnostic data above, PCI hierarchy, complete boot logs, switcheroo and runtime-PM sysfs states, `lspci -vv` for both graphics functions and audio, and device-link topology. No writes to runtime controls.
2. **Source prototype:** separate reviewable patches for opt-in model/device/indexed-GMUX detection; runtime-PM mode and switcheroo domain; suspend/resume sequencing and PCI restore; guarded register/AUX accesses; inactive eDP handling; audio dependency. Add host-side static/model matrix tests. Keep mode disabled unless an explicit module parameter is enabled.
3. **Build/package only:** compile/package on THICCpad, compare patched files to cumulative source tree, check default-disabled parameters, module symbols/log strings and package isolation. Do not install during this stage.
4. **Manual installation and recovery qualification:** separately authorized operation only; preserve revision-2 and stock LTS entries and initramfs, qualify independent SSH recovery and one-time Radeon/Intel boots first.
5. **Hardware runtime-PM gates:** only after explicit authorization, start with idle observation and a user-visible reversible PRIME wake test. Then test repeated idle suspend/wake, display hotplug, GPU audio, system suspend/resume, PCI config restoration, thermal/fan behavior, and logs. At every stage Radeon must remain recoverable through known-good boot. Stop on any timeout, config-space mismatch, GPU reset, display loss, or failed wake. No runtime power-off is authorized in this development batch.

## Reference provenance

The series posting is pinned by its Message-ID and date, not a Git commit (the posting is an email patch series). The complete lore thread archive, including replies, was fetched to an ignored review cache and SHA-256 recorded in `upstream-references.md`. It contains discussion identifying edge cases in the proposed MMIO power path: HDAU may be absent/unbound, GPU PCI state save is coupled to HDAU lookup in one path, and a failed restore can leave state inconsistent for the next power-down. This reinforces that audio is a dependency to model explicitly, not an assumption that the GPU function alone is safe to power gate. Do not import it without reviewing the complete thread, recording per-message hashes, retaining all author/sign-off/license lines, and resolving review concerns.
