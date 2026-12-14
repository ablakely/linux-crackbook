# AMDGPU failed-resume file teardown audit

Source reviewed: pinned Linux 6.18.67 and the cumulative project patch series through patch 0034. This is source analysis; it is not callback execution or hardware qualification.

## Current removal blocker: Verde IP finalization after failed resume

For the pinned config, the CrackBook Radeon selects CHIP_VERDE in si_set_ip_blocks(). With CONFIG_DRM_AMD_DC_SI=y and the qualified amdgpu.dc=1 boot setting, registered blocks include SI common, GMC v6, SI IH, GFX v6, SI DMA, SI SMU, AMD Display Core, and UVD 3.1. Verde VCE is commented out, and the SI source registers no userqueue engines.

In the GMUX access-loss branch, amdgpu_device_fini_hw() skips clock/power ungating, drains host IRQ/IH work, skips KMS atomic shutdown, and guards amdgpu_irq_disable_all(). It still calls amdgpu_fence_driver_hw_fini(), amdgpu_ras_pre_fini(), and amdgpu_device_ip_fini_early(). The latter has no GMUX access-loss gate: it invokes registered early_fini callbacks, KFD/userqueue suspend helpers, an early SMC fini when applicable, and registered hw_fini callbacks in reverse order. The configured DM block's early_fini calls AMDGPU DM audio teardown; its hw_fini tears down I2C devres, HPD/IRQ paths, and DM state. The other target blocks have hardware-finalization callbacks too. Some register operations pass through guarded RREG32/WREG32 helpers, but this does not prove callback loops, indirect DC operations, asynchronous work, or software/hardware ordering safe when physical readiness is unknown.

Do not add a blanket skip of IP finalization: it can strand IRQ, ring, display, and IP software resources or violate assumptions in later sw_fini. Do not infer success from default values returned by quarantined MMIO wrappers. A safe change needs per-block semantics that preserve software teardown while preventing hardware operations after uncertainty, plus transition/removal synchronization and production-path fault/concurrency tests. No such patch is justified by current evidence. This remains a source-level blocker for every physical runtime-PM transition.

## Qualification coverage matrix

| Area | Current evidence | What it does not qualify |
| --- | --- | --- |
| GMUX identity, eligibility, transaction, route, and readiness helpers | 14 helper-level KUnit cases previously passed under QEMU TCG; focused patches add source assertions | Actual indexed I/O, GPE timing, route/power rails, or full driver callbacks |
| AMDGPU runtime suspend/open/system-sleep callback wiring | Production-source tests check guards, PM references, client counts, errors, and ordering | PM-core callback execution, concurrent races, real usage accounting, or physical state |
| Remove, close, IRQ, DM, HPD, and workqueue ordering | Tests inspect production functions in the cumulative tree; selected objects have focused Kbuild passes | Runtime race interleavings, every Verde IP fini callback, stuck GPU fences, or MMIO/AUX safety |
| Kernel and package build | Full pkgrel 6 kernel/modules and headers packages were built and inspected; later source checkpoints have focused object compilation only | Later pkgrel 7–23 as full candidates, or any hardware behavior |
| Hardware graphics | Owner qualified pkgrel 2 hybrid graphics and PRIME; display-wake and HDMI cable symptoms are separately recorded | Runtime Radeon suspend/resume or any current source candidate boot |

Source-parsing tests guard callback wiring; they are not callback execution. Physical runtime PM, PCI restoration, PRIME wake while suspended, audio, external displays, system sleep, and failure recovery remain unqualified.

## Close call path

In Linux 6.18.67, `drm_open()` runs the AMDGPU open callback before adding the resulting `drm_file` to `drm_device::filelist`. On close, `drm_release()` removes the file from that list before DRM core object cleanup and the AMDGPU `postclose` callback. A file-list test alone therefore cannot close both windows.

1. `amdgpu_driver_open_kms()` takes a PM reference while initializing per-file resources. Before patch 0018 it dropped this reference before returning to `drm_open()`, leaving a gap before `filelist` insertion.
2. With patch 0018, GMUX mode uses `pm_runtime_resume_and_get()` and transfers that reference into `amdgpu_fpriv`. The reference stays held across the entire live DRM file, including DRM core's close-time GEM/PRIME/master cleanup and AMDGPU postclose. It is released only after AMDGPU VM/context/BO-list cleanup completes. A defensive suspend callback check also refuses suspension while `filelist` is nonempty. Generic AMDGPU run-PM paths retain their previous temporary open reference behavior.
3. This design means a normal GMUX runtime suspend cannot race with cleanup for a successfully opened DRM file. It also avoids a failed runtime resume at close in the ordinary runtime-PM lifecycle: the file's retained usage reference prevents runtime suspension until cleanup releases it. A PM reference is not, by itself, proof against forced device removal, system sleep, hardware failure, or a bad PM-core transition; those paths remain under review.
3. CSA unmap calls VM BO unmap/delete. seq64 unmap removes its VM BO. The root BO and PRT VA are reserved and deleted. Context teardown destroys scheduler entities. VM teardown waits without a timeout on `last_unlocked` and `last_tlb_flush`, processes deferred mappings and PRT state, frees the page-table root, releases VMIDs and BO references, and frees the per-file VA tree and fences.
4. BO-list teardown drops the remaining per-file references. BO final release may enter TTM/GART/VRAM cleanup. The close path has no error return that can keep the DRM file alive for a future retry.

## Hardware and lifetime assessment

