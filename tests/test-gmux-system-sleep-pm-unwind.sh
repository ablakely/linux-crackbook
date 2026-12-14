#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
driver_tree=${1:-$root/build/patch-validation}
kernel_tree=${2:-$root/build/runtimepm-pristine}
driver=$driver_tree/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c
pm_core=$kernel_tree/drivers/base/power/main.c
suspend=$kernel_tree/kernel/power/suspend.c
hibernate=$kernel_tree/kernel/power/hibernate.c
for file in "$driver" "$pm_core" "$suspend" "$hibernate"; do
	[[ -s $file ]] || { echo "required source missing: $file" >&2; exit 2; }
done

python3 - "$driver" "$pm_core" "$suspend" "$hibernate" <<'PY'
from pathlib import Path
import sys

driver, pm_core, suspend, hibernate = map(lambda p: Path(p).read_text(), sys.argv[1:])
device = (Path(sys.argv[1]).with_name("amdgpu_device.c")).read_text()

def region(source, start, end):
	begin = source.index(start)
	finish = source.index(end, begin)
	return source[begin:finish]

# Linux PM core moves each device onto the suspended list before invoking its
# callback. A callback error therefore still leaves it on the resume path.
dpm_suspend = region(pm_core, "int dpm_suspend(pm_message_t state)",
		     "\nstatic bool device_prepare_smart_suspend(")
assert dpm_suspend.index("list_move(&dev->power.entry, &dpm_suspended_list)") < \
	 dpm_suspend.index("device_suspend(dev, state, false)")
assert "list_splice_init(&dpm_prepared_list, &dpm_suspended_list)" in dpm_suspend

dpm_resume = region(pm_core, "void dpm_resume(pm_message_t state)",
		    "static void device_complete")
assert "device_resume(dev, state, false)" in dpm_resume
device_resume = region(pm_core, "static void device_resume(struct device *dev, pm_message_t state, bool async)",
		       "static void async_resume(")
assert device_resume.index("dev->power.is_suspended = false") < device_resume.index("dpm_run_callback(callback, dev, state, info)")
assert "if (error) {\n\t\tWRITE_ONCE(async_error, error);" in device_resume
assert "dev->power.is_suspended = true" not in device_resume
resume_end = region(pm_core, "void dpm_resume_end(pm_message_t state)",
		    "/*------------------------- Suspend routines")
assert resume_end.index("dpm_resume(state)") < resume_end.index("dpm_complete(state)")

# A system-suspend callback error flows through platform recovery and then
# dpm_resume_end(PMSG_RESUME), including the device whose callback failed.
system_sleep = region(suspend, "int suspend_devices_and_enter(",
		      "static void suspend_finish(")
assert system_sleep.index("dpm_suspend_start(PMSG_SUSPEND)") < \
	 system_sleep.index("goto Recover_platform")
recover = system_sleep.index("Recover_platform:")
assert system_sleep.index("platform_recover(state);", recover) < \
	 system_sleep.index("goto Resume_devices;", recover)
assert "dpm_resume_end(PMSG_RESUME)" in system_sleep

# Hibernation's freeze failure reaches dpm_resume with PMSG_RECOVER.
snapshot = region(hibernate, "int hibernation_snapshot(", "int __weak hibernate_resume_nonboot_cpu_disable")
assert snapshot.index("error = dpm_suspend(PMSG_FREEZE)") < snapshot.index("dpm_resume(msg)")
assert "msg = in_suspend ? (error ? PMSG_RECOVER : PMSG_THAW) : PMSG_RESTORE;" in snapshot

# AMDGPU's system callbacks must retain explicit client-veto ordering and must
# surface errors from the driver suspend implementation.
for name, following, suspend_call in (
	("suspend", "static int amdgpu_pmops_suspend_noirq(", "return amdgpu_device_suspend(drm_dev, true);"),
	("freeze", "static int amdgpu_pmops_thaw(", "r = amdgpu_device_suspend(drm_dev, true);"),
	("poweroff", "static int amdgpu_pmops_restore(", "return amdgpu_device_suspend(drm_dev, true);"),
):
	callback = region(driver, f"static int amdgpu_pmops_{name}(", following)
	assert callback.index("amdgpu_gmux_check_system_sleep_users(dev)") < callback.index(suspend_call)
	assert "if (ret)\n\t\treturn ret;" in callback or "if (r)\n\t\treturn r;" in callback

# PM core marks the device resumed before invoking the driver. GMUX mode must
# retain AMDGPU's S3/S0ix state when device resume fails, matching the
# in_suspend state retained by amdgpu_device_resume() on its error exits.
resume = region(driver, "static int amdgpu_pmops_resume(", "static int amdgpu_pmops_freeze(")
resume_call = resume.index("r = amdgpu_device_resume(drm_dev, true);")
state_guard = resume.index("if (!r || adev->pm.rpm_mode != AMDGPU_RUNPM_GMUX)", resume_call)
clear_s0ix = resume.index("adev->in_s0ix = false;", state_guard)
clear_s3 = resume.index("adev->in_s3 = false;", clear_s0ix)
assert resume_call < state_guard < clear_s0ix < clear_s3
assert "if (r)" not in resume[state_guard:clear_s3]
device_resume_path = region(device, "int amdgpu_device_resume(", "static bool amdgpu_device_ip_check_soft_reset(")
assert device_resume_path.index("if (r)\n\t\treturn r;") < device_resume_path.index("adev->in_suspend = false;")

print("PASS: pinned PM core routes failed system-suspend/freeze callbacks through device resume")
print("PASS: AMDGPU GMUX system callbacks preserve veto/error propagation")
print("PARTIAL: PM core clears is_suspended before a resume callback and does not restore it on error")
print("PASS: failed GMUX resume retains AMDGPU S3/S0ix state consistently with in_suspend")
print("LIMIT: static source assertions do not execute callbacks or prove partial suspend rollback safe")
PY
