#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/patch-validation}
drv=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c
kms=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_kms.c
device=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_device.c
fence=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_fence.c
si=$tree/drivers/gpu/drm/amd/amdgpu/si.c
macros=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu.h
drm_drv=$tree/drivers/gpu/drm/drm_drv.c
drm_file=$tree/drivers/gpu/drm/drm_file.c
vm=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_vm.c
vm_gmc=$tree/drivers/gpu/drm/amd/amdgpu/gmc_v7_0.c
for file in "$drv" "$kms" "$device" "$fence" "$si" "$macros" "$drm_drv" "$drm_file" "$vm" "$vm_gmc"; do
	[[ -s $file ]] || { echo "required production source missing: $file" >&2; exit 2; }
done

python3 - "$drv" "$kms" "$device" "$fence" "$si" "$macros" "$drm_drv" "$drm_file" "$vm" "$vm_gmc" <<'PY'
from pathlib import Path
import sys

drv, kms, device, fence, si, macros, drm_drv, drm_file, vm, vm_gmc = \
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

release_start = drv.index("static int amdgpu_drm_release(")
release_end = drv.index("static const struct file_operations amdgpu_driver_kms_fops", release_start)
release = drv[release_start:release_end]
assert "drm_dev_enter(dev, &idx)" in release
assert "drm_dev_exit(idx);" in release
assert "return drm_release(inode, filp);" in release
assert release.index("drm_dev_exit(idx);") < release.index("return drm_release(inode, filp);")

unplug_start = drm_drv.index("void drm_dev_unplug(struct drm_device *dev)")
unplug_end = drm_drv.index("EXPORT_SYMBOL(drm_dev_unplug);", unplug_start)
unplug = drm_drv[unplug_start:unplug_end]
assert unplug.index("drm_dev_synchronize_unplug(dev);") < unplug.index("drm_dev_unregister(dev);")
file_free = function_body(drm_file, "void drm_file_free(struct drm_file *file)")
assert "dev->driver->postclose(dev, file);" in file_free

assert "dma_fence_wait(vm->last_unlocked, false);" in vm
assert "dma_fence_wait(vm->last_tlb_flush, false);" in vm
assert "gmc_v7_0_set_prt" in vm_gmc and "RREG32(mmVM_PRT_CNTL)" in vm_gmc

print("PASS: failed-resume remove ordering, fence completion, and common MMIO quarantine are wired")
print("REVIEW BLOCKER: postclose VM/CSA/seq64 cleanup runs after the release unplug guard and is not synchronized against concurrent KMS/IP finalization")
PY
