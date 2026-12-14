# Upstream references and provenance

## Verified kernel and Arch inputs

- Arch packaging repository: `https://gitlab.archlinux.org/archlinux/packaging/packages/linux-lts.git`
- Package tag `6.18.67-1` resolves to commit `94fc7f3e6f8cd776601103fbf2e679bb5882c30f`.
- Linux stable tag `v6.18.67` resolves to commit `18432203ad73e7a43af5a25973d8c8f0746a8121` (annotated tag object `3d3634ad614a2264fa413e9b361fc997164a3a19`). Kernel.org archive `linux-6.18.67.tar.xz` matches the Arch PKGBUILD SHA-256: `5101aecb9198c8153f6915b5f5186333b8e5f01b7f19ae465f39c14dc3a0a54c`.
- The package PKGBUILD, x86_64 config, and Arch downstream patch hashes are in `source-manifest.sha256`. All three Arch patches are retained unchanged and applied before project patches.

## DDI A four-lane fix

Proposal: https://lists.openwall.net/linux-kernel/2026/09/17/2543

Review: https://lists.openwall.net/linux-kernel/2026/10/30/847

The exact stable source was inspected at `drivers/gpu/drm/i915/display/intel_ddi.c` and `intel_quirks.c`. `intel_ddi_a_force_4_lanes()` existed for Broxton/Gemini Lake but no Apple MacBookPro11,5 DMI quirk existed. The local change follows the proposal's narrow exact DMI match and uses the existing lane override path. Attribution and review provenance are recorded in `patches/README.md`; no claim of hardware qualification is made for this local backport.

## Early GMUX selection reference

T2 Linux patch: https://github.com/t2linux/linux-t2-patches/blob/210dd28b751eb389c55e25689aa042d3b6d992f9/2009-apple-gmux-allow-switching-to-igpu-at-probe.patch

Repository commit: `210dd28b751eb389c55e25689aa042d3b6d992f9`; patch SHA-256: `39ccdf7184af930da5059433663095e0b1d27ba0a7689d49f060648046e23979`.

The referenced T2 patch changes four areas: AMDGPU probe deferral, VGA switcheroo probe deferral, exporting `vga_set_default_device()`, and GMUX selection. This project only adapted the module parameter/routing idea and needed VGA arbiter symbol export. It does not adopt the broad probe-deferral edits. The pre-T2 Retina hardware uses indexed I/O (`GMUX_PORT_READ`, `GMUX_PORT_WRITE`, `GMUX_PORT_VALUE`) serialized by `index_lock`; T2 uses MMIO, so the local code goes through the existing GMUX read/write callbacks and is restricted to indexed devices.

The local change requires exact DMI `Apple Inc.` / `MacBookPro11,5` and exact PCI domain/bus/devfn and vendor/device checks for Intel `8086:0d26` at `0000:00:02.0` and AMD `1002:6821` at `0000:01:00.0`. It leaves behavior untouched unless `force_igd` is true. It routes display/DDC and updates VGA default ownership. Probe ordering still depends on loading GMUX before display drivers in the initramfs. Changing the route alone may not make AUX work because panel power sequencing and firmware eDP initialization can also be required.

Other references: https://github.com/bbatchelder/macbookpro11-5-intel-efi and https://www.kernel.org/doc/html/latest/gpu/vga-switcheroo.html . EFI material is reference only; this project makes no EFI or firmware changes.

## Apple GMUX runtime PM proposal (November 2026)

