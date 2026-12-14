# CrackBook AMD external display wake failure

This is an independent display investigation. It does not change the known-good revision-2 hybrid kernel or the experimental runtime-PM work.

## Owner-reported physical result

- **Steady state: PASS.** On `6.18.67-2-crackbook`, the Intel GPU drives the internal 2880x1800 Retina panel while a Dell 1920x1080/60 Hz HDMI monitor connected to the Radeon works through the owner's Reverse PRIME setup.
- **Signal integrity: intermittent symptom.** The owner later observed red pixels against dark terminal backgrounds on this monitor. Moving the HDMI cable immediately eliminated them, and the owner intends to replace the cable. A marginal cable or connector is plausible but unconfirmed. This does not establish a cause for the DPMS wake freeze or `DC_FAIL_DP_LINK_BANDWIDTH`; keep those investigations independent. Reverse PRIME scaling/cropping is also unresolved.
- **Display sleep/wake: FAIL.** After display sleep and wake, the desktop froze while the pointer remained movable. VT switching still worked. Restarting Xorg restored the desktop without rebooting.
- At 04:22:41 on 2026-12-13, AMDGPU repeatedly printed `Adding stream ... to context failed with err 28!`.
- After restarting Xorg and manually restoring HDMI, a later DRM snapshot showed Intel `card0` pipe A / eDP-1 scanning out the Retina panel at 2880x1800 / 337750 kHz, with a 2880x2880 primary framebuffer and source offset `0x1080`. Radeon `card1` CRTC 0 / HDMI-A-3 scanned out 1920x1080/60 at 148500 kHz with a 1920x1080 XR24 linear framebuffer. Radeon eDP-2 reported connected but had no CRTC; the other Radeon CRTCs were disabled. Radeon runtime status was `active`. This confirms simultaneous Intel/Radeon ownership after recovery; it does not reveal the DRM atomic state or connector mode-validation candidate that failed before Xorg restart.
- DPMS is currently temporarily disabled by the owner as a workaround. This is not a driver fix or a new qualification result.
- Do not request another disruptive display sleep/wake reproduction until the replacement cable is available and the owner separately authorizes it.
- The supplied `pci-evidence.log` identifies kernel `6.18.67-2-crackbook` and records the boot command line. It has `apple_gmux.force_igd=1` and the qualified graphics parameters, and contains neither `amdgpu.gmux_runpm=1` nor `amdgpu.runpm=1`. This establishes that the captured boot was not opted into this project's GMUX runtime-PM mode; the owner also reports that runtime PM was not active at the failure.
- No system suspend, GPU reset, or kernel panic was evident in the owner's filtered logs. This is limited to the supplied observation and logs.

## Exact-source status decoding

The selected kernel source is Linux stable tag `v6.18.67`, commit `18432203ad73e7a43af5a25973d8c8f0746a8121`, from the archive recorded in `docs/source-manifest.sha256` (SHA-256 `5101aecb9198c8153f6915b5f5186333b8e5f01b7f19ae465f39c14dc3a0a54c`). The Arch package base is pinned in `PKGBUILD` and `docs/upstream-references.md`.

In that source, `drivers/gpu/drm/amd/display/dc/inc/core_status.h` assigns `DC_FAIL_DP_LINK_BANDWIDTH = 28`. `dc_status_to_str()` in `dc/core/dc_debug.c` renders it as “Insufficient DP link bandwidth.” It is an AMD Display Core enum, **not errno 28 (`ENOSPC`)**.

The warning originates in `dc_state_add_stream()`: it retains the stream, increments `stream_count`, then asks `resource_add_otg_master_for_stream_output()` to allocate the stream's display resources. That reaches `resource_map_pool_resources()`. For DP/eDP or virtual streams, the allocator calls `dp_decide_link_settings()`; the shared `link_decide_link_settings()` selects DP, eDP, MST, or virtual settings and the allocator returns `DC_FAIL_DP_LINK_BANDWIDTH` when that decision reports failure. For eDP, link settings depend on its verified link capability and, under ILR optimization, the supported link-rate/capacity search. Thus the warning reports failed DC stream/resource allocation while constructing a candidate DC state, not necessarily a measured physical bandwidth shortfall. That state can be created for a DRM atomic check/commit or as a temporary mode-only validation state; the warning does not identify which caller triggered it or prove physical link training failed.

