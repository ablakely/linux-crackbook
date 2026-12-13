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
start = source.index("static int amdgpu_pmops_runtime_suspend(")
end = source.index("static int amdgpu_pmops_runtime_resume(", start)
callback = source[start:end]
lock = callback.index("mutex_lock(&drm_dev->filelist_mutex)")
user_list = callback.index("!list_empty(&drm_dev->filelist)", lock)
internal_list = callback.index("!list_empty(&drm_dev->filelist_internal)", user_list)
unlock = callback.index("mutex_unlock(&drm_dev->filelist_mutex)", internal_list)
assert lock < user_list < internal_list < unlock
assert "GMUX runtime suspend refused while DRM files or internal clients remain" in callback
print("PASS: GMUX runtime suspend checks user and internal DRM clients under filelist_mutex")
PY
