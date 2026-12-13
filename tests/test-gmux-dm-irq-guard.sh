#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/patch-validation}
source="$tree/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_irq.c"
[[ -s $source ]] || { echo "missing production source: $source" >&2; exit 2; }
python3 - "$source" <<'PY'
from pathlib import Path
import sys
s=Path(sys.argv[1]).read_text()
def body(signature):
    start=s.index(signature); opening=s.index('{',start); depth=0
    for i in range(opening,len(s)):
        if s[i]=='{': depth+=1
        elif s[i]=='}':
            depth-=1
            if not depth:return s[opening:i+1]
    raise AssertionError(signature)
set_fn=body('bool amdgpu_dm_irq_set(struct amdgpu_device *adev,')
assert set_fn.index('amdgpu_device_skip_hw_access(adev)') < set_fn.index('dc_interrupt_set(')
assert 'return false;' in set_fn
ack=body('void amdgpu_dm_irq_ack(struct amdgpu_device *adev,')
assert ack.index('amdgpu_device_skip_hw_access(adev)') < ack.index('dc_interrupt_ack(')
handler=body('static int amdgpu_dm_irq_handler(')
assert handler.index('amdgpu_device_skip_hw_access(adev)') < handler.index('dc_interrupt_to_irq_source(')
work=body('static void dm_irq_work_func(')
assert work.index('amdgpu_device_skip_hw_access(handler_data->dm->adev)') < work.index('handler_data->handler(')
for fn in ('amdgpu_dm_set_hpd_irq_state',
           'amdgpu_dm_set_dmub_outbox_irq_state','amdgpu_dm_set_dmub_trace_irq_state'):
    b=body(f'static int {fn}(')
    assert 'amdgpu_device_skip_hw_access(adev)' in b or 'amdgpu_dm_irq_set(adev,' in b, fn
    assert '-ENODEV' in b, fn
idle=body('static inline int dm_irq_state(')
assert idle.index('amdgpu_device_skip_hw_access(adev)') < idle.index('dc_allow_idle_optimizations(')
print('PASS: production DM IRQ set/ack/dispatch paths reject inaccessible hardware before DC access')
print('PASS: IRQ disable callbacks propagate inaccessible-device errors')
PY
