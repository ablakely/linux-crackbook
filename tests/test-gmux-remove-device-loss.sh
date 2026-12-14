#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/kunit-source}
drv=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c
kms=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_kms.c
device=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_device.c
fence=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_fence.c
si=$tree/drivers/gpu/drm/amd/amdgpu/si.c
macros=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu.h
amdgpu_header=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu.h
drm_drv=$tree/drivers/gpu/drm/drm_drv.c
drm_file=$tree/drivers/gpu/drm/drm_file.c
drm_client_event=$tree/drivers/gpu/drm/drm_client_event.c
drm_fbdev_client=$tree/drivers/gpu/drm/clients/drm_fbdev_client.c
drm_fb_helper=$tree/drivers/gpu/drm/drm_fb_helper.c
drm_client_modeset=$tree/drivers/gpu/drm/drm_client_modeset.c
vm=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_vm.c
vm_gmc=$tree/drivers/gpu/drm/amd/amdgpu/gmc_v7_0.c
userq=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_userq.c
dm=$tree/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
dm_irq=$tree/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c
dc=$tree/drivers/gpu/drm/amd/display/dc/core/dc.c
mode_config=$tree/drivers/gpu/drm/drm_mode_config.c
csa=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_csa.c
seq64=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_seq64.c
object=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_object.c
ttm_util=$tree/drivers/gpu/drm/ttm/ttm_bo_util.c
vce=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_vce.c
uvd=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_uvd.c
irq=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_irq.c
irq_header=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_irq.h
sched=$tree/drivers/gpu/drm/scheduler/sched_main.c
job=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_job.c
for file in "$drv" "$kms" "$device" "$fence" "$si" "$macros" "$drm_drv" "$drm_file" "$drm_client_event" "$drm_fbdev_client" "$drm_fb_helper" "$drm_client_modeset" "$vm" "$vm_gmc" "$userq" "$dm" "$dm_irq" "$dc" "$mode_config" "$csa" "$seq64" "$object" "$ttm_util" "$vce" "$uvd" "$irq" "$irq_header" "$sched" "$job"; do
	[[ -s $file ]] || { echo "required production source missing: $file" >&2; exit 2; }
done

python3 - "$drv" "$kms" "$device" "$fence" "$si" "$macros" "$drm_drv" "$drm_file" "$drm_client_event" "$drm_fbdev_client" "$drm_fb_helper" "$drm_client_modeset" "$vm" "$vm_gmc" "$userq" "$dm" "$dm_irq" "$dc" "$mode_config" "$amdgpu_header" "$csa" "$seq64" "$object" "$ttm_util" "$vce" "$uvd" "$irq" "$irq_header" "$sched" "$job" <<'PY'
from pathlib import Path
import re
import sys

drv, kms, device, fence, si, macros, drm_drv, drm_file, drm_client_event, drm_fbdev_client, drm_fb_helper, drm_client_modeset, vm, vm_gmc, userq, dm, dm_irq, dc, mode_config, amdgpu_header, csa, seq64, object_source, ttm_util, vce, uvd, irq, irq_header, scheduler, job_source = \
    (Path(p).read_text() for p in sys.argv[1:])

remove_start = drv.index("amdgpu_pci_remove(struct pci_dev *pdev)")
remove_end = drv.index("static void\namdgpu_pci_shutdown", remove_start)
remove = drv[remove_start:remove_end]
assert "pm_runtime_resume_and_get(dev->dev)" in remove
lost = remove.index("gmux_access_lost = true;")
assert remove.index("adev->no_hw_access = true;", lost - 250) < remove.index("drm_dev_unplug(dev);", lost)
assert remove.index("drm_dev_unplug(dev);") < remove.index("amdgpu_driver_unload_kms(dev);")
assert "if (!gmux_access_lost)" in remove
assert "skipping PCI config/transaction access during remove" in remove
assert remove.index("amdgpu_driver_unload_kms(dev);") < remove.index("pci_disable_device(pdev);")
assert remove.index("pci_disable_device(pdev);") < remove.index("complete_all(&adev->gmux_remove_done);")
assert remove.index("WRITE_ONCE(adev->no_hw_access, true);") < remove.index("complete_all(&adev->gmux_remove_done);")
assert remove.index("complete_all(&adev->gmux_remove_done);") < remove.rindex("}")

