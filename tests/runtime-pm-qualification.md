# Runtime PM regression and hardware qualification matrix

The current patch series is an experimental, default-disabled kernel implementation. The KUnit suite exercises shared GMUX transaction-policy and PCI-resume-order helpers; it does not call the complete indexed GMUX driver, VGA switcheroo PM domain, AMDGPU runtime callbacks, HDA, PRIME, or hardware. Successful KUnit/build/package results are not runtime PM qualification.

## Software regressions in this candidate

| Test | Coverage | Current result / limit |
| --- | --- | --- |
| Exact identity helpers | DMI vendor/product/board and Intel/Radeon BDF, vendor, device, subsystem, class | KUnit checks matching and mismatches; does not probe live PCI devices |
| Runtime eligibility helper | Indexed type, GPE, GMUX 4.0.20, force_igd, default IGD, internal and external routes | KUnit tests policy helper; live GMUX route reads are compiled but not exercised in a mock driver |
| Disabled default | `amdgpu.gmux_runpm` default false; normal `amdgpu.runpm=-1` path | Source/config/module parameter checks; requires baseline boot to demonstrate runtime behavior |
| Conflicting arguments | Reject `amdgpu.runpm` overrides when GMUX PM is requested | Source review and GRUB generator regression; no module load test yet |
| Transaction failures | Indexed clear/read/write failures, partial command, timeout, signal interruption, GPE ack, unknown state, ON recovery success/failure | KUnit exercises shared policy callbacks; does not simulate real indexed I/O or ACPI GPE timing |
| PCI resume ordering | D0, live identity, config restore, enable, bus master; stop on errors | KUnit verifies helper call order; no real bridge/config restore validation |
| Powered-off access | `no_hw_access`, AMDGPU AUX/display/background work and switcheroo resume | Static review/compiled code only; no runtime fault-injection harness for all AMDGPU call sites |
| Usage accounting / PRIME | Runtime references, render-node opens/jobs/fences and wake-before-access | Not exercised by current KUnit tests; requires DRM runtime integration tests and physical PRIME qualification |
| Audio dependency | Existing PCI supplier/consumer link and active HDA/HDMI audio | No new device link added. `test-gpu-hda-runtime-link.sh` statically checks the exact PCI fixup, PM-core supplier ordering, GMUX HDA client detection, HDA suspend/resume MMIO callbacks, and switcheroo runtime-PM path; audio playback and physical PM transitions remain untested |
| External display | Indexed GMUX source treats the fixed `external=0x03` route as Radeon routing and permits opt-in only with the explicit all-boot unplugged assertion; connected DRM connectors veto suspend | CrackBook's external route is Radeon and not switchable. Automatic hotplug wake is absent; HDMI versus Thunderbolt connector/audio behavior remains physically unmeasured |
| Remove, unbind, and system sleep | Resume-before-remove and suspended callback guards | Source review/compile only; physical cycles and injected teardown failures remain required |
| DRM open/close versus ordinary runtime suspend | Patch 0018 keeps a runtime-PM usage reference for each successful GMUX-mode DRM file from open initialization through DRM core release and AMDGPU postclose; suspend also checks the file list under its mutex | Static production-source regression plus helper KUnit coverage; callback and usage-count behavior are not executed. Forced remove, system sleep, and device-loss teardown remain unresolved |
| DRM internal clients | Patch 0019 also refuses runtime suspend while `filelist_internal` is nonempty, covering the DRM fbdev/client lifetime that bypasses AMDGPU's userspace open callback | Static source regression under `filelist_mutex`; no execution of fbdev client operations. If AMDGPU advertises connectors, its fbdev internal client may remain for the registered device lifetime and therefore prevent runtime suspend entirely; confirm the live list and connector topology before interpreting eligibility logs |
| System sleep with GMUX mode enabled | Patches 0018/0020 track open/in-progress GMUX client lifetimes and check them in `prepare`, `suspend`, `freeze`, and `poweroff` callbacks | Static callback-wiring regression only; actual system-sleep PM-core ordering, late-open exclusion, and veto behavior require kernel integration and physical qualification |
| Failed-resume DRM teardown outside ordinary runtime PM | Patch 0024 keeps closes already inside `drm_dev_enter()` covered by unplug synchronization; closes that start after unplug wait until KMS/IP and PCI teardown completes, then run postclose with hardware quarantined | Static production-source regression and focused `amdgpu_device.o`/`amdgpu_drv.o` compile only. No callback/concurrency/fence execution. Remaining DC work and post-fini_hw VM/BO software lifetime semantics are unqualified |
| GMUX D3hot rollback failure | Patch 0017 source regression requires the callback to return the original PCI transition error with no-hardware-access quarantine retained | Static production-source regression only; callback execution and runtime PM state bookkeeping remain untested |

