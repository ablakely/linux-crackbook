#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/kunit-source}
device=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_device.c
drv=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c
ib=$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_ib.c
for source in "$device" "$drv" "$ib"; do
	[[ -s $source ]] || { echo "required production source missing: $source" >&2; exit 2; }
done

python3 - "$device" "$drv" "$ib" <<'PY'
from pathlib import Path
import sys

device, drv, ib = (Path(p).read_text() for p in sys.argv[1:])

def body(source, signature):
    start = source.index(signature)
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

ib_worker = body(device, "static void amdgpu_device_delayed_init_work_handler(")
assert "amdgpu_ib_ring_tests(adev)" in ib_worker
ib_tests = body(ib, "int amdgpu_ib_ring_tests(")
assert "amdgpu_ring_test_ib(ring, tmo)" in ib_tests

suspend = body(device, "int amdgpu_device_suspend(struct drm_device *dev, bool notify_clients)")
cancel = suspend.index("cancel_delayed_work_sync(&adev->delayed_init_work)")
assert cancel < suspend.index("amdgpu_device_ip_suspend_phase1(adev)")
assert cancel < suspend.index("amdgpu_fence_driver_hw_fini(adev)")

resume = body(device, "int amdgpu_device_resume(struct drm_device *dev, bool notify_clients)")
queue = resume.index("queue_delayed_work(system_wq, &adev->delayed_init_work")
late_init = resume.index("amdgpu_device_ip_late_init(adev)")
assert late_init < queue
assert queue < resume.index("flush_delayed_work(&adev->delayed_init_work)")

fini = body(device, "void amdgpu_device_fini_hw(")
assert fini.index("flush_delayed_work(&adev->delayed_init_work)") < fini.index("adev->shutdown = true")

runtime_suspend = body(drv, "static int amdgpu_pmops_runtime_suspend(")
driver_suspend = runtime_suspend.index("amdgpu_device_suspend(drm_dev, false)")
gmux_unready = runtime_suspend.index("WRITE_ONCE(adev->gmux_hw_ready, false)")
assert driver_suspend < gmux_unready

print("PASS: delayed IB tests are synchronously canceled before normal AMDGPU suspend returns and GMUX is marked unavailable")
print("PASS: resume queues IB tests only after IP late init and flushes them before returning")
print("PARTIAL: removal flush runs before shutdown but does not cancel; unexpected access loss while a worker is already running still needs a transition/removal barrier")
PY
