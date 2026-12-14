#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
src=${1:-$root/build/patch-validation}
file="$src/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c"
[[ -s $file ]] || { echo "missing production DM IRQ source: $file" >&2; exit 2; }
python3 - "$file" <<'PY'
import pathlib, sys
s = pathlib.Path(sys.argv[1]).read_text()
def fn(name, next_marker):
    start = s.index(name)
    end = s.index(next_marker, start)
    return s[start:end]
remove = fn('static struct list_head *remove_irq_handler(', '\nstatic bool\nvalidate_irq_registration_params')
fini = fn('void amdgpu_dm_irq_fini(', '\nvoid amdgpu_dm_irq_suspend')
suspend = fn('void amdgpu_dm_irq_suspend(', '\nvoid amdgpu_dm_irq_resume_early')
schedule = fn('static void amdgpu_dm_irq_schedule_work(', '\n/*\n * amdgpu_dm_irq_immediate_work')
assert remove.index('DM_IRQ_TABLE_UNLOCK') < remove.index('cancel_work_sync(&handler->work)')
assert remove.index('cancel_work_sync(&handler->work)') < remove.index('kfree(handler)')
assert 'unregister_all_irq_handlers' not in s
assert fini.index('list_splice_init(&adev->dm.irq_handler_list_low_tab[src]') < fini.index('DM_IRQ_TABLE_UNLOCK')
assert fini.index('list_splice_init(&adev->dm.irq_handler_list_high_tab[src]') < fini.index('DM_IRQ_TABLE_UNLOCK')
assert fini.index('DM_IRQ_TABLE_UNLOCK') < fini.index('cancel_work_sync(&handler->work)')
assert fini.index('cancel_work_sync(&handler->work)') < fini.index('kfree(handler)')
assert schedule.index('DM_IRQ_TABLE_LOCK') < schedule.index('list_empty(handler_list)')
assert schedule.index('DM_IRQ_TABLE_UNLOCK') > schedule.index('out_unlock:')
assert suspend.index('amdgpu_dm_irq_set(adev, src, false)') < suspend.index('DM_IRQ_TABLE_UNLOCK')
assert suspend.index('DM_IRQ_TABLE_UNLOCK') < suspend.index('flush_work(&handler->work)')
assert 'amdgpu_device_skip_hw_access' in s[s.index('static void dm_irq_work_func'):s.index('/*\n * Remove a handler')]
print('PASS: production DM IRQ scheduling, cancellation, detachment, and suspend ordering')
print('LIMIT: source-order regression only; does not execute IRQ/workqueue races')
PY
