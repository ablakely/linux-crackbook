#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/patch-validation}
python3 - "$tree" <<'PY'
from pathlib import Path
import sys

root = Path(sys.argv[1])
source = root / "drivers/gpu/drm/amd/amdgpu/amdgpu_device.c"
header = root / "drivers/gpu/drm/amd/amdgpu/amdgpu.h"
assert source.is_file() and header.is_file(), "cumulative AMDGPU source missing"
s = source.read_text()
h = header.read_text()

def function(start, end):
    begin = s.index(start)
    finish = s.index(end, begin)
    return s[begin:finish]

phase1 = function("static int amdgpu_device_ip_suspend_phase1(",
                  "/**\n * amdgpu_device_ip_suspend_phase2")
failed_callback = phase1.index("r = amdgpu_ip_block_suspend(&adev->ip_blocks[i]);")
failed_mark = phase1.index("adev->ip_blocks[i].status.hw = false;", failed_callback)
failed_return = phase1.index("return r;", failed_mark)
assert failed_callback < failed_mark < failed_return
assert "adev->pm.rpm_mode == AMDGPU_RUNPM_GMUX" in phase1[failed_callback:failed_return]

phase2 = function("static int amdgpu_device_ip_suspend_phase2(",
                  "/**\n * amdgpu_device_ip_suspend -")
callback = phase2.index("r = amdgpu_ip_block_suspend(&adev->ip_blocks[i]);")
mark = phase2.index("adev->ip_blocks[i].status.hw = false;", callback)
propagate = phase2.index("if (r && adev->pm.rpm_mode == AMDGPU_RUNPM_GMUX)", mark)
return_error = phase2.index("return r;", propagate)
assert callback < mark < propagate < return_error

suspend = function("int amdgpu_device_suspend(", "static inline int amdgpu_virt_resume")
phase1_call = suspend.index("r = amdgpu_device_ip_suspend_phase1(adev);")
phase1_guard = suspend.index("if (r && adev->pm.rpm_mode == AMDGPU_RUNPM_GMUX)", phase1_call)
kfd_suspend = suspend.index("amdgpu_amdkfd_suspend", phase1_guard)
assert phase1_call < phase1_guard < kfd_suspend
fence_fini = suspend.index("amdgpu_fence_driver_hw_fini(adev);")
fence_mark = suspend.index("adev->fence_hw_suspended = true;", fence_fini)
phase2_call = suspend.index("r = amdgpu_device_ip_suspend_phase2(adev);", fence_mark)
phase2_guard = suspend.index("if (r && adev->pm.rpm_mode == AMDGPU_RUNPM_GMUX)", phase2_call)
assert fence_fini < fence_mark < phase2_call < phase2_guard

resume = function("static int amdgpu_device_ip_resume(", "static void amdgpu_device_detect_sriov_bios")
assert "if (adev->fence_hw_suspended)" in resume
assert resume.index("amdgpu_fence_driver_hw_init(adev);") < resume.index("adev->fence_hw_suspended = false;")
assert "bool\t\t\t\tfence_hw_suspended;" in h

switcheroo = function("static void amdgpu_switcheroo_set_state(",
                      "static const struct vga_switcheroo_client_ops")
assert switcheroo.index("state == VGA_SWITCHEROO_OFF") < switcheroo.index("pci_set_power_state(pdev, PCI_D3cold)")
assert "refusing switcheroo power-off while GMUX runtime PM is active" in switcheroo
can_switch = function("static bool amdgpu_switcheroo_can_switch(",
                      "static const struct vga_switcheroo_client_ops")
assert "if (adev->pm.rpm_mode == AMDGPU_RUNPM_GMUX)\n\t\treturn false;" in can_switch
print("PASS: GMUX suspend errors preserve partial-IP and fence rollback stages; manual switcheroo OFF is gated")
print("LIMIT: static production-source assertions; no callback execution, injected IRQ failure, concurrency proof, or physical rail qualification")
PY