- Series cover: [LKML message](https://lkml.iu.edu/2611.1/22164.html), Message-ID `<20261114160731.3756-1-atharvatiwarilinuxdev@gmail.com>`.
- Complete thread, including all 12 patches and review replies: [lore thread archive](https://lore-kernel.gnuweeb.org/dri-devel/20261114160731.3756-1-atharvatiwarilinuxdev@gmail.com/T/).
- Runtime architecture patch: [08/12](https://lists.openwall.net/linux-kernel/2026/11/14/1324), Message-ID `<20261114160731.3756-9-atharvatiwarilinuxdev@gmail.com>`.
- Related safety patches: 09/12 guards register accesses while GMUX power is off; 10/12 refuses inactive DP AUX; 11/12 suppresses AC/DC notifications while suspended; 12/12 skips panel power savings without a panel. They are in the complete thread.
- Direct messages: [09/12](https://lore-kernel.gnuweeb.org/dri-devel/20261114160731.3756-10-atharvatiwarilinuxdev@gmail.com/), [10/12](https://lore-kernel.gnuweeb.org/dri-devel/20261114160731.3756-11-atharvatiwarilinuxdev@gmail.com/), [11/12](https://lore-kernel.gnuweeb.org/dri-devel/20261114160731.3756-12-atharvatiwarilinuxdev@gmail.com/), [12/12](https://lore-kernel.gnuweeb.org/dri-devel/20261114160731.3756-13-atharvatiwarilinuxdev@gmail.com/). The patches credit Andre Eikmeyer and Atharva Tiwari; see the original Signed-off-by lines in the pinned thread archive.
- Thread archive SHA-256: `7dc54a3f523c2670245ea369fa97e0ea77245f8cb97dc7612f05c1a2d641134c` (217,696 bytes, fetched 2026-12-12). Cover message raw SHA-256: `bdaf420887579eebaff81d443a974147ccd79d6dcbfb75547c4b2fd7f5fa8f19` (9,815 bytes). Copies remain only in ignored `build/phase3-source-review/`, not repository history.
- The series is an email proposal, not a Git commit. It targets/tested T2 MacBookPro15,1/15,3/16,1/16,4 and excludes MacBookPro11,5. The thread includes review replies raising MMIO path failure/state-save concerns, including coupling GPU PCI state save to HDAU lookup. Treat the series as architectural reference, not a qualified patch stack; inspect the complete thread before any adaptation and preserve all original attribution/sign-offs/license notices.
- Exact Linux 6.18.67 source review identifies CrackBook PCI `1002:6821` as `CHIP_VERDE`; `si_asic_supports_baco()` returns 0. The Arch config enables PCIe hotplug. Owner-supplied DSDT/SSDT capture now confirms no `_PR3` nameseg in the supplied namespace at `PEG0`; the Linux 6.18.67 helper therefore derives `has_pr3=false`. The raw table hashes and disassembly procedure are recorded in `runtime-pm-evidence.sha256` and `runtime-pm-analysis.md`.
- Local patch 0008 adapts selected register/AUX/AC event/panel-control safeguards from 09–12; it preserves the original author attribution in project documentation but is a distinct implementation for the local GMUX mode. The original thread remains immutable by archive hash and is not copied wholesale.

## External display routing and GMUX wake

The exact Linux 6.18.67 topology notes in [`apple-gmux.c`](https://github.com/torvalds/linux/blob/v6.18.67/drivers/platform/x86/apple-gmux.c) and the [VGA switcheroo documentation](https://docs.kernel.org/gpu/vga-switcheroo.html) state that later Retina MacBook external Thunderbolt/DisplayPort main links are fixed to the discrete GPU or Thunderbolt controller; GMUX can still switch AUX/HPD on pre-T2 Retina systems. GMUX receives HPD for all connectors and raises an ACPI GPE. In this project’s indexed handler, that event is only acknowledged/cleared and is not converted into a DRM hotplug event or Radeon runtime-resume request.

The November 2026 proposal describes external monitor wake and includes `pm_request_resume()` in its MMIO/T2 interrupt work path. That architecture is not evidence for indexed-GMUX event ordering or MacBookPro11,5 physical behavior. The captured CrackBook external route is `0x03`, matching the fixed Radeon route. Therefore the current unplugged-only opt-in policy remains conservative; no automatic external hotplug wake is claimed. Future indexed support requires a separately reviewed worker and physical qualification for HPD delivery, resume-before-AUX ordering, audio and removal races.

## Related AMD Display Core DPMS/HDMI wake report

A March 2026 AMD-GFX thread describes a separate Radeon R9 380/Tonga HDMI DPMS and suspend/wake display-state problem under X11, including a phantom connected DVI output and workarounds that disable the phantom output or DPMS: [thread follow-up](https://www.mail-archive.com/dri-devel%40lists.freedesktop.org/msg597905.html). The report is symptomatically relevant to CrackBook's DPMS wake failure and connected-but-inactive Radeon eDP-2, but differs in ASIC, kernel range, and diagnostics. It is not a fix or proof of common cause. The referenced [freedesktop work item 5123](https://gitlab.freedesktop.org/drm/amd/-/work_items/5123) returned access denied in this research environment, so maintainer status and any resolution could not be verified. No patch from that report is included.
# FaceTime HD camera research (reviewed 2026-12-14)

- Existing reverse-engineered Linux driver: [`patjak/facetimehd`](https://github.com/patjak/facetimehd), inspected at immutable commit [`4159eef064e4170cbd94fd6c633cbd04bf589c4d`](https://github.com/patjak/facetimehd/commit/4159eef064e4170cbd94fd6c633cbd04bf589c4d). The repository identifies the driver as experimental and GPL-2.0. Its master includes recent V4L2 frame-size compatibility changes; it remains out of tree.
- Existing firmware extractor: [`patjak/facetimehd-firmware`](https://github.com/patjak/facetimehd-firmware), inspected at immutable commit [`961774dc3bbcb77c5b1ed257b179fb37d0d9534e`](https://github.com/patjak/facetimehd-firmware/commit/961774dc3bbcb77c5b1ed257b179fb37d0d9534e). Its extraction tool is GPL-2.0, but that license does not grant redistribution rights to Apple firmware or calibration blobs produced from Apple packages. No extracted blobs are included in this repository or kernel packages.
- Proposed in-tree driver series: Carlos Alberto's 2026-11-06 [mailing-list patch](https://lkml.iu.edu/hypermail/linux/kernel/2611.0/20159.html), Message-ID `20261106204329.2176266-2-carlosalberto4ti@gmail.com`, with follow-up [maintainer discussion](https://lore.landau.one/lkml/20261106204329.2176266-3-carlosalberto4ti@gmail.com/t/). The patch advertises BCM1570 `14e4:1570` and upstream staging, but it is not merged. In the discussion Patrik Jakobsson said redistributable firmware was not the historical blocker and questioned whether OpenFTHD covered the original ISP behavior. The submitter subsequently described OpenFTHD as an exploratory proof of concept and agreed it was not a complete ISP pipeline. Treat both driver and firmware as unaccepted proposals; do not infer their claims from the GPL identifier alone.
- Tracking modernization PR: [`patjak/facetimehd#368`](https://github.com/patjak/facetimehd/pull/368), rechecked 2026-12-14 through GitHub's PR API. It remains open against `master`; observed immutable head commit is `9e4102b6fbec0bc4863143b151ccc9e7ab2d32c4`. The PR has 23 commits and 78 changed files (19,919 additions, 342 deletions); its stated hardware validation is MacBookPro11,2. The PR page shows no submitted review objects and reports no update after 2026-11-07. The matching five-message mailing-list thread records the maintainer's intent to prepare an upstream submission himself and the submitter's agreement not to send more series. Do not treat the PR's mergeable state or claims as independent qualification of MacBookPro11,5.
- Proposed clean-room firmware project: [`programandosolucoes/open-fthd-firmware`](https://github.com/programandosolucoes/open-fthd-firmware), previously inspected at commit `03acdbbbd8c8446fbe59226719f98e642fda6a79`. The project is separate from Linux CrackBook. Its stated GPL-2.0 provenance is not independently established here; the maintainer's review raises a specific completeness concern about ISP implementation. Do not package or integrate the firmware until code provenance, completeness, hardware compatibility, and redistribution status are reviewed.

Decision: do not import the pending mailing-list driver series or any firmware blobs into the kernel patch series. First read-only identify the CrackBook camera PCI identity, track the existing driver maintainer's upstream work and the open modernization PR, then test a separately packaged GPL driver/firmware workflow only after provenance and firmware redistribution are established. Any in-tree integration should follow accepted upstream code and Linux Kconfig/configuration review; physical camera streaming still requires CrackBook qualification.

## applesmc battery charge threshold proposal (September 2026)

- v3 series cover: [LKML archive](https://lkml.rescloud.iu.edu/2609.3/17030.html), Message-ID `<20260930222650.416922-1-jordan@brough.org>`, based on linux-pm commit `4c18627a1dfbfe537580f831e60218644c94ce12`.
- applesmc implementation: [patch 3/3](https://lists.openwall.net/linux-kernel/2026/09/30/3194), Message-ID `<20260930222650.1883805-4-jordan@brough.org>`. It uses BCLM for the charge cutoff, treats BFCL as optional MagSafe LED behavior, checks BCLM readback, and proposes `charge_control_end_threshold` through power-supply extension hooks.
- The v3 cover reports charging-limit tests on MacBookAir6,2 and MacBookPro13,1, not MacBookPro11,5. It notes 20 works and 10 is rejected on tested hardware, but the exact lower bound is unknown. The series depends on a shared ACPI battery hook abstraction for ACPI Control Method and SBS batteries and is based on linux-pm bleeding-edge commit `4c18627a1dfbfe537580f831e60218644c94ce12`; it is not an applesmc-only backport. Do not apply that range to CrackBook without accepted upstream semantics and separate hardware evidence.
- Current pinned Linux 6.18.67 `drivers/hwmon/applesmc.c` has the indexed read interface but contains no BCLM/BFCL charge-threshold implementation. A read-only check of current mainline's applesmc source also found no BCLM support as of 2026-12-13; re-check before any future backport.
# AMDGPU per-file teardown after device unplug

- Jesse Zhang, `[PATCH 2/2] drm/amdgpu/userq: tear down the user queues of an unplugged device's file`, AMD-GFX, 2026-12-02.
- Immutable message identifier: `<20261202030907.3918643-2-Jesse.Zhang@amd.com>`.
- Archive: <https://lore-kernel.gnuweeb.org/amd-gfx/20261202030907.3918643-2-Jesse.Zhang%40amd.com/>.
- This is an email patch, not a Git commit. No code from the series is included in this project. The full patch and its dependencies require review against the pinned source before any backport; its queue-unplug path is not exercised by the MacBookPro11,5 CHIP_VERDE implementation.

## AMDGPU unplug finalization and file-close fence lifetime

- The accepted `drm/amdgpu: Split amdgpu_device_fini into early and late` change is commit `72c8c97b1522ce7ed1789a42fc9828784ebb5e23`. It separates hardware teardown during PCI removal from software teardown at the final DRM reference; the corresponding [commit record](https://git.ti.com/cgit/android/kernel/commit/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c?id=72c8c97b1522ce7ed1789a42fc9828784ebb5e23) includes the upstream Link trailer. Linux 6.18.67 already uses the resulting `fini_hw` / `fini_sw` arrangement. That lifetime split does not make its hardware-finalization callbacks safe when indexed GMUX readiness is unknown.
- A proposed `amdgpu_ctx_mgr_wait_idle()` before GEM/VM teardown and maintainer reply are archived at [AMD-GFX message 143320](https://www.mail-archive.com/amd-gfx%40lists.freedesktop.org/msg143320.html). Christian König rejected the extra context-wide HW fence wait, noting that TTM page-table BO lifetime must already be fence-safe. This proposal is not imported; consult the pinned TTM reservation-fence implementation before adding any wait or deferred cleanup behavior.
- The current source observation is in `docs/runtime-pm-failed-resume-audit.md`: TTM checks reservation fences and defers non-idle BO release; the late TTM device finalizer drains its workqueue. This is a source-derived lifetime mechanism, not proof that every GMUX-unready remove path or AMD Display Core operation is safe.

## AMDGPU idle-open and deferred VM initialization proposal

- Shahyan Soltani, `[PATCH v5 0/4] drm/amdgpu: rework amdgpu open() path to function in sleep state`, posted 2026-12-09. Immutable cover Message-ID: `<20261209223826.279139-5-shahyan.soltani@amd.com>`. [Complete v5 thread](https://lore-kernel.gnuweeb.org/amd-gfx/20261209223826.279139-5-shahyan.soltani%40amd.com/T/).
- The proposal assumes selective ioctl runtime references, moving trap-handler VM updates into CS handling, deferring `amdgpu_vm_pt_clear()` to validation, and removing unconditional PM get/put from open/close. The exact pinned 6.18.67 source has neither `amdgpu_ioctls_skip_resume[]` nor the `f90562014109` ioctl-resume infrastructure; its `amdgpu_drm_ioctl()` takes a runtime-PM reference around every ioctl, and `amdgpu_vm_init()` clears the root page table immediately. It also has no `amdgpu_trap.c` from which to backport patch 2/4 unchanged. The series therefore is not a directly applicable fix for the persistent-file veto.
- **Do not apply the v5 series as posted.** On 2026-12-10 the author explicitly asked readers to ignore patch 3/4 because it was incorrectly rebased and retained the old `vm->generation` assignment. The complete thread still shows only the original four v5 postings and that correction; no fixed revision or maintainer review was present when rechecked on 2026-12-13. It is an architectural lead only; first obtain a corrected, reviewed series, identify/backport its ioctl-resume prerequisites, and adapt the VM/trap changes to this older source.
- Even a corrected series would not by itself resolve device-loss-safe close. Deferred VM operations, error paths, TTM reservations, CSA/seq64, media-handle cleanup, and SI/CHIP_VERDE ownership need source review and production-path tests. Current CrackBook patches retain the conservative file and internal-client suspend veto.

## fbcon/framebuffer unregister handoff

- Linux 6.18.67's `fbmem.c:do_unregister_framebuffer()` calls `fbcon_fb_unbind()` before removing the framebuffer from `registered_fb[]`, then calls `fbcon_fb_unregistered()`. The latter chooses an `info_idx` and updates mappings, but does not retake over the console. CrackBook patch 0021 is based on this exact pinned-source call path; see the source manifest and qualification record.
- A separate fbdev series, `[PATCH v4 2/2] fbdev: fbmem: don't fail registration when fbcon cannot take over`, was posted 2026-12-06 by YuanZhe Liu et al. ([thread](https://lkml.iu.edu/hypermail/linux/kernel/2612.0/16003.html), cover/thread archive [Message-ID `20261206160801.17630-1-25031212351@stu.xidian.edu.cn`](https://lore-kernel.gnuweeb.org/dri-devel/20261206160801.17630-1-25031212351%40stu.xidian.edu.cn/T/)). It prevents failed fbcon takeover from being reported as framebuffer registration failure, which can leave `registered_fb[]` dangling when a driver frees `fb_info`. That is a distinct registration-lifetime issue; it is not evidence for the observed simpledrm unregister/handoff path and is not included in patch 0021.
- Rechecked 2026-12-13, the v4 proposal remained an unmerged mailing-list patch with no maintainer review visible in its thread. Its only `fbmem.c` change is to ignore the return from `fbcon_fb_registered()` once registration has succeeded. It does not change `fbcon_fb_unregistered()` selection/rebinding or the simpledrm-to-i915 unregister sequence. Do not treat it as an upstream fix for CrackBook's console handoff or replace the qualified `initcall_blacklist=sysfb_init` workaround based on it.
- Patch 0021 remains a downstream candidate. It has pinned-source application and a focused `fbcon.o` compile, but no upstream review or physical handoff qualification. Keep the qualified `initcall_blacklist=sysfb_init` workaround until separately tested on CrackBook.

# AMD Display Manager IRQ lifetime fix

The pinned Linux 6.18.67 tree lacks the reviewed fix for DM IRQ handler-table/workqueue races. Backport reference: upstream commit [`0d6453fd6e17aa091da6ca24ce8b1a6dbc94b7ad`](https://git.zx2c4.com/wireguard-linux/commit/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c?id=0d6453fd6e17aa091da6ca24ce8b1a6dbc94b7ad), authored by Geoffrey McRae, reviewed by Leo Li, and committed by Alex Deucher. The v2 discussion and patch are preserved at [mail archive message 146704](https://www.mail-archive.com/amd-gfx%40lists.freedesktop.org/msg146704.html) and the [GNUweeb thread](https://lore.kernel.org/amd-gfx/20260709031835.3395558-1-geoffrey.mcrae%40amd.com/T/).

Project patch 0033 backports the `amdgpu_dm_irq.c` synchronization changes. It intentionally omits the upstream `amdgpu_dm.c` call-site relocation because patch 0031 already explicitly drains IRQ handlers on initialization unwind and before normal DM teardown. The source regression checks ordering but does not exercise concurrent IRQ/work callbacks.

## AMDGPU Display Core runtime-PM reference balance

- Upstream change: [`b456f591f925fbd6b33770d0eec1b51c2f9d41c1`](https://git.kernel.org/pub/scm/linux/kernel/git/torvalds/linux.git/commit/?id=b456f591f925fbd6b33770d0eec1b51c2f9d41c1), `drm/amd/display: take a runtime PM reference only when a CRTC turns on`.
- Stable backport: [`ec01397e6c4082f78e1a40e0baff7c8979653dda`](https://git.kernel.org/stable/c/ec01397e6c4082f78e1a40e0baff7c8979653dda), included in Linux 6.18.63 and therefore present in the pinned 6.18.67 source.
- The fix makes the reference count follow CRTC transitions: acquire only on inactive-to-active, and drop on active-to-inactive. The pinned-source regression confirms `amdgpu_dm_commit_streams()` no longer takes a second reference for an already-active modeset and checks the matching release loop.
- This upstream fix addresses display-CRTC reference leaks only. It does not remove the separate GMUX per-DRM-file reference that currently keeps the persistent fbdev client active, and it does not qualify runtime PM for MacBookPro11,5.


## fbmem registration when fbcon takeover fails

- Upstream series: `[PATCH v4 2/2] fbdev: fbmem: don't fail registration when fbcon cannot take over`, Message-ID `<20261206160801.17630-1-25031212351@stu.xidian.edu.cn>`, posted 2026-12-06 ([thread](https://lkml.iu.edu/hypermail/linux/kernel/2612.0/16003.html), [archived thread](https://lore-kernel.gnuweeb.org/dri-devel/20261206160801.17630-1-25031212351%40stu.xidian.edu.cn/T/)). Original author/co-author/sign-off attribution is retained in project patch 0039.
- Maintainer Helge Deller replied that the series was applied on 2026-12-09 ([reply](https://lore-kernel.gnuweeb.org/dri-devel/fd0e1af3-5a78-4eb6-b4dd-3d61fc627092%40gmx.de/)). The change is absent from pinned Linux 6.18.67 `fbmem.c`; patch 0039 is the independent minimal backport.
- Patch 0039 SHA-256: `a58a731c29783b9b8146fa95f75a0146205ad4f0ca78514c061bff3a245bb39c`.
- Scope is registration lifetime only: after `registered_fb[]` has been updated, failure of auxiliary fbcon takeover must not make registration appear to fail. It does not fix/qualify the simpledrm-to-i915 handoff; retain the physically qualified `initcall_blacklist=sysfb_init` workaround.
