#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
src=${1:-$root/build/patch-validation}
c="$src/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c"
h="$src/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.h"
[[ -s $c && -s $h ]] || { echo "cumulative AMDGPU DM source is missing: $src" >&2; exit 2; }

python3 - "$c" "$h" <<'PY'
from pathlib import Path
import sys

c = Path(sys.argv[1]).read_text()
h = Path(sys.argv[2]).read_text()

def body(source: str, signature: str) -> str:
    start = source.rindex(signature)
    brace = source.index("{", start)
    depth = 0
    for pos in range(brace, len(source)):
        if source[pos] == "{":
            depth += 1
        elif source[pos] == "}":
            depth -= 1
            if depth == 0:
                return source[brace + 1:pos]
    raise AssertionError(f"unclosed body for {signature}")

assert "struct workqueue_struct *vupdate_workqueue;" in h
schedule = body(c, "static void schedule_dc_vmin_vmax(")
assert "queue_work(adev->dm.vupdate_workqueue, &offload_work->work)" in schedule
assert "queue_work(system_wq" not in schedule
assert "dc_stream_retain(stream)" in schedule
assert "dc_stream_release(stream)" in schedule
assert "kfree(adjust_copy)" in schedule and "kfree(offload_work)" in schedule

init = body(c, "static int amdgpu_dm_init(struct amdgpu_device *adev)")
alloc = init.index("alloc_workqueue(\"dm_vupdate\", WQ_UNBOUND, 0)")
assert "WQ_HIGHPRI" not in init
callbacks = init.index("dc_init_callbacks(")
drm_init = init.index("amdgpu_dm_initialize_drm_device(")
assert alloc < callbacks < drm_init

fini = body(c, "static void amdgpu_dm_fini(struct amdgpu_device *adev)")
drain = fini.index("destroy_workqueue(adev->dm.vupdate_workqueue)")
assert drain < fini.index("amdgpu_dm_destroy_drm_device(&adev->dm)")
assert drain < fini.index("dc_destroy(&adev->dm.dc)")
assert drain < fini.index("mutex_destroy(&adev->dm.dc_lock)")

hw_fini = body(c, "static int dm_hw_fini(struct amdgpu_ip_block *ip_block)")
assert hw_fini.index("amdgpu_dm_irq_fini(adev)") < hw_fini.index("amdgpu_dm_fini(adev)")
error = c.index("error:", c.rindex("static int amdgpu_dm_init(struct amdgpu_device *adev)"))
error_tail = c[error:error + 180]
assert error_tail.index("amdgpu_dm_irq_fini(adev)") < error_tail.index("amdgpu_dm_fini(adev)")

print("PASS: VRR offload uses device-owned work; IRQ producers are unregistered before drain; retained stream and work allocations are released before DRM/DC/lock teardown")
print("PARTIAL: static ordering does not serialize a callback already inside DC against a power transition")
PY
