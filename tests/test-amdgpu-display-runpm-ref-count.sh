#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/runtimepm-pristine}
source=$tree/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
[[ -s $source ]] || { echo "required pinned AMDGPU DM source missing: $source" >&2; exit 2; }

python3 - "$source" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1]).read_text()

def body(signature):
    start = source.rindex(signature)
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

commit_streams = body("static void amdgpu_dm_commit_streams(")
commit_tail = body("static void amdgpu_dm_atomic_commit_tail(")
assert "pm_runtime_get_noresume" not in commit_streams
assert commit_tail.count("pm_runtime_get_noresume(dev->dev)") == 1
assert "if (!old_crtc_state->active && new_crtc_state->active)" in commit_tail
assert "else if (old_crtc_state->active && !new_crtc_state->active)" in commit_tail
assert "crtc_disable_count++" in commit_tail
assert "for (i = 0; i < crtc_disable_count; i++)" in commit_tail
assert "pm_runtime_put_autosuspend(dev->dev)" in commit_tail
assert source.count("pm_runtime_get_noresume(dev->dev)") == 1

print("PASS: pinned AMDGPU DM takes one runtime-PM ref only on inactive-to-active CRTC transition and drops refs for active-to-inactive transition")
PY
