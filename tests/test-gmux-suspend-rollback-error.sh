#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/patch-validation}
source=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c
[[ -s $source ]] || { echo "patched source missing: $source" >&2; exit 2; }

python3 - "$source" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1]).read_text()
start = source.index('static int amdgpu_pmops_runtime_suspend(')
end = source.index('static int amdgpu_pmops_runtime_resume(', start)
func = source[start:end]
diagnostic = 'GMUX PCI D3hot transition failed (%d) and driver rollback failed (%d)'
pos = func.index(diagnostic)
failure = func.rindex('if (resume_ret) {', 0, pos)
depth = 0
branch_end = None
for i in range(func.index('{', failure), len(func)):
    if func[i] == '{':
        depth += 1
    elif func[i] == '}':
        depth -= 1
        if depth == 0:
            branch_end = i
            break
assert branch_end is not None, 'unterminated GMUX rollback-failure branch'
branch = func[failure:branch_end + 1]
assert 'WRITE_ONCE(adev->gmux_hw_ready, false)' in branch
assert 'adev->no_hw_access = true' in branch
assert 'pci_clear_master(pdev)' not in branch, (
    'this D3hot failure rollback branch must not assume PCI config access '
    'when the transition itself failed'
)
assert 'return ret;' in branch, 'failed rollback must fail runtime_suspend'
assert 'return 0;' not in branch, (
    'successful suspend return could let switcheroo remove GMUX power '
    'after rollback failure'
)
print('PASS: GMUX D3hot rollback failure remains quarantined and fails runtime suspend')
PY
