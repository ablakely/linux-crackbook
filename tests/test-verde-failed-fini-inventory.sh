#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/runtimepm-pristine}
amd=$tree/drivers/gpu/drm/amd
for file in \
	"$amd/amdgpu/si.c" \
	"$amd/amdgpu/amdgpu_device.c" \
	"$amd/amdgpu/gmc_v6_0.c" \
	"$amd/amdgpu/si_ih.c" \
	"$amd/amdgpu/gfx_v6_0.c" \
	"$amd/amdgpu/si_dma.c" \
	"$amd/pm/legacy-dpm/si_dpm.c" \
	"$amd/pm/legacy-dpm/si_smc.c" \
	"$amd/display/amdgpu_dm/amdgpu_dm.c" \
	"$amd/amdgpu/uvd_v3_1.c"; do
	[[ -s $file ]] || { echo "required Verde finalizer source missing: $file" >&2; exit 2; }
done

python3 - "$amd" <<'PY'
from pathlib import Path
import sys

amd = Path(sys.argv[1])

def body(path, signature):
    text = path.read_text()
    start = text.index(signature)
    opening = text.index("{", start)
    depth = 0
    for pos in range(opening, len(text)):
        if text[pos] == "{":
            depth += 1
        elif text[pos] == "}":
            depth -= 1
            if depth == 0:
                return text[opening + 1:pos]
    raise AssertionError(f"unterminated function {signature} in {path}")

si = (amd / "amdgpu/si.c").read_text()
block_select = si[si.index("int si_set_ip_blocks("):]
verde = block_select[block_select.index("case CHIP_VERDE:"):block_select.index("case CHIP_OLAND:")]
for registered in (
    "si_common_ip_block", "gmc_v6_0_ip_block", "si_ih_ip_block",
    "gfx_v6_0_ip_block", "si_dma_ip_block", "si_smu_ip_block",
    "dm_ip_block", "uvd_v3_1_ip_block",
):
    assert registered in verde, f"CHIP_VERDE registration missing {registered}"
assert not any("amdgpu_device_ip_block_add(adev, &vce_v1_0_ip_block)" in line and
                not line.lstrip().startswith("/*") for line in verde.splitlines()), \
    "VCE unexpectedly registered for CHIP_VERDE"

checks = {
    "amdgpu/gmc_v6_0.c": ("gmc_v6_0_hw_fini", "gmc_v6_0_gart_disable"),
    "amdgpu/si_ih.c": ("si_ih_hw_fini", "si_ih_irq_disable"),
    "amdgpu/gfx_v6_0.c": ("gfx_v6_0_hw_fini", "gfx_v6_0_cp_enable"),
    "amdgpu/si_dma.c": ("si_dma_hw_fini", "si_dma_stop"),
    "pm/legacy-dpm/si_dpm.c": ("si_dpm_hw_fini", "si_dpm_disable"),
    "display/amdgpu_dm/amdgpu_dm.c": ("dm_hw_fini", "amdgpu_dm_hpd_fini"),
    "amdgpu/uvd_v3_1.c": ("uvd_v3_1_hw_fini", "RREG32(mmUVD_STATUS)"),
}
for relative, (function, operation) in checks.items():
    text = body(amd / relative, f"static int {function}(")
    assert operation in text, f"{function} no longer shows reviewed operation {operation}"