The GRUB generator regression suite covers argument newline/CR rejection, valid UUID path-traversal rejection, conflicting runtime PM flags, fixed boot overrides, and preservation of ordinary additive kernel arguments. The ACPI script regression suite checks missing inputs, malformed tables, PEG0 matching, and `_PR3` nameseg detection. These are tooling checks, not driver tests.

## Runtime-PM evidence classification

| Production path | Direct production-path test | Helper/synthetic test | Static review/check | Physical qualification |
| --- | --- | --- | --- | --- |
| Indexed GMUX read/write, GPE completion, timeout and rollback | None | KUnit helper tests only | Source and patch review; cumulative patch tests | Not tested |
| Exact model/board/PCI/GMUX eligibility | None against live devices | KUnit policy helper and numeric identity fixtures | Static guard scripts | Not tested with runtime PM |
| VGA switcheroo GMUX PM domain and callbacks | None | None | `test-switcheroo-gmux-domain.sh` checks callback wiring, error returns, and route/power rollback order | Not tested |
| AMDGPU runtime suspend/resume and no-MMIO-before-restore | None | Shared access/ordering helper KUnit only | Static callback audit; focused `amdgpu_drv.o` compile | Not tested |
| PCI D0/config/BAR/command/bus-master restore and PM error bookkeeping | None | KUnit checks helper ordering | Source audit; no injected PCI callback failure | Not tested |
| DRM user-file open, ioctl, release, postclose, VM/CSA/seq64 cleanup | None | None | `test-gmux-open-file-gate.sh`; failed-resume source audit | Runtime PM and forced removal not tested |
| DRM internal/fbdev client suspend exclusion | None | None | `test-gmux-internal-client-gate.sh` | Not tested; persistent client may prevent suspend |
| AMDGPU system suspend/freeze/poweroff and late-open veto | None | None | `test-gmux-system-sleep-gate.sh` | Not tested |
| Failed resume/removal, unplugged fence completion and Verde MMIO guard | None | None | `test-gmux-remove-device-loss.sh`; patch 0024 close/remove ordering review | Static assertions and focused objects pass. Close/remove ordering is now serialized in source; callback execution, post-fini_hw cleanup semantics, pending DC work, and physical behavior remain unqualified |
| HDA supplier/consumer and HDMI/DP audio | None | None | `test-gpu-hda-runtime-link.sh` checks PCI fixup, PM-core callback wiring, HDA runtime callbacks and switcheroo path; owner evidence confirms GPU supplier/audio consumer device link | Ordinary audio PM observed; active HDMI/DP audio and audio while GMUX runtime suspended not tested |
| PRIME renderer wake and context release | None | None | Mesa/DRM lifetime review | Revision-2 PRIME works with Radeon active; PRIME wake from suspended state not tested |
| External connector, HPD/AUX and wake | None | None | Indexed GPE and fixed-route source review | Revision-2 HDMI output steady-state works; runtime-suspended hotplug not tested |
| System sleep with Radeon active/runtime-suspended | None | None | PM callback audit | Not tested in experimental mode |