On this source path a normal HDMI/TMDS stream does not enter the DP-link-settings conditional. Therefore the Dell HDMI stream alone is not enough to explain status 28. A DP/eDP or virtual stream in a candidate DC state is implicated, but the state may be a temporary mode-validation state rather than the wake transaction's atomic state. Whether the Radeon eDP connector was probed or included in the wake transition is **not established** by the supplied PCI log or pointer-only warning.

AMDGPU maps PCI `1002:6821` to `CHIP_VERDE`; the Display Core source maps Southern Islands Verde family IDs to DCE 6.x (revision-dependent), not a modern DCE 10/11 engine. The DP link settings decision is nevertheless in the shared resource-allocation path. HDMI operating at steady state and a DP candidate stream failing state validation can coexist.

## Initial hypotheses to discriminate

1. Connector mode validation probes an inactive Radeon eDP/DP output during wake, or a wake-time DRM atomic state includes a stale/reattached stream; link-setting selection then fails because the route or sink/link state is unavailable.
2. The active external monitor uses HDMI, but a separate DP/eDP stream is re-added during the display wake transaction.
3. Reverse PRIME's Xorg provider/output configuration issues a multi-CRTC atomic update whose candidate state differs from steady-state scanout.
4. An independent AMDGPU DCE/DPMS wake defect causes failed atomic checks or leaves Xorg's commit state inconsistent. A single `dc_state_add_stream` warning does not establish that it caused the desktop freeze.

The warning includes only a stream pointer and status. Current logs do not identify connector, signal type, sink, requested mode, or chosen DP link settings.

### Diagnostic instrumentation prepared for pkgrel 25

Patch 0036 adds context to the existing failed stream-allocation warning: signal enum, DC link index (or `-1` if absent), candidate active dimensions, and pixel clock in kHz. AMDGPU DM's failed candidate log now includes the DRM connector name, signal, link index, mode, encoding, bpc, and DC status. When `amdgpu_dm_connector_mode_valid()` rejects a mode, a separate debug message names the mode-validation caller and connector. This helps distinguish a connector probe from the atomic CRTC stream-construction path; atomic failures continue to have the existing `dm_update_crtc_state` failure diagnostic.

The new DRM debug messages use `drm_dbg_kms()` and therefore require the relevant DRM debug category/dynamic-debug setting to be enabled. The low-level DC warning remains a warning and adds only software stream metadata; it performs no new link, AUX, or MMIO access. The instrumentation is diagnostic only: it does not correct status 28, establish the cause of the desktop freeze, or qualify a future wake attempt. The patch applies after the current series and both changed production objects compile in the retained configured tree. No full pkgrel-25 kernel build/package or physical reproduction has occurred.

### Connected Radeon eDP with no assigned CRTC

The pinned AMDGPU DM source shows two routes to this same warning:

1. A real atomic modeset can add a stream from `dm_update_crtc_state()` for a CRTC's newly attached connector. `amdgpu_dm_find_first_crtc_matching_connector()` selects connectors whose **new atomic connector state** points at that CRTC. A connector merely marked connected with `crtc == NULL` is not selected as that CRTC's scanout stream in this path.
2. Independently, `amdgpu_dm_connector_mode_valid()` validates modes while enumerating/probing a connector, even when it has no CRTC. It calls `create_validate_stream_for_sink()` then `dm_validate_stream_and_context()`, which constructs a temporary DC state and calls `dc_state_add_stream()`. Therefore Radeon eDP-2 being connected but inactive does **not** rule it out: mode probing for its EDID modes can reach the exact warning without assigning eDP to a display pipe.

`dc_is_dp_signal()` explicitly includes `SIGNAL_TYPE_EDP`. This makes Radeon eDP-2 a plausible source for status 28 if its stream's EDID/mode/link capabilities cannot yield link settings. That remains a hypothesis: the supplied warning has no connector attribution, and the later post-restart snapshot cannot identify which path ran at 04:22:41. A DPMS wake may also trigger connector mode validation, atomic state restoration, or both. Reverse PRIME/HDMI restoration could trigger the timing and expose the eDP probe failure without the HDMI TMDS stream itself being bandwidth-infeasible.