| Operation | Finding after resume failure |
| --- | --- |
| DRM core GEM/PRIME/master release | Under patch 0018, the successful GMUX open reference spans this core cleanup. Forced removal/system sleep still need separate PM/lifetime proof. |
| Eviction-fence flush/wait and userqueue teardown | Under patch 0018, the same retained reference spans this path. Fence waits and GPU scheduler dependencies remain hardware-sensitive if a forced transition or removal bypasses ordinary runtime PM. |
| UVD/VCE file-handle close jobs | Patch 0015 gates job submission when resume failed. This avoids one known unsafe submission path only. |
| CSA and seq64 VM unlink | VM/BO software lists are changed, but CSA unmap can issue a VM update and seq64 deletion can release BO resources. The full underlying update/TTM path has not been proven hardware-independent. |
| Context/scheduler teardown | Scheduler entity destruction can wait for jobs/fences; no bounded, device-lost-specific close contract is established here. |
| VM fence waits | `amdgpu_vm_fini()` uses unbounded `dma_fence_wait()` on last-unlocked and TLB-flush fences. The retained open reference prevents normal runtime suspend during this work; it does not prove forced teardown safe. |
| PRT cleanup | `amdgpu_vm_prt_fini()` installs fence callbacks; a signaled callback can call `gmc_v7_0_set_prt()`. That function uses the common `RREG32`/`WREG32` wrappers. With `no_hw_access` set, the accessors suppress physical MMIO, so this is not evidence of a raw register access through that function. Callback/state lifetime and whether all display/VM paths use guarded accessors remain under review. |
| BO, DMA-BUF, PASID, and page-table cleanup | Reference release and software metadata teardown are necessary to avoid leaks, but relocation, eviction, mapping updates, fences, and BO finalization are not established as CPU-only. Blindly skipping all cleanup would leave live references and mappings. |
| Device removal | The GMUX remove path marks no-hardware-access on failed resume and skips selected PCI/MMIO operations, but it does not establish that this per-file cleanup can be discarded or safely freed. |

## Patch 0018 contract and remaining blocker

Patch 0018 gives successful GMUX DRM opens a runtime-PM reference for the complete `drm_file` lifetime. If resume fails before a new open, the callback returns the error before creating `fpriv`; the reference is not transferred on any failed open. This closes the ordinary runtime-suspend/open/close lifetime gap without leaking per-file state. The defensive list check is tested through the production callback source, while the held-reference lifecycle is checked by a static production-source regression. Neither test executes kernel PM callbacks.

System-wide sleep does not necessarily honor runtime usage counts. Patch 0018 tracks active GMUX client lifetimes in `adev->gmux_runtime_users`; patch 0020 rechecks that counter in the actual `suspend`, `freeze`, and `poweroff` callbacks as well as `prepare`, closing the ordinary late-open window between callbacks. The counter is acquired before the open path requests/resumes the device and released only after failed-open rollback or full postclose cleanup. This is intentionally conservative: a persistent Radeon DRM fd can veto system sleep while this experimental mode is active. Callback/PM-core ordering is source-reviewed and statically checked but not executed, and kernel-internal clients are not represented by this counter.

The prior patch 0015 behavior remains as a conservative secondary guard for UVD/VCE close jobs if an unexpected PM/device-loss state makes `gmux_runtime_ref` unavailable. It does not make the remaining cleanup safe in such a state. Forced PCI removal, system suspend/resume interaction, PM-core error bookkeeping, and device-loss cleanup still lack a verified contract. Keep runtime-PM physical activation blocked until those paths are source-reviewed and production-path tested or explicitly excluded by a sound kernel invariant.

## DRM internal clients

Linux 6.18.67's `drm_client_open()` allocates an internal `drm_file` and adds it to `drm_device::filelist_internal` under the same `filelist_mutex`; it does not call AMDGPU's userspace `.open` callback and is not counted by `gmux_runtime_users`. AMDGPU calls `drm_client_setup()` when its connector list is nonempty, which can retain a fbdev client for the device lifetime even when no external output is currently connected. Patch 0019 checks both `filelist` and `filelist_internal` under `filelist_mutex` before runtime suspend. This is fail-closed: if the Radeon registers a persistent fbdev client, runtime suspend may remain unavailable for the whole boot. That behavior must be observed on the actual candidate; the source guard does not establish that internal clients are otherwise idle or safe while hardware is off. Do not remove the gate based only on an unplugged-display assertion.

## Independent suspend rollback defect fixed

The cumulative source also returned success from the GMUX runtime-suspend callback when the PCI D3hot transition failed and the driver's rollback failed. That could tell switcheroo and the PM core that suspension completed despite the driver being quarantined. Patch 0017 changes the result to the original transition error, preserving the existing not-ready/no-hardware-access quarantine and preventing the switcheroo layer from treating the callback as a successful suspend. A source regression checks this production branch; runtime PM behavior remains unexecuted.

## Forced PCI remove after failed GMUX resume: additional source review

The cumulative remove path now has a focused static regression in `tests/test-gmux-remove-device-loss.sh`. It verifies that failed `pm_runtime_resume_and_get()` sets `no_hw_access` before DRM unplug, that unplug happens before KMS unload, and that unplugged fence teardown uses force completion instead of waiting for hardware. It also verifies the common AMDGPU 32-bit and byte MMIO accessors consult `amdgpu_device_skip_hw_access()`.

The MacBookPro11,5 maps to CHIP_VERDE. Its indexed PCIe, PCIe-port, SMC, and UVD-context accessors in `si.c` use `RREG32`/`WREG32`, which expand to the common guarded accessors; this review found no raw `readl()`/`writel()` in those eight SI accessor bodies. This covers those register paths only. The static regression does not execute concurrent callbacks or prove all work items and IP teardown functions have stopped before GMUX physical power can become uncertain.

On unplug, `drm_dev_unplug()` synchronizes DRM entry points and unregisters the device while existing file references may remain. AMDGPU hardware finalization flushes delayed initialization work, sets shutdown, disables interrupts, shuts down KMS, and finalizes IP. The fence finalizer detects the unplugged DRM device and force-completes ring fences with `-ENODEV`, avoiding the normal hardware wait. Subsequent per-file cleanup still runs to release software references; common SI MMIO calls are suppressed by the no-access guard. This is evidence for access exclusion and bounded fence release in the reviewed path, not proof that every VRAM/TTM/BO/DMA-BUF or device-removal lifetime is correct after an uncertain rail transition.

### Close versus remove ordering and the remaining pre-unplug hazard

Patch 0024 keeps the DRM unplug SRCU read section across the complete GMUX `drm_release()` call, including DRM core object cleanup, AMDGPU `postclose`, and `drm_lastclose`. If `drm_dev_enter()` fails because unplug has started, the close waits for `gmux_remove_done` before running cleanup. `amdgpu_pci_remove()` signals that completion only after KMS/hardware teardown and permitted PCI cleanup. The pinned DRM core sets `unplugged` before `synchronize_srcu()`, so a release either finishes inside the critical section before removal proceeds or waits until removal reaches the completion point. Earlier audit text incorrectly described the current patch as exiting SRCU before `drm_release()`; that was true of an intermediate version, not the cumulative patch series.

