#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
src=${1:-$root/build/patch-validation}
file="$src/drivers/gpu/drm/amd/amdgpu/amdgpu_display.c"
[[ -s $file ]] || { echo "missing AMDGPU display source: $file" >&2; exit 2; }
python3 - "$file" <<'PY'
import pathlib, sys
s = pathlib.Path(sys.argv[1]).read_text()
start = s.index('void amdgpu_display_hotplug_work_func(')
opening = s.index('{', start)
depth = 0
for end in range(opening, len(s)):
    if s[end] == '{': depth += 1
    elif s[end] == '}':
        depth -= 1
        if depth == 0: break
fn = s[opening:end + 1]
assert fn.index('adev->pm.rpm_mode == AMDGPU_RUNPM_GMUX') < fn.index('drm_dev_enter(dev, &idx)')
assert fn.index('drm_dev_enter(dev, &idx)') < fn.index('pm_runtime_get_if_active(dev->dev)')
assert 'pm_runtime_resume_and_get' not in fn
assert fn.index('pm_runtime_get_if_active(dev->dev)') < fn.index('amdgpu_device_skip_hw_access(adev)')
assert fn.index('amdgpu_device_skip_hw_access(adev)') < fn.index('mutex_lock(&mode_config->mutex)')
assert fn.index('drm_helper_hpd_irq_event(dev)') < fn.index('pm_runtime_put_autosuspend(dev->dev)')
assert fn.index('pm_runtime_put_autosuspend(dev->dev)') < fn.index('drm_dev_exit(idx)')
assert 'pm_runtime_mark_last_busy(dev->dev)' in fn
print('PASS: GMUX HPD work is active-only, pinned against runtime suspend and DRM removal, and skips inaccessible hardware')
print('LIMIT: source-order regression only; it does not execute PM/remove races')
PY
