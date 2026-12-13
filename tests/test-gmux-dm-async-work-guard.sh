#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/kunit-source}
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
checks = [
    ("static void dm_handle_vmin_vmax_update(",
     "dc_stream_adjust_vmin_vmax(", "dc_stream_release(stream)"),
    ("static void dm_handle_hpd_work(",
     "dmub_callback[", "kfree(dmub_hpd_wrk->dmub_notify)")]
for signature, operation, cleanup in checks:
    fn = body(signature)
    assert fn.index("amdgpu_device_skip_hw_access(") < fn.index(operation)
    assert fn.index(cleanup) > fn.index(operation)
rx = body("static void dm_handle_hpd_rx_offload_work(")
assert rx.count("amdgpu_device_skip_hw_access(adev)") >= 3
assert rx.index("amdgpu_device_skip_hw_access(adev)") < rx.index("dc_link_detect_connection_type(")
assert rx.index("mutex_lock(&adev->dm.dc_lock)") < rx.rindex("amdgpu_device_skip_hw_access(adev)")
assert rx.index("goto skip;") < rx.index("dc_link_dp_handle_automated_test(")
assert "kfree(offload_work);" in rx
hpd = body("static void hdmi_hpd_debounce_work(")
assert hpd.index("amdgpu_device_skip_hw_access(adev)") < hpd.index("dc_link_detect(")
assert "dc_sink_release(aconnector->hdmi_prev_sink)" in hpd
print("PASS: queued VRR, DMUB, HPD RX and HDMI debounce work check GMUX access and retain software cleanup")
print("PARTIAL: static coverage does not serialize a worker already executing inside Display Core")
PY