unload_start = kms.index("void amdgpu_driver_unload_kms(")
unload_end = kms.index("void amdgpu_register_gpu_instance", unload_start)
assert "amdgpu_device_fini_hw(adev);" in kms[unload_start:unload_end]

fini_start = device.index("void amdgpu_device_fini_hw(")
fini_end = device.index("void amdgpu_device_fini_sw(", fini_start)
fini = device[fini_start:fini_end]
assert "amdgpu_fence_driver_hw_fini(adev);" in fini

fence_start = fence.index("void amdgpu_fence_driver_hw_fini(")
fence_end = fence.index("/* Will either stop", fence_start)
fini_fence = fence[fence_start:fence_end]
assert "!drm_dev_is_unplugged(adev_to_drm(adev))" in fini_fence
assert "amdgpu_fence_driver_force_completion(ring, NULL);" in fini_fence

# Quarantine IH register reads and drain IRQ/work callbacks before IP teardown
# removes registered display handlers.
assert fini.index("amdgpu_irq_quiesce(adev);") < fini.index("amdgpu_irq_disable_all(adev);")
assert fini.index("amdgpu_irq_quiesce(adev);") < fini.index("amdgpu_device_ip_fini_early(adev);")
quarantine_branch = fini.index("if (adev->pm.rpm_mode == AMDGPU_RUNPM_GMUX &&")
quiesce = fini.index("amdgpu_irq_quiesce(adev);", quarantine_branch)
pg_ungate = fini.index("amdgpu_device_set_pg_state(adev, AMD_PG_STATE_UNGATE);")
cg_ungate = fini.index("amdgpu_device_set_cg_state(adev, AMD_CG_STATE_UNGATE);")
assert quiesce < pg_ungate < cg_ungate
assert fini.rfind("} else {", quarantine_branch, pg_ungate) != -1
assert fini.index("amdgpu_device_skip_hw_access(adev)", quarantine_branch) < quiesce

skip_start = device.index("bool amdgpu_device_skip_hw_access(")
skip_end = device.index("uint32_t amdgpu_device_rreg(", skip_start)
skip = device[skip_start:skip_end]
assert "adev->no_hw_access" in skip
rreg_start = device.index("uint32_t amdgpu_device_rreg(")
rreg_end = device.index("uint8_t amdgpu_mm_rreg8(", rreg_start)
assert "amdgpu_device_skip_hw_access(adev)" in device[rreg_start:rreg_end]
wreg_start = device.index("void amdgpu_device_wreg(")
wreg_end = device.index("void amdgpu_mm_wreg_mmio_rlc(", wreg_start)
assert "amdgpu_device_skip_hw_access(adev)" in device[wreg_start:wreg_end]

# Verde's indirect accessors use the common guarded RREG32/WREG32 primitives;
# a direct readl/writel in one would bypass the no_hw_access quarantine.
def function_body(source, signature):
    start = source.index(signature)
    opening = source.index("{", start)
    depth = 0
    for pos in range(opening, len(source)):
        if source[pos] == "{":
            depth += 1
        elif source[pos] == "}":
            depth -= 1
            if depth == 0:
                return source[opening:pos + 1]
    raise AssertionError(f"unterminated function: {signature}")

fence_hw_fini = function_body(fence, "void amdgpu_fence_driver_hw_fini(")
force_completion = function_body(fence, "void amdgpu_fence_driver_force_completion(")
assert fence_hw_fini.index("amdgpu_fence_driver_force_completion(ring, NULL)") < fence_hw_fini.index("timer_delete_sync(&ring->fence_drv.fallback_timer)")
assert "amdgpu_fence_write(ring" in force_completion
assert "amdgpu_fence_process(ring)" in force_completion
fence_write = function_body(fence, "static void amdgpu_fence_write(")
assert "drv->cpu_addr" in fence_write
uvd_init = function_body(uvd, "int amdgpu_uvd_sw_init(")
assert "adev->uvd.address_64_bit =" in uvd_init
assert "vcpu_bo_domain = AMDGPU_GEM_DOMAIN_VRAM" in uvd_init
assert "vcpu_bo_domain |= AMDGPU_GEM_DOMAIN_GTT" in uvd_init
assert "amdgpu_bo_create_kernel(adev, bo_size" in uvd_init
bo_kmap = function_body(object_source, "int amdgpu_bo_kmap(")
assert "ttm_bo_kmap(&bo->tbo" in bo_kmap
ttm_kmap = function_body(ttm_util, "int ttm_bo_kmap(")
assert "if (!res->bus.is_iomem)" in ttm_kmap
assert "ttm_bo_ioremap(bo, offset, size, map)" in ttm_kmap

