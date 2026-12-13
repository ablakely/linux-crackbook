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
| Audio dependency | Existing PCI supplier/consumer link and active HDA/HDMI audio | No new device link added; source topology reviewed; audio playback and PM ordering untested |
| External display | Indexed GMUX source treats the fixed `external=0x03` route as Radeon routing and permits opt-in only with the explicit all-boot unplugged assertion; connected DRM connectors veto suspend | CrackBook's external route is Radeon and not switchable. Automatic hotplug wake is absent; HDMI versus Thunderbolt connector/audio behavior remains physically unmeasured |
| Remove, unbind, and system sleep | Resume-before-remove and suspended callback guards | Source review/compile only; physical cycles and injected teardown failures remain required |
| Failed runtime-resume DRM release/postclose | `.release` flushes/waits eviction fences and tears down userqueues before `postclose`; failed-resume `postclose` gates UVD/VCE close jobs but still performs CSA/seq64 unlink, scheduler/context teardown, VM fence waits, PRT/page-table release, and BO-list cleanup | Unresolved safety blocker; some paths can wait on hardware-dependent fences or issue GMC MMIO. No safe deferred cleanup or device-loss contract has been implemented |
| GMUX D3hot rollback failure | Patch 0017 source regression requires the callback to return the original PCI transition error with no-hardware-access quarantine retained | Static production-source regression only; callback execution and runtime PM state bookkeeping remain untested |

The GRUB generator regression suite covers argument newline/CR rejection, valid UUID path-traversal rejection, conflicting runtime PM flags, fixed boot overrides, and preservation of ordinary additive kernel arguments. The ACPI script regression suite checks missing inputs, malformed tables, PEG0 matching, and `_PR3` nameseg detection. These are tooling checks, not driver tests.

## Physical qualification gates (not performed)

Before any runtime PM activation, separately authorize installation and reboot, verify SSH recovery from another host, and preserve stock LTS plus revision-2 kernel, initramfs, and modules. First boot a software-qualified candidate with `amdgpu.gmux_runpm=0`; then verify the known-good Intel panel/console/rendering and Radeon PRIME path. Runtime PM remains blocked on source-level teardown correctness.

Only after disabled-mode success and read-only proof that all exact model/device/GMUX/routing guards pass may an explicitly authorized test use `amdgpu.gmux_runpm=1`. Do not force `amdgpu.runpm=1/2` or write runtime-control sysfs nodes. Observe the actual device power state independently from software acknowledgement; one GMUX completion is not proof PCI config or MMIO is ready.

Required physical sequence: controlled idle transition; live PCI identity/configuration and readiness; PRIME wake before first register access; repeated idle/wake; HDA and HDMI/DP audio; all Radeon-attached external outputs and hotplug; driver unbind/removal; system suspend/resume from both active and runtime-suspended states; battery consumption; thermal/fan and kernel error logs. Stop on any timeout, uncertain state, missing PCI function, restore failure, GPU reset, ring timeout, display loss, failed wake, or recovery/SSH loss. The current observed external route is on Radeon, so the source guard refuses runtime PM; no power-off is authorized or claimed.
