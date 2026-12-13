#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/patch-validation}
drv=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c
kms=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_kms.c
hdr=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu.h
public=$tree/include/linux/apple-gmux.h
device=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_device.c
[[ -s $drv && -s $kms && -s $hdr && -s $public && -s $device ]] || {
	echo "patched AMDGPU sources missing from $tree" >&2
	exit 2
}

python3 - "$drv" "$kms" "$hdr" "$public" "$device" <<'PY'
from pathlib import Path
import sys

drv, kms, hdr, public, device = (Path(p).read_text() for p in sys.argv[1:])
assert "static inline int apple_gmux_runtime_pm_busy_gate(bool has_runtime_users)" in public
assert "atomic_t\t\t\tgmux_runtime_users;" in hdr
init_start = device.index("int amdgpu_device_init(")
assert "atomic_set(&adev->gmux_runtime_users, 0);" in device[init_start:init_start + 800]

open_start = kms.index("int amdgpu_driver_open_kms(")
open_end = kms.index("/**\n * amdgpu_driver_postclose_kms", open_start)
open_fn = kms[open_start:open_end]
assert "pm_runtime_resume_and_get(dev->dev)" in open_fn
assert open_fn.index("atomic_inc(&adev->gmux_runtime_users)") < open_fn.index("pm_runtime_resume_and_get(dev->dev)")
assert "atomic_dec(&adev->gmux_runtime_users);" in open_fn
assert open_fn.index("runtime_ref = true;") < open_fn.index("flush_delayed_work(&adev->delayed_init_work)")
assert open_fn.index("pm_runtime_resume_and_get(dev->dev)") < open_fn.index("flush_delayed_work(&adev->delayed_init_work)")
assert "fpriv->gmux_runtime_ref = true;" in open_fn
assert open_fn.index("fpriv->gmux_runtime_ref = true;") < open_fn.index("file_priv->driver_priv = fpriv;")
assert "if (runtime_ref && !keep_runtime_ref)" in open_fn

post_start = kms.index("void amdgpu_driver_postclose_kms(")
post_end = kms.index("void amdgpu_driver_release_kms", post_start)
post = kms[post_start:post_end]
assert "runtime_ref = fpriv->gmux_runtime_ref;" in post
cleanup_end = post.index("kfree(fpriv);")
put_pos = post.index("pm_runtime_put_autosuspend(dev->dev)")
assert put_pos > cleanup_end, "GMUX reference must span all AMDGPU postclose cleanup"
assert post.index("atomic_dec(&adev->gmux_runtime_users);") < put_pos
assert post.index("amdgpu_vm_fini(adev, &fpriv->vm)") < put_pos
assert post.index("amdgpu_ctx_mgr_fini(&fpriv->ctx_mgr)") < put_pos

suspend_start = drv.index("static int amdgpu_pmops_runtime_suspend(")
suspend_end = drv.index("static int amdgpu_pmops_runtime_resume(", suspend_start)
suspend = drv[suspend_start:suspend_end]
assert "mutex_lock(&drm_dev->filelist_mutex)" in suspend
assert "apple_gmux_runtime_pm_busy_gate(" in suspend
assert "mutex_unlock(&drm_dev->filelist_mutex)" in suspend

prepare_start = drv.index("static int amdgpu_pmops_prepare(")
prepare_end = drv.index("static void amdgpu_pmops_complete(", prepare_start)
prepare = drv[prepare_start:prepare_end]
assert "atomic_read(&adev->gmux_runtime_users) > 0" in prepare
assert "apple_gmux_runtime_pm_busy_gate(" in prepare
assert "return ret;" in prepare

release_start = drv.index("static int amdgpu_drm_release(")
release_end = drv.index("static const struct file_operations amdgpu_driver_kms_fops", release_start)
release = drv[release_start:release_end]
assert "amdgpu_eviction_fence_destroy(&fpriv->evf_mgr)" in release
assert "amdgpu_userq_mgr_fini(&fpriv->userq_mgr)" in release
assert "return drm_release(inode, filp);" in release
assert ".release = amdgpu_drm_release," in drv
assert "pm_runtime_resume_and_get" not in release
assert "bool\t\t\tgmux_runtime_ref;" in hdr
print("PASS: GMUX DRM open holds runtime PM through DRM and AMDGPU close cleanup")
PY
