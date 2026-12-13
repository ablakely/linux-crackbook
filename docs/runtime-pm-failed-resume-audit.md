# AMDGPU failed-resume file teardown audit

Source reviewed: the cumulative Linux 6.18.67 patch tree through patch 0017. This is source analysis; it is not callback execution or hardware qualification.

## Close call path

`amdgpu_drm_fops.release` calls `amdgpu_drm_release()` before DRM's `drm_release()` invokes the driver's `postclose` callback.

1. `amdgpu_drm_release()` obtains `fpriv` from `drm_file::driver_priv`, enters the DRM device lifetime guard, marks the eviction-fence manager as closing, flushes its delayed work, and waits unbounded for the manager fence. It then calls `amdgpu_userq_mgr_fini()`, which cancels resume work, waits each queue's last fence, unmaps queue helpers, frees queue objects, and removes the manager from the device list.
2. `drm_release()` then invokes `amdgpu_driver_postclose_kms()`. For GMUX mode, this tries `pm_runtime_resume_and_get()`. Patch 0015 suppresses UVD/VCE close-job submission if resume fails, but it continues into the rest of cleanup.
3. CSA unmap calls VM BO unmap/delete. seq64 unmap removes its VM BO. The root BO and PRT VA are reserved and deleted. Context teardown destroys scheduler entities. VM teardown waits without a timeout on `last_unlocked` and `last_tlb_flush`, processes deferred mappings and PRT state, frees the page-table root, releases VMIDs and BO references, and frees the per-file VA tree and fences.
4. BO-list teardown drops the remaining per-file references. BO final release may enter TTM/GART/VRAM cleanup. The close path has no error return that can keep the DRM file alive for a future retry.

## Hardware and lifetime assessment

| Operation | Finding after resume failure |
| --- | --- |
| `amdgpu_drm_release()` eviction-fence flush/wait | A wait can block on a fence whose producer is hardware-dependent. `drm_dev_enter()` guards DRM object lifetime; it does not power the GPU or prove MMIO access safe. |
| Userqueue teardown | Wait, unmap, and cleanup may depend on the scheduler/GPU. Runtime idle rejects a device with any userqueue in its manager list, but the release helper itself does not acquire a runtime-PM reference. |
| UVD/VCE file-handle close jobs | Patch 0015 gates job submission when resume failed. This avoids one known unsafe submission path only. |
| CSA and seq64 VM unlink | VM/BO software lists are changed, but CSA unmap can issue a VM update and seq64 deletion can release BO resources. The full underlying update/TTM path has not been proven hardware-independent. |
| Context/scheduler teardown | Scheduler entity destruction can wait for jobs/fences; no bounded, device-lost-specific close contract is established here. |
| VM fence waits | `amdgpu_vm_fini()` uses unbounded `dma_fence_wait()` on last-unlocked and TLB-flush fences. Runtime suspend drains rings before power removal, but that invariant does not prove every per-VM software/fence path is complete after failed resume. |
| PRT cleanup | `amdgpu_vm_prt_put()` can call `gmc_v6_0_set_prt()`. The Verde GMC implementation uses `RREG32`/`WREG32`, so a signaled fence callback can touch MMIO while the GMUX resume path has not restored readiness. |
| BO, DMA-BUF, PASID, and page-table cleanup | Reference release and software metadata teardown are necessary to avoid leaks, but relocation, eviction, mapping updates, fences, and BO finalization are not established as CPU-only. Blindly skipping all cleanup would leave live references and mappings. |
| Device removal | The GMUX remove path marks no-hardware-access on failed resume and skips selected PCI/MMIO operations, but it does not establish that this per-file cleanup can be discarded or safely freed. |

## Required contract and current blocker

The current implementation has no safe failed-resume postclose contract. A correct fix must preserve the `fpriv`, BO/fence/VM references, userqueue state, scheduler entities, and device lifetime until cleanup can run after a verified resume, or use an existing AMDGPU device-loss teardown path that proves each resource is safe to release without MMIO, GPU work, or unbounded hardware fence waits. It must also handle final device removal when resume never succeeds. The `drm_file` cannot simply be retained or freed casually: the userqueue manager stores a `drm_file *`, and close processing precedes `postclose`.

No cleanup is skipped or deferred by this checkpoint. Patch 0015's UVD/VCE guard is insufficient. The runtime PM option must not be physically activated until a lifecycle-safe design covers both `.release` and `postclose`, PM references, pending work/fences, device removal, and complete object ownership. A standalone state simulation would not qualify this production path.

## Independent suspend rollback defect fixed

The cumulative source also returned success from the GMUX runtime-suspend callback when the PCI D3hot transition failed and the driver's rollback failed. That could tell switcheroo and the PM core that suspension completed despite the driver being quarantined. Patch 0017 changes the result to the original transition error, preserving the existing not-ready/no-hardware-access quarantine and preventing the switcheroo layer from treating the callback as a successful suspend. A source regression checks this production branch; runtime PM behavior remains unexecuted.