si_common = body(amd / "amdgpu/si.c", "static int si_common_hw_fini(")
assert si_common.strip() == "return 0;", "SI common hw_fini changed; re-review its classification"
device = amd / "amdgpu/amdgpu_device.c"
fini_early = body(device, "static int amdgpu_device_ip_fini_early(")
order = (
    "funcs->early_fini(&adev->ip_blocks[i])",
    "amdgpu_amdkfd_suspend(adev, true)",
    "amdgpu_userq_suspend(adev)",
    "amdgpu_device_smu_fini_early(adev)",
    "for (i = adev->num_ip_blocks - 1; i >= 0; i--)",
    "amdgpu_ip_block_hw_fini(&adev->ip_blocks[i])",
)
positions = [fini_early.index(token) for token in order]
assert positions == sorted(positions), "early-fini and reverse hardware-fini ordering changed"
wrapper = body(device, "static void amdgpu_ip_block_hw_fini(")
assert wrapper.index("funcs->hw_fini(ip_block)") < wrapper.index("if (r)") < wrapper.index("ip_block->status.hw = false;")
assert "XXX handle errors" in wrapper, "hw_fini error-handling policy changed; re-review status bookkeeping"
read_reg = body(device, "uint32_t amdgpu_device_rreg(")
assert "if (amdgpu_device_skip_hw_access(adev))" in read_reg
assert "return 0;" in read_reg
smc_read = body(amd / "amdgpu/si.c", "static u32 si_smc_rreg(")
assert "RREG32(mmSMC_IND_DATA_0)" in smc_read
smc = amd / "pm/legacy-dpm/si_smc.c"
smc_running = body(smc, "bool amdgpu_si_is_smc_running(")
assert "if (!(rst & RST_REG) && !(clk & CK_DISABLE))" in smc_running
send_message = body(smc, "PPSMC_Result amdgpu_si_send_msg_to_smc(")
assert "if (!amdgpu_si_is_smc_running(adev))" in send_message
assert "for (i = 0; i < usec_timeout; i++)" in send_message
assert "if (tmp == 0)" in send_message
assert "usec_timeout = 1000000" in send_message and "usec_timeout = 200000" in send_message
dpm_disable = body(amd / "pm/legacy-dpm/si_dpm.c", "static void si_dpm_disable(")
assert "if (!amdgpu_si_is_smc_running(adev))" in dpm_disable
assert "si_stop_dpm(adev)" in dpm_disable and "si_dpm_stop_smc(adev)" in dpm_disable
ip_fini = body(device, "static int amdgpu_device_ip_fini(")
assert "amdgpu_amdkfd_device_fini_sw(adev)" in ip_fini
assert "for (i = adev->num_ip_blocks - 1; i >= 0; i--)" in ip_fini
assert "amdgpu_ucode_free_bo(adev)" in ip_fini and "funcs->sw_fini" in ip_fini
sw_fini_checks = {
    "amdgpu/gmc_v6_0.c": ("gmc_v6_0_sw_fini", "amdgpu_vm_manager_fini"),
    "amdgpu/si_ih.c": ("si_ih_sw_fini", "amdgpu_irq_fini_sw"),
    "amdgpu/si_dma.c": ("si_dma_sw_fini", "amdgpu_ring_fini"),
    "amdgpu/gfx_v6_0.c": ("gfx_v6_0_sw_fini", "amdgpu_ring_fini"),
    "amdgpu/uvd_v3_1.c": ("uvd_v3_1_sw_fini", "amdgpu_uvd_sw_fini"),
    "display/amdgpu_dm/amdgpu_dm.c": ("dm_sw_fini", "amdgpu_bo_free_kernel"),
    "pm/legacy-dpm/si_dpm.c": ("si_dpm_sw_fini", "flush_work"),
}
for relative, (function, operation) in sw_fini_checks.items():
    text = body(amd / relative, f"static int {function}(")
    assert operation in text, f"{function} no longer shows reviewed software teardown {operation}"
uvd_sw_fini = body(amd / "amdgpu/uvd_v3_1.c", "static int uvd_v3_1_sw_fini(")
assert uvd_sw_fini.index("amdgpu_uvd_suspend(adev)") < uvd_sw_fini.index("amdgpu_uvd_sw_fini(adev)")
uvd = body(amd / "amdgpu/uvd_v3_1.c", "static int uvd_v3_1_hw_fini(")
assert "cancel_delayed_work_sync" in uvd and "uvd_v3_1_stop" in uvd
dm = body(amd / "display/amdgpu_dm/amdgpu_dm.c", "static int dm_hw_fini(")
assert "amdgpu_dm_irq_fini" in dm and "amdgpu_dm_fini" in dm

print("PASS: CHIP_VERDE finalizer registration and reviewed callback operations are present")
print("LIMIT: static inventory only; it does not execute callbacks or qualify powered-off hardware access")
PY
