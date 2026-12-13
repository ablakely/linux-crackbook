#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/patch-validation}
drv=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c
[[ -s $drv ]] || { echo "patched AMDGPU driver source missing: $drv" >&2; exit 2; }

python3 - "$drv" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1]).read_text()
helper_start = source.index("static int amdgpu_gmux_check_system_sleep_users(")
helper_end = source.index("static int amdgpu_pmops_prepare(", helper_start)
helper = source[helper_start:helper_end]
assert "adev->pm.rpm_mode != AMDGPU_RUNPM_GMUX" in helper
assert "atomic_read(&adev->gmux_runtime_users)" in helper
assert "return -EBUSY;" in helper

callbacks = {
    "prepare": ("static int amdgpu_pmops_prepare(", "static void amdgpu_pmops_complete(", None),
    "suspend": ("static int amdgpu_pmops_suspend(", "static int amdgpu_pmops_suspend_noirq(", "amdgpu_device_suspend(drm_dev, true)"),
    "freeze": ("static int amdgpu_pmops_freeze(", "static int amdgpu_pmops_thaw(", "amdgpu_device_suspend(drm_dev, true)"),
    "poweroff": ("static int amdgpu_pmops_poweroff(", "static int amdgpu_pmops_restore(", "amdgpu_device_suspend(drm_dev, true)"),
}
for name, (start_marker, end_marker, suspend_call) in callbacks.items():
    start = source.index(start_marker)
    end = source.index(end_marker, start)
    callback = source[start:end]
    check = callback.index("amdgpu_gmux_check_system_sleep_users(dev)")
    assert "if (ret)" in callback[check:check + 100] or "if (r)" in callback[check:check + 100]
    if suspend_call:
        assert check < callback.index(suspend_call), f"{name} check must precede GPU suspend"
print("PASS: GMUX active-client veto runs in prepare, suspend, freeze, and poweroff callbacks")
PY