# The pinned scheduler teardown is not a safe lost-hardware cancellation path:
# stop() can wait for a hardware-dependent finished fence, fini() only drains
# pending jobs when cancel_job exists, and the AMDGPU backend has no callback.
stop_sched = function_body(scheduler, "void drm_sched_stop(")
assert "dma_fence_wait(&s_job->s_fence->finished, false)" in stop_sched
fini_sched = function_body(scheduler, "void drm_sched_fini(")
assert "if (sched->ops->cancel_job)" in fini_sched
cancel_rest = function_body(scheduler, "static void drm_sched_cancel_remaining_jobs(")
assert "sched->ops->cancel_job(job)" in cancel_rest
amdgpu_ops = job_source[job_source.index("const struct drm_sched_backend_ops amdgpu_sched_ops ="):]
amdgpu_ops = amdgpu_ops[:amdgpu_ops.index("};")]
assert ".run_job = amdgpu_job_run" in amdgpu_ops
assert ".free_job = amdgpu_job_free_cb" in amdgpu_ops
assert ".cancel_job" not in amdgpu_ops

stop_all = function_body(job_source, "void amdgpu_job_stop_all_jobs_on_sched(")
assert "dma_fence_signal(&s_fence->finished)" in stop_all
assert "drm_sched_stop(" not in stop_all
assert "drm_sched_wqueue_stop(" not in stop_all
assert "cancel_work_sync" not in stop_all


irq_entry = function_body(irq, "static irqreturn_t amdgpu_irq_handler(")
assert irq_entry.index("amdgpu_device_skip_hw_access(adev)") < irq_entry.index("amdgpu_ih_process(")
for signature in ("static void amdgpu_irq_handle_ih1(",
                 "static void amdgpu_irq_handle_ih2(",
                 "static void amdgpu_irq_handle_ih_soft("):
    worker = function_body(irq, signature)
    assert worker.index("amdgpu_device_skip_hw_access(adev)") < worker.index("amdgpu_ih_process(")
quiesce = function_body(irq, "void amdgpu_irq_quiesce(")
assert quiesce.index("synchronize_irq(") < quiesce.index("cancel_work_sync(&adev->irq.ih1_work)")
assert quiesce.index("cancel_work_sync(&adev->irq.ih1_work)") < quiesce.index("cancel_work_sync(&adev->irq.ih_soft_work)")
assert "void amdgpu_irq_quiesce(struct amdgpu_device *adev);" in irq_header
disable_all = function_body(irq, "void amdgpu_irq_disable_all(")
assert disable_all.index("amdgpu_device_skip_hw_access(adev)") < disable_all.index("spin_lock_irqsave(")
assert disable_all.index("return;") < disable_all.index("src->funcs->set(")
assert "skipping interrupt disable callbacks" in disable_all

for name in ("si_pcie_rreg", "si_pcie_wreg", "si_pciep_rreg", "si_pciep_wreg",
             "si_smc_rreg", "si_smc_wreg", "si_uvd_ctx_rreg", "si_uvd_ctx_wreg"):
    body = function_body(si, f"static u32 {name}(") if name.endswith("rreg") else \
           function_body(si, f"static void {name}(")
    assert "RREG32(" in body or "WREG32(" in body, name
    assert not any(token in body for token in ("readl(", "writel(", "readl_relaxed(", "writel_relaxed(")), name

assert "#define RREG32(reg) amdgpu_device_rreg(adev, (reg), 0)" in macros
assert "#define WREG32(reg, v) amdgpu_device_wreg(adev, (reg), (v), 0)" in macros

postclose_start = kms.index("void amdgpu_driver_postclose_kms(")
postclose_end = kms.index("void amdgpu_driver_release_kms(", postclose_start)
postclose = kms[postclose_start:postclose_end]
assert "amdgpu_unmap_static_csa" in postclose
assert "amdgpu_seq64_unmap" in postclose
assert "amdgpu_vm_fini(adev, &fpriv->vm)" in postclose
assert "drm_dev_enter(" not in postclose
prt_fini = function_body(vm, "static void amdgpu_vm_prt_fini(")
prt_callback = function_body(vm, "static void amdgpu_vm_prt_cb(")
assert "amdgpu_vm_add_prt_cb(adev, fence)" in prt_fini
assert "amdgpu_vm_prt_put(cb->adev)" in prt_callback
prt_set = function_body(vm_gmc, "static void gmc_v7_0_set_prt(")
assert "RREG32(mmVM_PRT_CNTL)" in prt_set and "WREG32(mmVM_PRT_CNTL, tmp)" in prt_set
assert not any(token in prt_set for token in ("readl(", "writel(", "readl_relaxed(", "writel_relaxed("))

