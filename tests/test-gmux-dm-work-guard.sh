#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/patch-validation}
source="$tree/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_crtc.c"
[[ -s $source ]] || { echo "Display Core worker source missing: $source" >&2; exit 2; }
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
idle = body("static void amdgpu_dm_idle_worker(")
assert idle.count("amdgpu_device_skip_hw_access(idle_work->dm->adev)") >= 3
assert idle.index("amdgpu_device_skip_hw_access(idle_work->dm->adev)") < idle.index("dc_allow_idle_optimizations(")
assert idle.rindex("WRITE_ONCE(idle_work->dm->idle_workqueue->running, false)") > idle.index("while (READ_ONCE(idle_work->enable))")
vblank = body("static void amdgpu_dm_crtc_vblank_control_worker(")
guard = vblank.index("amdgpu_device_skip_hw_access(dm->adev)")
for op in ("dm->active_vblank_irq_count++", "amdgpu_dm_crtc_set_panel_sr_feature(",
           "dc_post_update_surfaces_to_stream(", "dc_allow_idle_optimizations("):
    assert guard < vblank.index(op), op
assert "goto out_unlock;" in vblank
assert vblank.index("out_unlock:") < vblank.index("dc_stream_release(vblank_work->stream)")
assert vblank.index("dc_stream_release(vblank_work->stream)") < vblank.index("kfree(vblank_work)")
print("PASS: queued DC idle/vblank workers skip hardware-facing work after GMUX access loss and retain software cleanup")
print("PARTIAL: checks do not serialize an access loss racing a worker already inside Display Core")
PY