The expanded source regression checks the whole-release guard and failed-entry completion ordering. These checks establish source ordering only. They do not establish that the protocol is safe under the failure interleavings that motivate it:

* `amdgpu_pci_remove()` sets `no_hw_access` after a failed resume and before `drm_dev_unplug()` publishes `unplugged`. A close can enter SRCU in this interval. The exact pinned path is `drm_release()` → `drm_lastclose()` → `drm_client_dev_restore()` → `drm_fbdev_client_restore()` → `drm_fb_helper_restore_fbdev_mode_unlocked()` → `drm_client_modeset_commit()` → AMDGPU DM's atomic commit tail. The cumulative DM commit tail contains no `amdgpu_device_skip_hw_access()` guard. Therefore the generic fbdev restore can reach hardware-facing Display Core commit code while `no_hw_access` is already asserted. This is a source-confirmed missing exclusion in that caller path, not evidence of a physical fault or observed callback execution.
* A close that entered before `drm_dev_unplug()` holds SRCU through `amdgpu_vm_fini()`. VM teardown waits for `last_unlocked` and `last_tlb_flush` fences. Removal-side force completion occurs later in `amdgpu_device_fini_hw()`, after `drm_dev_unplug()` waits for SRCU readers. If either VM fence can remain pending after failed resume, close and remove can wait on one another. This is a credible deadlock path, not an observed failure; no callback interleaving test exercises it.
* A release that enters only after unplug waits for `gmux_remove_done`, so removal-side force completion precedes that late VM cleanup. This does not by itself prove all later TTM/BO/PRT cleanup is safe after `fini_hw`.

Do not remove the SRCU guard or skip postclose cleanup as a workaround. Resolve the pre-unplug window with a lifecycle protocol that prevents new closes from entering device-dependent waits or fbdev restore after removal starts, while allowing already-active cleanup to finish without depending on teardown blocked behind its SRCU section. A driver-specific no-access check must be reached before atomic commit begins, not only in DC IRQ and teardown helpers. The production-source regression traces this path but is not a concurrency test. Keep runtime-PM activation blocked until this contract and failed-resume cleanup are qualified.

### Follow-up source trace: removal versus per-file teardown

The pinned, cumulatively patched source confirms the concurrency window and narrows what is actually racing:

1. `amdgpu_pci_remove()` attempts runtime resume, records `no_hw_access`/`gmux_hw_ready=false` on GMUX resume failure, then calls `drm_dev_unplug()` before `amdgpu_driver_unload_kms()`.
2. `drm_dev_unplug()` marks the DRM device unplugged and waits for SRCU readers. Current GMUX `amdgpu_drm_release()` holds SRCU across all of `drm_release()`, including postclose. If it cannot enter, it waits for `gmux_remove_done` before release.
3. `amdgpu_driver_unload_kms()` calls `amdgpu_device_fini_hw()`. For Verde this flushes delayed init work, drains the TTM workqueue, marks shutdown, disables interrupts, runs fence hardware finalization, and calls early IP finalization. A close already in SRCU therefore blocks this teardown; a late close runs after the completion.
4. The DRM driver's final `release` callback calls `amdgpu_device_fini_sw()` only when the DRM device reference lifetime ends. An open DRM file holds a reference; its postclose precedes dropping that reference. This preserves software/device object lifetime through the last close.

The remaining risks are the pre-unplug SRCU/fence dependency and an unguarded lastclose restore: a close can hold SRCU while waiting on VM fences that the blocked `fini_hw()` path would force-complete, and the internal fbdev restore reaches AMDGPU DM atomic commit after `no_hw_access` is set but before `unplugged` is published. Both require focused protocol review and executable fault/concurrency coverage.

| Postclose work | Source-derived dependency | Removal overlap risk | Current evidence |
|---|---|---|---|
| UVD/VCE handle cleanup | May submit close jobs; GMUX path now suppresses those submissions if resume/readiness fails | Hardware submission is excluded by the flag, but complete handle cleanup semantics under device loss are not callback-tested | Static check only |
| CSA unmap and seq64 unmap | VM/GMC state and possibly GPU mapping operations | Can overlap IP/fence shutdown; no complete unplug-safe contract demonstrated | Source review only |
| Context-manager fini and `amdgpu_vm_fini()` | Scheduler entities, fences, BO mappings, PRT, VMID/PASID bookkeeping | Fence waits or GPU-dependent cleanup can race hardware fini; MMIO guards do not serialize the software state | Source review only |
| BO-list refs and fpriv free | CPU-side refcount/object release | Must still occur exactly once; skipping postclose is not safe | Normal close path reviewed, forced-remove concurrency unqualified |
| Eviction-fence and userqueue-manager fini in `.release` | In GMUX mode, runs before `drm_release()` either inside SRCU or after `gmux_remove_done` | A pre-unplug close can wait on eviction work while holding SRCU; late-close ordering is safer, but resource semantics after `fini_hw` remain unexecuted | Static path check only |

No further patch is justified until the pre-unplug SRCU/fence dependency and no-hardware-access lastclose interval are resolved. Any change must retain exactly-once per-file cleanup, avoid waiting for remove-side fence work while blocking that work, and preserve the late-close path after `fini_hw`. This requires production-path concurrency/fault testing; static source assertions cannot qualify it. Keep runtime PM and failed-resume activation blocked until this contract is implemented and tested.

#### Upstream teardown and fence-lifetime constraints

Two upstream design references narrow the solution space:

- The accepted `drm/amdgpu: Split amdgpu_device_fini into early and late` change (commit `72c8c97b1522ce7ed1789a42fc9828784ebb5e23`) separates hardware finalization at PCI removal from software finalization at the final DRM reference. Linux 6.18.67 already has this `fini_hw`/`fini_sw` structure. It explains why per-file state and software allocators can remain alive until final release, but it does not prove the `fini_hw` phase is safe when GMUX resume failed; the unguarded DM atomic/HPD/IRQ operations above still run there.
- In a May 2026 AMD-GFX review, Christian König rejected a proposed extra `amdgpu_ctx_mgr_wait_idle()` before GEM/VM release, stating that TTM must keep page-table BOs alive until GPU operations complete and a violation would indicate a fencing bug. The proposal and reply are archived at [AMD-GFX message 143320](https://www.mail-archive.com/amd-gfx%40lists.freedesktop.org/msg143320.html). Do not add an ad hoc per-context wait as a substitute for validating the existing TTM/fence lifetime contract.

Pinned Linux 6.18.67 source supports that direction but not the entire removal contract: `ttm_bo_release()` checks reservation fences and can defer BO cleanup to `ttm_bo_delayed_delete()`, which waits for `DMA_RESV_USAGE_BOOKKEEP` fences before cleanup; `ttm_device_fini()` drains and destroys its workqueue during late TTM teardown. `amdgpu_vm_fini()` separately waits for VM update/TLB fences and destroys per-VM scheduler entities. This shows why BO/page-table lifetime should be tested through reservation/fence semantics and why the allocator must outlive file close. It does not prove all postclose operations are safe concurrently with `fini_hw`, nor does it cover DC's unguarded shutdown callbacks. No additional HW-fence wait patch is imported.

### Relevant upstream AMDGPU user-queue unplug proposal

The AMDGPU mailing list received a two-patch user-queue unplug proposal on 2026-12-02. Patch 2 reports a concrete worker use-after-free when `amdgpu_drm_release()` skips per-file user-queue cleanup after unplug but DRM core still frees the file. Its proposed design tears down queues before hardware/IP teardown, serializes queue destruction and hang work with `reset_domain->sem`, prevents later mapping, force-completes orphaned queue fences, and runs per-file user-queue cleanup after unplug. This is directly relevant to the general release guard introduced by patch 0018, but it is a posted patch series rather than a verified merged commit; preserve the author's attribution and review the complete series before importing it.

The exact CrackBook target does not register AMDGPU user-queue engines in its pinned SI/CHIP_VERDE code. `amdgpu_userq_get_supported_ip_mask()` builds its mask from non-NULL `adev->userq_funcs[]`, and no such registration exists in `si.c`; the engines are registered by newer GFX/SDMA IP implementations. Therefore the reported queue restore-worker UAF is not expected to be reachable on this MacBookPro11,5. The new source regression records that distinction. It does not dismiss the separate postclose VM/CSA/context race, which remains a hard blocker because those cleanup operations can overlap `fini_hw` and are not made safe by the absence of user queues.

The proposed `amdgpu_userq_unplug()` also assumes either accessible hardware for queue unmap or a device-loss path that marks queues hung and force-completes their fences. Any future GMUX adaptation would need to include the explicit indexed-GMUX readiness state in its access decision; PCI disconnect and `no_hw_access` alone are insufficient to prove the GMUX rail is on. No code from this posted series is imported in this checkpoint.

### Newly confirmed display-hardware teardown blocker

The pinned source exposes an additional path that must be closed before treating `no_hw_access` as an effective powered-off guard. On GMUX resume failure, `amdgpu_pci_remove()` sets `gmux_hw_ready=false` and `no_hw_access=true`, then calls `drm_dev_unplug()` and `amdgpu_driver_unload_kms()`. The latter calls `amdgpu_device_fini_hw()`, which unconditionally calls `drm_atomic_helper_shutdown()` when modesetting is initialized, then later runs the AMDGPU DM early/hardware finalizers. AMD Display Core's `amdgpu_dm_atomic_commit_tail()` constructs/commits streams and does not check `no_hw_access`; `drm_atomic_helper_commit()` itself contains no unplugged-device early return. The DRM core documentation warns that shutdown after unplug will not run only for drivers whose disable paths use `drm_dev_enter()`; the pinned AMDGPU atomic path does not.

The source therefore does not establish that failed-GMUX remove avoids DC/MMIO access after a failed power-on. Skipping only `drm_atomic_helper_shutdown()` is not enough by itself: `dm_hw_fini()` calls HPD and DM IRQ teardown and destroys DC; these steps need a separate review for hardware access and required software/workqueue cleanup. The current `no_hw_access` guards on Verde indirect SI accessors do not cover the direct AMD Display Core path. This is a distinct, higher-priority blocker than ordinary postclose software cleanup. The expanded static regression marks the current production path; it does not execute the callback or prove a rail-level failure.

Do not fix this by returning early from all finalization: delayed work, fences, IRQ work, TTM mappings, per-file references, and DRM/DM allocations still require ordered cleanup. A viable fix must separate hardware-dependent DC shutdown from software-only destruction, ensure pending commit/HPD/IRQ work is drained without accessing unready hardware, and keep the relevant structures alive until final file cleanup. It needs focused production-path tests for both ready and GMUX-unready remove states before any runtime-PM hardware experiment.

#### Callback-level classification

The follow-up trace narrows the finalization boundary but does not establish a safe no-hardware teardown path:

| Callback / operation | Pinned-source observation | Assessment when GMUX readiness is false |
|---|---|---|
| `drm_atomic_helper_shutdown()` from `amdgpu_device_fini_hw()` | Invokes DRM atomic disable/commit; AMDGPU DM's `amdgpu_dm_atomic_commit_tail()` reaches stream commit and has no `no_hw_access` guard. | Hardware-facing; unsafe until explicitly bypassed or made readiness-aware while preserving state cleanup. |
| `amdgpu_dm_hpd_fini()` | Walks connectors and calls `amdgpu_irq_put()` or `amdgpu_dm_irq_set()`. The latter calls `dc_interrupt_set()` under a spinlock. | Hardware-facing; current path has no readiness check. |
| `amdgpu_dm_irq_fini()` | Flushes low-context handler work before removing handlers. | Work draining is required, but pending handlers and callbacks are not proven safe when the GPU is inaccessible. |
| `amdgpu_dm_fini()` / `dc_destroy()` | Tears down workqueues, DMUB resources, DRM-private state, links, link encoders, clock/resource pools, GPIO, and BIOS/parser objects. It contains important software-only releases but is not proven wholly hardware-free; `dc_destruct()` resets link-encoder assignment state before releasing its current state. | Mixed software/resource teardown; needs function-level classification and ordered work quiescence. |
| `amdgpu_dm_audio_fini()` | Removes the component binding and updates software registration state; the source comments that audio disable is not implemented here. | Appears CPU-side at this call site; component unbind ordering and supplier references still need lifecycle qualification. |

The source regression now asserts these production call paths and emits a separate display-finalization blocker. It does not execute remove callbacks, test concurrency, or prove PCI/electrical state. The required design is an ordered two-phase finalizer: always stop/drain asynchronous software users and release allocations, but call hardware-facing KMS/DC/IRQ operations only after a trusted readiness predicate. In the failed-resume case the physical state is unknown, so software cleanup must continue without pretending display shutdown succeeded. No narrow patch is justified yet: a conditional skip at `dm_hw_fini()` would still need to establish handler quiescence, DMUB/workqueue shutdown, private atomic-state release, component teardown, and final DC destruction semantics.

Do not label `dc_destroy()` categorically software-only. Classify its callbacks and nested destructors before adding an unready teardown branch.


### Indexed GMUX failed-resume DM IRQ guard — patch 0022

Patch 0022 adds a second-line hardware-access gate to the AMDGPU Display Manager interrupt path. `amdgpu_dm_irq_set()` now checks `amdgpu_device_skip_hw_access()` before calling `dc_interrupt_set()`; `amdgpu_dm_irq_ack()` checks before `dc_interrupt_ack()`. The generic DM IRQ dispatcher returns before DC source decoding, acknowledgement, or handler/work scheduling when hardware access is quarantined. A low-priority handler work item queued earlier also checks readiness immediately before invoking its registered callback. HPD, CRTC, page-flip, VUPDATE, DMUB outbox, and DMUB trace disable callbacks propagate `-ENODEV`, allowing `amdgpu_irq_disable_all()`/`amdgpu_irq_put()` to report that hardware interrupt disable could not be confirmed. The CRTC callback checks readiness before `dc_allow_idle_optimizations()`, which is another direct DC operation. The IP power- and clock-gating callbacks are no-ops in this pinned source.

Regression coverage inspects these production callbacks and verifies readiness checks precede the direct DC entry points. The ordered 22-patch series applies to the pinned 6.18.67 archive. The updated `amdgpu_dm_irq.o` compiled with the pkgrel-6 configured tree and isolated Rust toolchain; source/object/command outputs from pkgrel 6 were restored byte-for-byte after the focused compile. This is a focused compile and source-level guard check, not execution of the AMDGPU IRQ callback or proof of a race-free transition.

This closes the direct DM IRQ set/ack/dispatch bypass after `no_hw_access` is observed. It does not guard `drm_atomic_helper_shutdown()`/atomic stream commits, nor does it establish that pending DC callbacks and work are drained before IP teardown. A readiness check cannot itself serialize an in-flight callback against a concurrent power transition; a callback that passed the predicate before quarantine may still be running. The unready `fini_hw` design and close-versus-IP teardown ordering remain unresolved; no physical Radeon transition is safe to authorize.

### Failed-resume KMS shutdown gate — patch 0023

In `amdgpu_device_fini_hw()`, patch 0023 evaluates `amdgpu_device_skip_hw_access()` before either `drm_helper_force_disable_all()` or `drm_atomic_helper_shutdown()`. When AMDGPU has quarantined access after an uncertain GMUX/PCI recovery, it warns and skips that hardware-dependent KMS shutdown sequence. The normal hardware-ready path remains unchanged. This prevents the identified top-level atomic shutdown from beginning a DC stream commit after the quarantine flag is set.

The pinned DRM core source shows `drmm_mode_config_init()` registers `drm_mode_config_cleanup()` through `drmm_add_action_or_reset()`. The eventual cleanup releases DRM encoders, connector references and deferred connector work, planes, CRTCs, blobs, and framebuffers. The regression checks that production registration and these cleanup calls remain present. This is evidence that the managed object cleanup path is retained; it is not a proof that every driver-specific destroy callback is hardware-independent or that all AMDGPU resources are reconciled after device loss.

`amdgpu_device_fini_hw()` still proceeds through interrupt disable, fence/IP finalization, and `dm_hw_fini()`. Patch 0022 guards the reviewed DM interrupt set/ack/dispatch and queued low-priority work entry points after quarantine, but a callback already past its readiness check is not serialized by that predicate. Other DM/IP callbacks and asynchronous activity have not been proven safe under failed resume. The per-file postclose path still performs VM, CSA, and seq64 cleanup after leaving DRM's unplug critical section; this may overlap KMS/IP finalization. This remains a source-level blocker for physical Radeon power transitions.

Patch 0023 is pkgrel 12. Ordered application of the 23-patch series against the pinned pristine 6.18.67 source passed. The production-source regression passed against the cumulative patched tree and checks KMS guard ordering, preserved ready-state calls, managed DRM cleanup registration, cleanup operations, and the existing unresolved postclose blocker. A focused `amdgpu_device.o` compile passed using the retained pkgrel-6 configured build tree after applying only the patch hunk; the source, object, and Kbuild command file were restored and byte-compared afterward. This is not a cumulative pkgrel-12 build. No full kernel build or package generation was run, and pkgrel 6 remains the latest fully compiled/package-inspected candidate.

### GMUX close versus PCI removal ordering — patch 0024

Patch 0024 covers both close/remove interleavings for GMUX mode. A close that enters before `drm_dev_unplug()` keeps DRM's unplug critical section through `drm_release()` and AMDGPU postclose; `drm_dev_synchronize_unplug()` therefore waits before KMS/IP finalization. A close whose `drm_dev_enter()` fails after unplug waits on `gmux_remove_done`. PCI removal signals that completion only after KMS `fini_hw`, PCI transaction handling, and after marking GMUX readiness false and `no_hw_access` true. The per-file DRM reference keeps the late software state alive until `drm_release()` completes. Non-GMUX release behavior remains on its prior path.

Pinned 6.18.67 close-path review:

- UVD/VCE handle cleanup receives `hw_access_allowed`; message submission is conditional, while software handle cleanup continues.
- CSA and seq64 unmap remove VM mappings and call `amdgpu_vm_bo_del()`; these helpers update CPU-side mapping lists and do not submit page-table jobs.
- `amdgpu_vm_fini()` waits for `last_unlocked` and `last_tlb_flush`, then releases mappings, page tables, scheduler entities, PASID and VMID bookkeeping. Device remove force-completes unplugged ring fences in `amdgpu_fence_driver_hw_fini()` before `amdgpu_device_ip_fini_early()` stops IP hardware. TTM reservation fences preserve BO/page-table object lifetime through delayed release.
- PRT fence callbacks can call the Verde `set_prt` accessor. The target accessor uses the common `RREG32`/`WREG32` path, which returns without hardware access after `no_hw_access` is set.
- `amdgpu_ctx_mgr_fini()` destroys scheduler entities but does not submit new jobs. The scheduler software structures remain until final `amdgpu_device_fini_sw()`, which is held off by DRM file references.
- CrackBook's CHIP_VERDE source does not register AMDGPU user-queue engines. The user-queue cleanup path consequently has no live queue mappings on this exact target; generic user-queue behavior is not qualified by this model-specific review.
- DRM unregister releases in-kernel clients before late `drm_release()` lastclose handling. This avoids a post-remove fbdev restore client remaining attached.

Patch 0024 is pkgrel 13 and has a separate static regression that checks the production call order, completion initialization/signal placement, postclose fencing, source-level cleanup operations, and no-submit shape of CSA/seq64/VM mapping cleanup. These assertions do not execute AMDGPU callbacks, scheduler/fence concurrency, or a failed-resume removal. The 14 helper-level KUnit cases exercise shared GMUX transition helpers, not this release/remove integration. Focused configured-tree compilation of `amdgpu_device.o` and `amdgpu_drv.o` passed; original source, object, and Kbuild command outputs were restored byte-for-byte. The full kernel candidate build remains intentionally deferred while runtime PM is fail-closed and post-fini_hw DC/VM resource lifetime has not been callback-tested. Physical runtime PM remains unqualified.

#### Current idle blockers on the observed desktop

The current experimental implementation is not expected to power down Radeon during the ordinary Intel desktop session, even if its opt-in eligibility guards pass. Linux 6.18.67's AMDGPU display-idle helper rejects any `connected` Radeon connector unless `amdgpu_runtime_pm == -2`; the GMUX mode deliberately requires the module parameter to remain its default `-1`, so the observed connected, unassigned Radeon eDP connector is enough to veto suspend. Separately, AMDGPU creates the configured fbdev DRM client whenever its connector list is nonempty, and patch 0019 rejects suspend while `filelist_internal` is nonempty. Patch 0018 also retains one runtime-PM usage reference for every successful userspace DRM file. Each is independently sufficient to prevent idle power-off in the normal desktop topology.

These are conservative blockers rather than a qualified idle-client policy. Removing them requires a reviewed lifecycle for open DRM clients, mmap and VRAM-backed buffers, fbdev suspend/restore around runtime PM, per-close resume, fences/jobs, and display connector detection. Do not use `amdgpu.runpm=-2` or simply ignore the internal-client/file lists as a shortcut. Until the design and production-path tests exist, the opt-in is expected to remain powered-on and must not be presented as a functional power-saving feature.

### Failed-resume host IRQ and deferred IH quiesce — patch 0025

The pinned AMDGPU top-level IRQ handler calls `amdgpu_ih_process()`, which reads the interrupt write pointer through the GPU IH register accessor. Its IH1, IH2, and software-ring work items also call that routine. Previously, `amdgpu_device_fini_hw()` could enter IP teardown with GMUX access quarantined while those host IRQ/work entry points remained live; `amdgpu_irq_fini_hw()` synchronized/freed the host IRQ only after `amdgpu_device_ip_fini_early()`. Display IP teardown can remove callback registrations before that later IRQ synchronization.

Patch 0025 gates the top-level handler and all three deferred IH workers on the existing GMUX access-quarantine predicate. In `fini_hw`, only for GMUX mode with access unavailable, it calls `amdgpu_irq_quiesce()` before normal IRQ source disable and IP finalization. That helper synchronizes an in-flight host IRQ, then cancels IH1/IH2/software-ring work in producer-before-consumer order. The final `amdgpu_irq_fini_hw()` still owns IRQ release and ring destruction. This closes the reviewed direct IH register-read and callback-removal overlap by source ordering; it does not prove every unrelated DC/IP work item or hardware-facing teardown callback safe, and no IRQ concurrency test or physical transition has run.


### GMUX teardown ordering correction — patch 0026

Review of patch 0025's `amdgpu_device_fini_hw()` call order found that `amdgpu_device_set_pg_state(UNGATE)` and `amdgpu_device_set_cg_state(UNGATE)` invoked IP callbacks before the new IRQ/IH drain. Those callbacks can be hardware-facing and the common register accessor guard does not prove every callback avoids direct MMIO. Patch 0026 moves the drain ahead of those callbacks and skips both callbacks when GMUX hardware access is quarantined; the ordinary accessible path preserves their original order.

`tests/test-gmux-remove-device-loss.sh` now asserts the quarantine check, drain, and placement of both callbacks inside the accessible `else` branch. The complete ordered patch series applies through patch 0026. Focused `amdgpu_irq.o` and `amdgpu_device.o` compilation succeeded using the available pkgrel-6 configured tree with the cumulative patched source overlaid; original changed source files, target objects/command records, and recoverable generated configuration files were restored byte-for-byte or from the matching pkgrel-6 headers payload. This does not execute callbacks or establish a concurrency exclusion invariant. Remaining DC/IP worker cancellation, direct callback access, postclose VM/fence semantics, and PM-core state are unresolved. No full candidate build or hardware transition is claimed.


### Skip per-IP interrupt-disable callbacks after access loss — patch 0027

The teardown audit continued past the new IRQ/IH drain. `amdgpu_irq_disable_all()` iterates registered interrupt sources and invokes each IP's `src->funcs->set()` callback under the IRQ lock. The common MMIO accessor guard is not proof that every callback is safe when PCI/GMUX access is uncertain. Patch 0027 adds a GMUX-only access check before the lock and callback loop; in the inaccessible state it logs and returns without calling per-IP functions. The ordinary path is unchanged.

The updated production-source test asserts the quarantine check and return precede lock acquisition and callback invocation. This closes only this function's callback dispatch. It does not prove that remaining RAS, TTM, IP/DC, audio, workqueue, fence, or PCI teardown paths are safe. No callback execution or hardware power test is claimed.

### Queued Display Core workers after access loss — patch 0028

The failed-resume review found two asynchronous DC entry paths in `amdgpu_dm_crtc.c`: the idle-optimization worker calls DC functions under `dc_lock`, and the vblank-control worker can change idle optimizations and replay/PSR state. Patch 0028 checks `amdgpu_device_skip_hw_access()` before the idle worker's DC sections and after acquiring the lock, and checks before the vblank worker's DC actions. Its guarded vblank exit still unlocks, releases the retained DC stream reference, and frees the work item.

The production-source regression verifies guard ordering and retained cleanup. The changed `amdgpu_dm_crtc.o` compiles with the cumulative source using the pinned pkgrel-6 configuration and proper AMDGPU display include flags; original source/object/command/config artifacts were restored byte-for-byte. This is not execution or race qualification. `dc_lock` serializes these workers with some DC operations, but `amdgpu_device_skip_hw_access()` is a readiness predicate, not a power-transition lock. A worker already past its check can still overlap a transition unless the transition path drains or serializes it. The cancellation/flush behavior in Display Core teardown needs a complete ordering audit, including queueing races and all other DC/IP work. Keep physical runtime PM blocked.

### Additional asynchronous Display Core work — patch 0029

The cumulative-tree workqueue inventory identified more paths that can outlive the initiating IRQ or atomic operation: `dm_handle_vmin_vmax_update()` on `system_wq`, queued `dm_handle_hpd_work()` callbacks, per-link HPD RX offload work, and HDMI HPD debounce delayed work. These paths can reach DC or callbacks that inspect/reconfigure links. Patch 0029 checks the shared GMUX access predicate before those operations, rechecks after taking the relevant HPD/DC lock where practical, and leaves stream/sink/work allocations to their existing cleanup paths.

The pinned source currently drains some queues only in late `amdgpu_dm_fini()` (`destroy_workqueue()` for vblank, DMUB HPD, HPD RX and HDCP queues; idle work has a conditional flush). This occurs after earlier `fini_hw()` KMS/IRQ/IP teardown steps. Queued-work checks reduce calls that begin after quarantine but are not a synchronization primitive: callbacks that passed the predicate can still be in DC when the device becomes inaccessible. Other callbacks, including secure-display work when configured, and queue-producer shutdown ordering still require a full lifecycle review. The production regression is static and the focused compile does not establish concurrency safety. Do not authorize physical runtime PM.

### Idle-work queued-before-running lifetime gap — patch 0030

`amdgpu_dm_idle_worker()` sets `idle_workqueue->running` from inside its callback. The old `amdgpu_dm_fini()` flushed the work only when this flag was already true. A work item can be queued but not yet executing, so the flag can still be false while the callback retains the soon-to-be-freed idle-work object. The sole visible producer is the vblank-control worker. `amdgpu_dm_fini()` destroys that producer workqueue first, then uses `WRITE_ONCE(enable, false)`, unconditionally flushes the idle work, and only then frees the workqueue object. Worker state accesses use READ_ONCE/WRITE_ONCE. The static regression checks this ordering; focused compilation of both changed objects passed.

This closes the queued-before-running free window by source ordering. It does not execute the queue/destroy race or establish a general DC power-access lock. Other system work, HPD/DMUB processing, removal callbacks, and work already past its access check still need a coherent transition barrier and runtime lifetime design.

### VMIN/VRR offload work lifetime — patch 0031

The exact cumulative source showed `schedule_dc_vmin_vmax()` allocating a work item, retaining a `dc_stream_state`, and queueing it on global `system_wq`. Its callback takes `adev->dm.dc_lock`, checks the GMUX access predicate, may call `dc_stream_adjust_vmin_vmax()`, then releases the stream and work allocations. `amdgpu_dm_fini()` destroyed private Display Core workqueues and ultimately destroyed `dc_lock`, but did not track or drain this global work item. The callback could therefore remain queued or waiting on `dc_lock` while DM teardown reached DC and mutex destruction.

Patch 0031 adds a per-device VMIN/VRR queue with normal scheduling priority and drains it at the start of `amdgpu_dm_fini()`, before DRM connector teardown, DC destruction, and `dc_lock` destruction. The queue is created after DC link capabilities are known and before DC callbacks that can start producing work. `dm_hw_fini()` unregisters DM IRQ handlers before calling `amdgpu_dm_fini()`; the `amdgpu_dm_init()` error path now does the same before unwind. The no-queue fallback releases the retained stream and work allocations. This uses ordinary workqueue ownership and preserves the source's normal-priority scheduling class.

The production-source regression verifies both teardown call orders and the queue/stream lifetime contract. Focused object compilation and ordered patch application pass. These checks do not execute interrupt/worker races. In particular, destroying this queue at final teardown is not a runtime power-transition lock; an already-running callback can still overlap independent hardware loss unless the transition path itself provides a proven quiescence barrier. That blocker remains open.

### Drain VMIN/VRR updates before Display Core suspend — patch 0032

Patch 0031 moved dynamically allocated VMIN/VRR updates to a device-owned queue and drained it at final teardown. A separate gap remained in ordinary `dm_suspend()`: after the DRM cached-state suspend, DM IRQ suspend, and HPD RX work flush, the callback set DC to D3 without draining the queued timing updates. Patch 0032 flushes `vupdate_workqueue` at that point. This lets updates queued by the final display/vblank work finish before DC power-state change. The regression checks the production function ordering.

This is a bounded improvement, not the transition barrier needed to qualify GMUX runtime PM. It does not by itself prove no producer can enqueue after the flush, serialize every already-running callback path, or cover all independent DMUB/HDCP/other system work. Those producers, callback locks, failure semantics, system sleep and physical behavior remain under review.
# DM IRQ handler table and queued-work lifetime — patch 0033

The exact pinned 6.18.67 `amdgpu_dm_irq.c` had three unsafe paths: low-context handler storage could be freed with queued work outstanding; finalization flushed list entries while the ISR could still traverse the tables, then freed them without canceling work; and the IRQ scheduler walked and modified the list without the table lock. The suspend loop also inspected list state before disabling each HPD interrupt, leaving a producer race.

Patch 0033 backports the reviewed upstream commit `0d6453fd6e17aa091da6ca24ce8b1a6dbc94b7ad`. Scheduling is serialized with list detach under `irq_handler_list_table_lock`. Individual low-context handlers are removed under the lock, then `cancel_work_sync()` runs outside the lock before freeing. Finalization splices low/high handler tables into private lists under the lock, cancels low-context work outside it, then frees both classes. HPD/HPDRX IRQ disable now precedes the existing work flush. `amdgpu_dm_irq_fini()` remains explicitly called from patch 0031's init-unwind and normal teardown paths; the upstream call-site relocation was not duplicated.

`tests/test-gmux-dm-irq-lifetime.sh` checks production source ordering only. It does not execute IRQ scheduling, handler unregister, teardown races, or hardware access. The patch applies cumulatively and `amdgpu_dm_irq.o` focused compilation passed against the retained configured build tree. IRQ and suspend concurrency remain for runtime testing and physical qualification; runtime PM remains disabled by default and is not hardware qualified.
# Legacy DCE HPD work during GMUX runtime PM and remove — patch 0034

MacBookPro11,5 uses the AMDGPU Verde/DCE6 path, whose generic `amdgpu_display_hotplug_work_func()` traverses connectors, invokes hotplug detection, and emits a DRM event from delayed work. Before patch 0034 it neither held an active-only runtime-PM usage reference nor participated in DRM's unplug critical section. Runtime suspend or `amdgpu_pci_remove()` could therefore overlap a pending/running callback.

Patch 0034 changes only GMUX mode. It enters the DRM unplug guard and calls `pm_runtime_get_if_active()`; it never resumes a suspended device. If the device is inactive or inaccessible, it exits without connector probing. The runtime-PM reference spans connector traversal and the DRM hotplug event, then is released before leaving the unplug guard. This closes the work-versus-runtime-suspend/remove window for this legacy worker while retaining the no-wake external-hotplug policy. A suspended Radeon will not process hotplug work; automatic wake remains unsupported.

The production-source regression checks these guards and release ordering, and the `amdgpu_display.o` target compiles. These checks do not execute PM/remove races. The DCE suspend path's interrupt disable and delayed-work drain remain additional protection, not a substitute for the callback's active-only reference.


# PCI bus-master cleanup after failed resume — patch 0035

The exact pinned PCI core's `pci_enable_device_flags()` increments `enable_cnt`, invokes device enable, then decrements the count on error. The `do_pci_enable_device()` failure branch releases the host-bridge enable but does not clear `PCI_COMMAND_MASTER`. This matters because `amdgpu_device_load_pci_state()` calls `pci_restore_state()` before `pci_enable_device()`, and that restore is void and can restore the saved Command register. On enable failure, AMDGPU leaves `no_hw_access` asserted and fails resume, but without explicit cleanup a restored BME bit could remain set.

Patch 0035 adds a fail-path callback only after the GMUX D0 step and live PCI identity check. It clears `PCI_COMMAND_MASTER` and reads the Command register back. A failed readback is logged and reported as an unsuccessful resume; the path does not clear the access quarantine. The successful resume ordering and ordinary PX/BOCO paths are unchanged. A failed saved-state load also enters this quiesce step, conservatively clearing any Bus Master state visible after D0. This does not verify physical rail state or GPU register safety.

The helper regression covers cleanup ordering and propagated cleanup failure with mocked callbacks. Actual PCI config write/read failure, callback execution under Linux PM-core state, and physical GPU restoration still need production-kernel and hardware qualification.

### Fence completion is not yet safe after GMUX access loss

A new exact-source check qualifies an additional blocker in `amdgpu_device_fini_hw()`. The function first quiesces host IRQ/IH work for GMUX access loss, but then still calls `amdgpu_fence_driver_hw_fini()`. That helper detects DRM unplug, skips `amdgpu_fence_wait_empty()`, and invokes `amdgpu_fence_driver_force_completion()` for each initialized ring. Force completion writes the ring's `fence_drv.cpu_addr` via `amdgpu_fence_write()`, calls `amdgpu_fence_process()` (which reads the same pointer), and only afterward deletes the fallback timer. This can touch the backing allocation after Radeon access became unknown and leaves a timer race before its deletion.

The pinned Verde UVD setup derives its fence address from the CPU pointer into the UVD firmware BO. On the pre-UVD-5 address path, `amdgpu_uvd_sw_init()` places that BO in `AMDGPU_GEM_DOMAIN_VRAM`; TTM's `amdgpu_bo_kmap()` may map an I/O-memory VRAM resource through `ttm_bo_ioremap()`. The source establishes this possible mapped-memory path, but it does not prove the physical accessibility of that mapping after GMUX removes Radeon power. Treat `cpu_addr` as unsafe after access loss.

Moving the existing force-completion call before DRM unplug is not a safe fix: the current close/remove interleaving can block in VM cleanup before `fini_hw`, and signaling fences invokes scheduler callbacks. A correct software-only completion path would first need to stop producers, cancel fallback timers, preserve scheduler and BO/fence ownership, signal/wake VM waiters without touching the ring memory, and allow normal teardown to reconcile retained jobs. This has not been implemented or compiled. The regression now checks the production fence, UVD BO, and TTM mapping path and prints this as a partial safety blocker. No powered-off hardware behavior is inferred as qualified.

### Delayed initialization IB tests during power transitions

The delayed initialization worker calls `amdgpu_ib_ring_tests()`, which submits a ring test IB. Its normal GMUX runtime-PM lifecycle is ordered: `amdgpu_device_suspend()` calls `cancel_delayed_work_sync()` before IP suspend and fence teardown; the runtime-suspend callback calls that suspend routine before requesting GMUX power-off. On resume, the delayed test is queued only after IP resume and late initialization succeed, then flushed before `amdgpu_device_resume()` returns. This makes the delayed worker an unlikely source of accesses after an orderly runtime suspend or a failed resume that exits before re-queuing it.

Removal still begins `amdgpu_device_fini_hw()` by flushing the work before setting `shutdown`. A surprise loss while a delayed IB test is already running is not serialized by the worker itself, and the flush is not a hardware transition barrier. This remains a removal/concurrency question for unexpected access loss; it is distinct from the normal checked runtime-PM sequence. `tests/test-amdgpu-delayed-init-pm-order.sh` asserts the production source ordering but does not execute the worker or race a transition.