release_start = drv.index("static int amdgpu_drm_release(")
release_end = drv.index("static const struct file_operations amdgpu_driver_kms_fops", release_start)
release = drv[release_start:release_end]
assert "wait_for_completion(&adev->gmux_remove_done);" in release
assert "entered = drm_dev_enter(dev, &idx);" in release
assert release.index("r = drm_release(inode, filp);") < release.index("drm_dev_exit(idx);", release.index("r = drm_release(inode, filp);"))
assert release.index("drm_dev_enter(dev, &idx)") < release.index("wait_for_completion(&adev->gmux_remove_done);")
gmux_release = release[release.index("if (gmux) {"):]
assert gmux_release.index("if (!entered)") < gmux_release.index("wait_for_completion(&adev->gmux_remove_done);")
assert gmux_release.index("wait_for_completion(&adev->gmux_remove_done);") < gmux_release.index("r = drm_release(inode, filp);")
assert gmux_release.index("r = drm_release(inode, filp);") < gmux_release.index("drm_dev_exit(idx);")
assert "if (fpriv && (entered || gmux))" in release
assert "r = drm_release(inode, filp);" in release
device_init = function_body(device, "int amdgpu_device_init(struct amdgpu_device *adev,")
assert "init_completion(&adev->gmux_remove_done);" in device_init
assert "struct completion\tgmux_remove_done;" in amdgpu_header

unplug_start = drm_drv.index("void drm_dev_unplug(struct drm_device *dev)")
unplug_end = drm_drv.index("EXPORT_SYMBOL(drm_dev_unplug);", unplug_start)
unplug = drm_drv[unplug_start:unplug_end]
assert unplug.index("drm_dev_synchronize_unplug(dev);") < unplug.index("drm_dev_unregister(dev);")
sync_unplug = function_body(drm_drv, "static void drm_dev_synchronize_unplug(")
assert sync_unplug.index("dev->unplugged = true;") < sync_unplug.index("synchronize_srcu(&drm_unplug_srcu);")
file_free = function_body(drm_file, "void drm_file_free(struct drm_file *file)")
assert "dev->driver->postclose(dev, file);" in file_free
lastclose = function_body(drm_file, "static void drm_lastclose(struct drm_device *dev)")
assert "drm_client_dev_restore(dev, false);" in lastclose
restore_dispatch = function_body(drm_client_event, "void drm_client_dev_restore(")
assert "client->funcs->restore(client, force)" in restore_dispatch
fbdev_restore = function_body(drm_fbdev_client, "static int drm_fbdev_client_restore(")
assert "drm_fb_helper_restore_fbdev_mode_unlocked(fb_helper, force);" in fbdev_restore
fb_restore = function_body(drm_fb_helper, "__drm_fb_helper_restore_fbdev_mode_unlocked(")
assert "drm_client_modeset_commit(&fb_helper->client)" in fb_restore
client_commit = function_body(drm_client_modeset, "int drm_client_modeset_commit(struct drm_client_dev *client)")
assert "drm_client_modeset_commit_locked(client)" in client_commit
client_commit_locked = function_body(drm_client_modeset, "int drm_client_modeset_commit_locked(")
assert "drm_client_modeset_commit_atomic(client, true, false)" in client_commit_locked
dm_commit_tail = function_body(dm, "static void amdgpu_dm_atomic_commit_tail(")
fbdev_restore_unprotected = "amdgpu_device_skip_hw_access" not in dm_commit_tail

assert "dma_fence_wait(vm->last_unlocked, false);" in vm
assert "dma_fence_wait(vm->last_tlb_flush, false);" in vm
assert "gmc_v7_0_set_prt" in vm_gmc and "RREG32(mmVM_PRT_CNTL)" in vm_gmc

