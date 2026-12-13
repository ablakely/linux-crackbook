# AMDGPU failed-resume file teardown audit

Source reviewed: the cumulative Linux 6.18.67 patch tree through patch 0020. This is source analysis; it is not callback execution or hardware qualification.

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
| PRT cleanup | `amdgpu_vm_prt_put()` can call `gmc_v6_0_set_prt()`. The Verde GMC implementation uses `RREG32`/`WREG32`, so a signaled fence callback can touch MMIO while the GMUX resume path has not restored readiness. |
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

### Close versus remove ordering remains unresolved

The DRM core documentation for `drm_dev_unplug()` says it synchronizes regions bracketed by `drm_dev_enter()`/`drm_dev_exit()`, then unregisters the DRM device; it does not wait for arbitrary driver callbacks that are outside those regions. The GMUX-aware `amdgpu_drm_release()` enters that critical section only around eviction-fence and userqueue-manager teardown, exits it, then calls `drm_release()`. DRM core later invokes `amdgpu_driver_postclose_kms()` from `drm_file_free()`. That postclose callback has no `drm_dev_enter()` guard and still performs CSA/seq64/VM/context cleanup. Meanwhile `amdgpu_pci_remove()` calls `drm_dev_unplug()` then `amdgpu_driver_unload_kms()`, which begins `amdgpu_device_fini_hw()` and fence/IP teardown.

Therefore the unplug ordering and fence-force-completion checks do not by themselves prove that a racing final close cannot run postclose cleanup concurrently with hardware/IP finalization. The common Verde register gate prevents guarded access while `no_hw_access` is set, but it does not serialize VM, scheduler, BO, or driver-private software teardown against IP finalization. This race is a source-review blocker, not a confirmed runtime failure. Resolve it by proving existing DRM/AMDGPU lifetime serialization or adding a narrowly scoped lifecycle contract that preserves all per-file references and software cleanup. Do not solve it by skipping postclose cleanup or by assuming the PM reference prevents PCI remove.

**Disposition:** narrow the forced-remove concern from “unreviewed MMIO and fence teardown” to “reviewed common/SI accessor quarantine and unplugged fence completion, but concurrency and full retained-resource semantics remain unqualified.” The static test does not close the overall failed-resume blocker. Do not activate runtime PM or perform a physical power transition until remaining direct-access/workqueue paths, PCI/device lifetime, callback execution or a sound exclusion invariant, and PM-core error bookkeeping are closed.

### Follow-up source trace: removal versus per-file teardown

The pinned, cumulatively patched source confirms the concurrency window and narrows what is actually racing:

1. `amdgpu_pci_remove()` attempts runtime resume, records `no_hw_access`/`gmux_hw_ready=false` on GMUX resume failure, then calls `drm_dev_unplug()` before `amdgpu_driver_unload_kms()`.
2. `drm_dev_unplug()` marks the DRM device unplugged, waits for `drm_dev_enter()` SRCU readers, and unregisters it. It does not wait for arbitrary `postclose` callbacks. In this tree, `amdgpu_drm_release()` wraps eviction-fence and userqueue-manager cleanup in that SRCU region, leaves the region, and only then calls `drm_release()`; DRM core invokes AMDGPU `postclose` from `drm_file_free()` within that later release path.
3. `amdgpu_driver_unload_kms()` calls `amdgpu_device_fini_hw()`. For Verde this flushes delayed init work, drains the TTM workqueue, marks shutdown, disables interrupts, runs fence hardware finalization, and calls early IP finalization. Those operations can overlap a final file close that enters VM, CSA, seq64, context, BO-list, and media-handle cleanup.
4. The DRM driver's final `release` callback calls `amdgpu_device_fini_sw()` only when the DRM device reference lifetime ends. An open DRM file holds a reference; its `postclose` precedes dropping that reference. This gives a lifetime ordering for final software/IP `sw_fini`, including the Verde GMC VM-manager finalizer, but does not serialize a close against the earlier `fini_hw`/early-IP teardown from PCI remove.

This distinction rules out one overly broad concern (the VM manager is not ordinarily freed before the last DRM file's `postclose`) while retaining a real unresolved overlap: `amdgpu_vm_fini()` waits on last-unlocked/TLB fences, tears down mappings and VM entities, and can invoke scheduler/BO/PRT helpers while `amdgpu_device_fini_hw()` is disabling IRQ/fence hardware and early-finalizing IP. Force-completing unplugged ring fences and suppressing guarded MMIO do not establish safe ordering for these software/hardware lifetime interactions.

| Postclose work | Source-derived dependency | Removal overlap risk | Current evidence |
|---|---|---|---|
| UVD/VCE handle cleanup | May submit close jobs; GMUX path now suppresses those submissions if resume/readiness fails | Hardware submission is excluded by the flag, but complete handle cleanup semantics under device loss are not callback-tested | Static check only |
| CSA unmap and seq64 unmap | VM/GMC state and possibly GPU mapping operations | Can overlap IP/fence shutdown; no complete unplug-safe contract demonstrated | Source review only |
| Context-manager fini and `amdgpu_vm_fini()` | Scheduler entities, fences, BO mappings, PRT, VMID/PASID bookkeeping | Fence waits or GPU-dependent cleanup can race hardware fini; MMIO guards do not serialize the software state | Source review only |
| BO-list refs and fpriv free | CPU-side refcount/object release | Must still occur exactly once; skipping postclose is not safe | Normal close path reviewed, forced-remove concurrency unqualified |
| Eviction-fence and userqueue-manager fini in `.release` | Occurs before `drm_release()` and is currently conditional on successful `drm_dev_enter()` | After unplug the condition fails, so this cleanup is skipped before postclose proceeds; whether later shutdown reconciles every resource is not established | Static path check only |

No patch is justified yet. Wrapping all postclose work in `drm_dev_enter()` and returning when unplugged would leak per-file resources. A mutex held only around postclose and `fini_hw` would serialize execution but would not make a late postclose safe after hardware finalization. A correct change needs either a verified AMDGPU/DRM lifetime invariant that keeps the required cleanup facilities alive through every outstanding file close, or an explicit device-loss cleanup path that safely reconciles per-file objects before IP teardown and remains idempotent with ordinary `postclose`. This requires production-path concurrency/fault testing; static source assertions cannot qualify it. Keep runtime PM and failed-resume activation blocked until this contract is implemented and tested.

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
