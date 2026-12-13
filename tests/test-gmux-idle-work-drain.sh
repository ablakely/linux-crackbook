#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/kunit-source}
dm="$tree/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c"
crtc="$tree/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_crtc.c"
[[ -s $dm && -s $crtc ]] || { echo "Display idle worker source missing" >&2; exit 2; }
python3 - "$dm" "$crtc" <<'PY'
from pathlib import Path
import sys
def body(source, signature):
    s = Path(source).read_text()
    start = s.index(signature)
    opening = s.index("{", start)
    depth = 0
    for pos in range(opening, len(s)):
        if s[pos] == "{": depth += 1
        elif s[pos] == "}":
            depth -= 1
            if depth == 0: return s[opening:pos + 1]
    raise AssertionError(signature)
fini = body(sys.argv[1], "static void amdgpu_dm_fini(struct amdgpu_device *adev)\n{")
queue_destroy = fini.index("destroy_workqueue(adev->dm.vblank_control_workqueue)")
disable = fini.index("WRITE_ONCE(adev->dm.idle_workqueue->enable, false)")
flush = fini.index("flush_work(&adev->dm.idle_workqueue->work)")
free = fini.index("kfree(adev->dm.idle_workqueue)")
assert queue_destroy < disable < flush < free
assert "if (adev->dm.idle_workqueue->running)" not in fini
worker = body(sys.argv[2], "static void amdgpu_dm_idle_worker(")
assert "while (READ_ONCE(idle_work->enable))" in worker
assert "WRITE_ONCE(idle_work->dm->idle_workqueue->running, true)" in worker
assert "WRITE_ONCE(idle_work->dm->idle_workqueue->running, false)" in worker
print("PASS: teardown stops the idle-work producer, disables and flushes pending work before freeing state")
print("PARTIAL: static ordering does not execute concurrent queue/teardown interleavings")
PY