The mode-validation path retries stream validation at lower requested bits per component before returning a rejected mode. Each failed try can call `dc_state_add_stream()` and print the same warning. Repeated identical warnings are therefore compatible with several eDP mode/BPC probes; they do not alone imply repeated physical wake/link-training attempts. If mode validation caused the warning, `create_validate_stream_for_sink()` also emits a `DRM_DEBUG_KMS` “Pruned mode … Insufficient DP link bandwidth” message, which may not be present at the current DRM debug level. Conversely, if an atomic HDMI-only stream was the sole stream added, its TMDS signal would not take this DP/eDP link-settings failure branch. The failed pre-restart atomic state and log level are unavailable, so neither case is established.

The exact source review does not establish that the inactive Radeon eDP connector was added to the display-wake atomic state. It establishes a narrower possibility: its `mode_valid` probe can build a temporary DC state and emit the same warning while eDP remains unassigned to a CRTC. Separately, `dm_update_crtc_state()` constructs streams for connectors selected by their new atomic CRTC assignment, so the later snapshot with eDP-2 unassigned is consistent with eDP being absent from active scanout. The snapshot was taken only after Xorg restart and manual HDMI restoration, however, so it cannot reconstruct the earlier failed state. The exact source review therefore does not support globally disabling Radeon eDP; that connector is needed in Radeon-routed recovery configurations. Any future fix should first identify the caller and stream, distinguishing mode-probe warnings from failed atomic checks/commits and Reverse PRIME restoration. Useful instrumentation would include the caller, connector name, `stream->signal`, sink/link identity and mode when reporting a failed DC state add; it must avoid additional powered-off AUX/MMIO access if runtime PM is ever active.

The owner's current dual-monitor DRM snapshot is consistent with HDMI active and eDP unassigned after recovery. It is not sufficient to conclude the eDP connector is erroneously part of the **active atomic display state**. The source does show that it can still be independently included in **connector mode validation**.

## Source review and upstream leads

Reviewed call sites in the pinned tree:

- `dc_state_add_stream()` in `dc/core/dc_state.c`.
- `resource_map_pool_resources()` and `dp_decide_link_settings()` in `dc/core/dc_resource.c`.
- AMDGPU DM atomic validation and stream construction in `amdgpu_dm/amdgpu_dm.c`.
- DCE resource implementations and `dc_status_to_str()`.

The relevant upstream review search found generic AMDGPU Display Core work, but no verified fix matching this MacBookPro11,5/Verde/Reverse PRIME wake symptom. A separate 2026 AMD-GFX thread reports a Tonga HDMI display reinitialization failure on DPMS/suspend wake under X11, with a connected phantom DVI connector and workarounds disabling that output or DPMS. The reporter's later analysis points to connector/CRTC state reconstruction; the thread does not establish an applicable kernel fix. It is unusually relevant as a symptom/topology analogy, but has a different ASIC, kernel range, and logged failure. See the [March 30 AMD-GFX follow-up](https://www.mail-archive.com/dri-devel%40lists.freedesktop.org/msg597905.html). The linked [freedesktop issue 5123](https://gitlab.freedesktop.org/drm/amd/-/work_items/5123) is access-restricted from this research environment, so its current maintainer status could not be verified. Any patch candidate must be traced to an immutable upstream commit and tested against this exact 6.18.67 source before inclusion.

## Next useful evidence

On the known-good revision-2 setup only, capture diagnostics immediately before the display sleep/wake attempt and again after a failure, before restarting Xorg:

```sh
scripts/collect-display-wake-diagnostics.sh before
# Reproduce display sleep/wake. If the desktop freezes, collect from its VT
# or an existing SSH session before restarting Xorg:
scripts/collect-display-wake-diagnostics.sh failed
```

The helper saves the command line, PCI IDs and runtime status, switcheroo state, connector status/enabled/DPMS/modes, any readable DRM atomic state, ten minutes of journals, Xorg logs, and bounded `xrandr` provider/query output. It does not change kernel parameters, PCI power settings, connector state, DPMS, or GMUX; all writes go to the selected capture directory. Run it from the active Xorg session to get `xrandr` data. Also record whether HDMI audio is active, monitor input/power state, exact sleep/wake times, and whether the internal panel alone reproduces the error. If DRM debug state is already enabled, preserve it; do not add another `drm.debug` boot override before saving logs and reviewing noise/overhead.

## Status

Steady-state dual-monitor output is owner-confirmed PASS. Display sleep/wake is owner-confirmed FAIL. No fix has been implemented or qualified. Keep revision 2 as the existing hybrid baseline; do not treat this evidence as runtime-PM qualification.