# Close-time CSA and seq64 cleanup manipulate VM bookkeeping; they do not
# submit replacement page-table jobs after the remove completion gate opens.
csa_unmap = function_body(csa, "int amdgpu_unmap_static_csa(")
assert "amdgpu_vm_bo_unmap(adev, bo_va, csa_addr)" in csa_unmap
assert "amdgpu_vm_bo_del(adev, bo_va)" in csa_unmap
assert not any(token in csa_unmap for token in ("amdgpu_vm_update_range(", "amdgpu_ib_schedule(", "amdgpu_job_submit("))
seq64_unmap = function_body(seq64, "void amdgpu_seq64_unmap(")
assert "amdgpu_vm_bo_del(adev, fpriv->seq64_va)" in seq64_unmap
assert not any(token in seq64_unmap for token in ("amdgpu_vm_update_range(", "amdgpu_ib_schedule(", "amdgpu_job_submit("))
vm_bo_del = function_body(vm, "void amdgpu_vm_bo_del(")
assert "list_add(&mapping->list, &vm->freed)" in vm_bo_del
assert not any(token in vm_bo_del for token in ("RREG32(", "WREG32(", "amdgpu_ib_schedule(", "amdgpu_job_submit("))
vm_fini = function_body(vm, "void amdgpu_vm_fini(")
assert vm_fini.index("dma_fence_wait(vm->last_unlocked") < vm_fini.index("amdgpu_vm_pt_free_root(")
assert vm_fini.index("dma_fence_wait(vm->last_tlb_flush") < vm_fini.index("amdgpu_vm_pt_free_root(")
assert fini.index("amdgpu_fence_driver_hw_fini(adev);") < fini.index("amdgpu_device_ip_fini_early(adev);")
for source, signature in ((uvd, "void amdgpu_uvd_free_handles("),
                          (vce, "void amdgpu_vce_free_handles(")):
    cleanup = function_body(source, signature)
    assert "if (hw_access_allowed)" in cleanup

# The new upstream unplug proposal addresses AMDGPU user queues. Verify that
# this qualified CHIP_VERDE source has no SI user-queue engines registered.
assert "userq_funcs[" not in si
mask_start = userq.index("u32 amdgpu_userq_get_supported_ip_mask(")
mask_end = userq.index("static int amdgpu_userq_buffer_va_list_add", mask_start)
mask_fn = userq[mask_start:mask_end]
assert "if (adev->userq_funcs[i])" in mask_fn
assert "userq_ip_mask |= (1 << i);" in mask_fn

# A failed GMUX resume marks the device inaccessible before remove. The
# teardown guard must be checked before either KMS shutdown helper, while the
# ordinary hardware-ready path must retain its existing behavior.
assert "if (adev->mode_info.mode_config_initialized)" in fini
mode_start = fini.index("if (adev->mode_info.mode_config_initialized)")
mode_end = fini.index("amdgpu_fence_driver_hw_fini(adev);", mode_start)
mode_shutdown = fini[mode_start:mode_end]
assert mode_shutdown.index("amdgpu_device_skip_hw_access(adev)") < mode_shutdown.index("drm_helper_force_disable_all(")
assert mode_shutdown.index("amdgpu_device_skip_hw_access(adev)") < mode_shutdown.index("drm_atomic_helper_shutdown(")
assert "GPU access unavailable; skipping KMS hardware shutdown" in mode_shutdown
assert "drm_helper_force_disable_all(adev_to_drm(adev));" in mode_shutdown
assert "drm_atomic_helper_shutdown(adev_to_drm(adev));" in mode_shutdown
dm_commit_start = dm.index("static void amdgpu_dm_atomic_commit_tail(struct drm_atomic_state *state)")
dm_commit_end = dm.index("static int amdgpu_dm_atomic_setup_commit", dm_commit_start)
dm_commit = dm[dm_commit_start:dm_commit_end]
assert "dc_commit_streams" in dm_commit or "amdgpu_dm_commit_streams" in dm_commit
assert "no_hw_access" not in dm_commit