“Static review/check” includes source substring/wiring regressions and is not execution of the listed production callbacks. The QEMU KUnit suite executes only the shared helper code; it does not promote those callback rows to directly tested. Physical revision-2 display and PRIME results are recorded separately and do not qualify runtime PM.

The current source policy is also expected to remain runtime-busy on the observed desktop: the Radeon eDP connector reports connected and AMDGPU's default `runpm=-1` path vetoes any connected connector; the GMUX path intentionally requires `runpm` to remain at its default. The configured AMDGPU fbdev DRM client is created whenever the connector list is nonempty and is included in the internal-client veto. Successful userspace DRM opens additionally retain a runtime-PM reference for their entire file lifetime. These three independent guards prevent practical idle suspend with the observed connected eDP/Xorg topology. They are retained as safety policy until a reviewed idle-client, mmap/VRAM, fbdev, and close-time PM design exists; the opt-in currently demonstrates guarded eligibility, not useful automatic idle power-off.

## Independent Radeon display sleep/wake issue (not runtime PM)

| Evidence/check | Coverage | Result / limit |
| --- | --- | --- |
| `test-amd-dc-status-mapping.sh` against the pinned cumulative 6.18.67 source | DC enum 28/name; DP versus HDMI signal branch; `mode_valid` temporary-state path; atomic `dm_update_crtc_state()` connector-to-CRTC selection and stream addition | PASS as source regression. Confirms both possible construction paths in source; does not identify which ran on CrackBook or reproduce wake behavior |
| Owner DRM snapshot after Xorg restart | Intel eDP-1 scanout: 2880x1800, 337750 kHz, 2880x2880 primary framebuffer at source offset `0x1080`; Radeon HDMI-A-3 scanout: 1920x1080/60, 148500 kHz, XR24 linear; Radeon eDP-2 connected but unassigned | Owner-confirmed recovered steady-state PASS. It is not the failed pre-restart atomic/mode-validation candidate snapshot |
| Owner display sleep/wake | Desktop freezes after wake; pointer and VTs remain responsive; restarting Xorg recovers | Owner-confirmed FAIL. The exact triggering commit/path remains unknown |

This issue occurred on revision 2 without experimental GMUX runtime-PM arguments. The same `dc_state_add_stream` warning can arise from connector `mode_valid` probing, which constructs a temporary DC state. The connected, unassigned Radeon eDP-2 is therefore a plausible probe candidate even though it had no active CRTC in the later recovered state. This does not prove it caused the freeze or was in the failed wake atomic state; Reverse PRIME/HDMI state restoration remains another possibility. Do not disable eDP globally; Radeon-routed recovery needs it. Keep this investigation separate from runtime-PM qualification and see `docs/display-wake-failure.md`.

## Physical qualification gates (not performed)

Before any runtime PM activation, separately authorize installation and reboot, verify SSH recovery from another host, and preserve stock LTS plus revision-2 kernel, initramfs, and modules. First boot a software-qualified candidate with `amdgpu.gmux_runpm=0`; then verify the known-good Intel panel/console/rendering and Radeon PRIME path. Runtime PM remains blocked on source-level teardown correctness.

Only after disabled-mode success and read-only proof that all exact model/device/GMUX/routing guards pass may an explicitly authorized test use `amdgpu.gmux_runpm=1`. Do not force `amdgpu.runpm=1/2` or write runtime-control sysfs nodes. Observe the actual device power state independently from software acknowledgement; one GMUX completion is not proof PCI config or MMIO is ready.

Required physical sequence: controlled idle transition; live PCI identity/configuration and readiness; PRIME wake before first register access; repeated idle/wake; HDA and HDMI/DP audio; all Radeon-attached external outputs and hotplug; driver unbind/removal; system suspend/resume from both active and runtime-suspended states; battery consumption; thermal/fan and kernel error logs. Stop on any timeout, uncertain state, missing PCI function, restore failure, GPU reset, ring timeout, display loss, failed wake, or recovery/SSH loss. The current observed external route is on Radeon, so the source guard refuses runtime PM; no power-off is authorized or claimed.
