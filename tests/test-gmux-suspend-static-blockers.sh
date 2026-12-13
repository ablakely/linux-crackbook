#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/kunit-source}
for file in \
	"$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c" \
	"$tree/drivers/gpu/drm/amd/amdgpu/amdgpu_device.c" \
	"$tree/drivers/gpu/drm/clients/drm_client_setup.c" \
	"$tree/drivers/gpu/drm/clients/drm_fbdev_client.c" \
	"$tree/drivers/gpu/drm/drm_client.c" \
	"$root/config.x86_64"; do
	[[ -s $file ]] || { echo "required source/config missing: $file" >&2; exit 2; }
done

python3 - "$root" "$tree" <<'PY'
from pathlib import Path
import re
import sys

root, tree = map(Path, sys.argv[1:])
cfg = (root / "config.x86_64").read_text()
drv = (tree / "drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c").read_text()
device = (tree / "drivers/gpu/drm/amd/amdgpu/amdgpu_device.c").read_text()
setup = (tree / "drivers/gpu/drm/clients/drm_client_setup.c").read_text()
fbdev = (tree / "drivers/gpu/drm/clients/drm_fbdev_client.c").read_text()
client = (tree / "drivers/gpu/drm/drm_client.c").read_text()

assert 'CONFIG_DRM_FBDEV_EMULATION=y' in cfg
assert 'CONFIG_DRM_CLIENT_DEFAULT="fbdev"' in cfg
assert "drm_client_default[16] = CONFIG_DRM_CLIENT_DEFAULT" in setup
assert 'if (!strcmp(drm_client_default, "fbdev"))' in setup
assert "drm_fbdev_client_setup(dev, format)" in setup
assert "drm_client_init(dev, &fb_helper->client" in fbdev
assert "drm_client_register(&fb_helper->client)" in fbdev
assert "list_add(&client->list, &dev->clientlist)" in client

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
    raise AssertionError(f"unterminated function {signature}")

probe = drv[drv.index("drm_client_setup(adev_to_drm(adev), format);") - 800:
           drv.index("drm_client_setup(adev_to_drm(adev), format);") + 100]
assert "!list_empty(&adev_to_drm(adev)->mode_config.connector_list)" in probe

runtime_suspend = body(drv, "static int amdgpu_pmops_runtime_suspend(")
assert "!list_empty(&drm_dev->filelist)" in runtime_suspend
assert "!list_empty(&drm_dev->filelist_internal)" in runtime_suspend
assert "apple_gmux_runtime_pm_busy_gate" in runtime_suspend

idle = body(drv, "static int amdgpu_runtime_idle_check_display(")
assert "if (amdgpu_runtime_pm != -2)" in idle
assert "list_connector->status == connector_status_connected" in idle
assert "int amdgpu_runtime_pm = -1;" in drv

detect = body(device, "void amdgpu_device_detect_runtime_pm_mode(")
assert "if (amdgpu_gmux_runpm)" in detect
assert "if (amdgpu_runtime_pm != -1)" in detect
assert "amdgpu_runtime_pm = -2;" not in detect

print("PASS: pinned build config creates a persistent fbdev DRM client; pkgrel-9 suspend gate and connected-connector policy conservatively block runtime suspend on this topology")
PY