# The failed-resume path skips the atomic KMS shutdown call. It still reaches
# display IP finalization, so keep its IRQ callbacks individually guarded and
# do not claim the complete DM/IP fini path is hardware-independent.
dm_hw_fini_start = dm.index("static int dm_hw_fini(struct amdgpu_ip_block *ip_block)")
dm_hw_fini_end = dm.index("static void dm_gpureset_toggle_interrupts", dm_hw_fini_start)
dm_hw_fini = dm[dm_hw_fini_start:dm_hw_fini_end]
assert "amdgpu_dm_hpd_fini(adev);" in dm_hw_fini
assert "amdgpu_dm_irq_fini(adev);" in dm_hw_fini
assert "amdgpu_dm_fini(adev);" in dm_hw_fini
hpd_fini_start = dm_irq.index("void amdgpu_dm_hpd_fini(struct amdgpu_device *adev)")
hpd_fini = function_body(dm_irq, "void amdgpu_dm_hpd_fini(struct amdgpu_device *adev)")
assert "amdgpu_irq_put(" in hpd_fini
assert "amdgpu_dm_irq_set(" in hpd_fini
irq_set = function_body(dm_irq, "bool amdgpu_dm_irq_set(struct amdgpu_device *adev,")
assert "dc_interrupt_set(adev->dm.dc, src, enable)" in irq_set
assert irq_set.index("amdgpu_device_skip_hw_access(adev)") < irq_set.index("dc_interrupt_set(")
irq_ack = function_body(dm_irq, "void amdgpu_dm_irq_ack(struct amdgpu_device *adev,")
assert irq_ack.index("amdgpu_device_skip_hw_access(adev)") < irq_ack.index("dc_interrupt_ack(")
irq_handler = function_body(dm_irq, "static int amdgpu_dm_irq_handler(")
assert irq_handler.index("amdgpu_device_skip_hw_access(adev)") < irq_handler.index("dc_interrupt_to_irq_source(")
irq_work = function_body(dm_irq, "static void dm_irq_work_func(")
assert irq_work.index("amdgpu_device_skip_hw_access(handler_data->dm->adev)") < irq_work.index("handler_data->handler(")
dc_destruct = function_body(dc, "static void dc_destruct(struct dc *dc)")
assert "link_enc_cfg_init(dc, dc->current_state)" in dc_destruct
mode_init = function_body(mode_config, "int drmm_mode_config_init(struct drm_device *dev)")
mode_init_flat = re.sub(r"\s+", " ", mode_init)
assert "drmm_add_action_or_reset(dev, drm_mode_config_init_release, NULL)" in mode_init_flat
assert mode_init.index("drmm_add_action_or_reset") > mode_init.index("drm_mode_create_standard_properties")
cleanup = function_body(mode_config, "void drm_mode_config_cleanup(struct drm_device *dev)")
for release in ("encoder->funcs->destroy(encoder)", "drm_connector_put(connector)",
                "flush_work(&dev->mode_config.connector_free_work)",
                "plane->funcs->destroy(plane)", "crtc->funcs->destroy(crtc)",
                "drm_property_blob_put(blob)", "drm_framebuffer_free(&fb->base.refcount)"):
    assert release in cleanup, release

print("PASS: failed-resume remove ordering and GMUX release SRCU/completion barrier precede finalization")
print("PASS: pinned drm_lastclose -> fbdev restore -> AMDGPU atomic commit path is traced")
if fbdev_restore_unprotected:
    print("PARTIAL: amdgpu_dm_atomic_commit_tail has no GMUX no-hardware-access guard for a lastclose restore before unplug")
else:
    print("PASS: AMDGPU atomic commit tail has an explicit GMUX access-loss guard")
print("PASS: GMUX access-loss IRQ/IH work is drained and per-IP interrupt callbacks are skipped before teardown")
print("PASS: CSA/seq64/VM mapping-unlink helpers do not submit replacement GPU jobs")
print("PARTIAL: close/remove can deadlock on VM fences before fini_hw; its later force-completion path is not safe to move earlier without scheduler and backing-memory lifetime proof")
print("PARTIAL: GMUX access-loss fini_hw still uses fence cpu_addr in force_completion before deleting the fallback timer; Verde UVD fences can map VRAM through TTM I/O mapping")
print("PARTIAL: DRM scheduler stop waits for hardware-dependent job completion; fini cancels pending jobs only with backend cancel_job, which AMDGPU does not provide. Emergency reset fence signaling is not a teardown/cancellation barrier")
print("PASS: pinned SI/CHIP_VERDE source registers no AMDGPU user-queue engine; the recent upstream userq-unplug crash path is not reachable on this target")
print("PARTIAL: HPD/DM IRQ disable and dispatch return before DC register accesses when hardware is inaccessible")
print("PARTIAL: DRM mode-config cleanup remains managed and runs at final DRM release; this does not prove every AMDGPU postclose/IP teardown path is safe")
print("PARTIAL: source assertions cover ordering only; they do not execute close/removal concurrency or real GPU fences")
PY
