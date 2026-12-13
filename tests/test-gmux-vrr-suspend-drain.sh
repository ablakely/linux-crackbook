#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/patch-validation}
source="$tree/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c"
[[ -s $source ]] || { echo "Display Manager source missing: $source" >&2; exit 2; }
python3 - "$source" <<'PY'
from pathlib import Path
import sys
s = Path(sys.argv[1]).read_text()
def body(signature):
    start = s.index(signature)
    opening = s.index("{", start)
    depth = 0
    for pos in range(opening, len(s)):
        if s[pos] == "{": depth += 1
        elif s[pos] == "}":
            depth -= 1
            if depth == 0: return s[opening:pos + 1]
    raise AssertionError(signature)
fn = body("static int dm_suspend(struct amdgpu_ip_block *ip_block)")
cache = fn.index("dm_cache_state(adev)")
irq = fn.index("amdgpu_dm_irq_suspend(adev)", cache)
hpd = fn.index("hpd_rx_irq_work_suspend(dm)", irq)
queue = fn.index("flush_workqueue(dm->vupdate_workqueue)", hpd)
power = fn.index("dc_set_power_state(dm->dc, DC_ACPI_CM_POWER_STATE_D3)", queue)
assert cache < irq < hpd < queue < power
assert "if (dm->vupdate_workqueue)" in fn[queue - 80:queue]
print("PASS: DM suspend drains queued VRR work after display/IRQ quiesce and before DC enters D3")
print("PARTIAL: source ordering does not exercise callback races or prove a universal DC transition barrier")
PY
