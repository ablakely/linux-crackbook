#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
src=${1:-$root/build/linux-crackbook/src/linux-6.18.67}
python3 - "$src" <<'PY'
from pathlib import Path
import sys

root = Path(sys.argv[1])
switcheroo = (root / "drivers/gpu/vga/vga_switcheroo.c").read_text()
amdgpu = (root / "drivers/gpu/drm/amd/amdgpu/amdgpu_device.c").read_text()
nouveau = (root / "drivers/gpu/drm/nouveau/nouveau_vga.c").read_text()

def function_body(source, signature):
    start = source.find(signature)
    if start < 0:
        raise SystemExit(f"missing production function: {signature}")
    opening = source.find("{", start)
    depth = 0
    for pos in range(opening, len(source)):
        if source[pos] == "{":
            depth += 1
        elif source[pos] == "}":
            depth -= 1
            if depth == 0:
                return source[opening + 1:pos]
    raise SystemExit(f"unterminated function: {signature}")

common = function_body(
    switcheroo,
    "static int vga_switcheroo_runtime_resume_common(struct device *dev,",
)
normal = function_body(
    switcheroo, "static int vga_switcheroo_runtime_resume(struct device *dev)",
)
gmux = function_body(
    switcheroo, "static int vga_switcheroo_gmux_runtime_resume(struct device *dev)",
)
init = function_body(
    switcheroo, "static int vga_switcheroo_init_domain_pm_ops_common(",
)
amdgpu_setup = function_body(
    amdgpu, "int amdgpu_device_init(struct amdgpu_device *adev,",
)

assert "if (gmux_power_control)" in common
assert "symbol_get(apple_gmux_runtime_pm_pci_ready)" in common
assert "vga_switcheroo_runtime_resume_common(dev, false)" in normal
assert "vga_switcheroo_runtime_resume_common(dev, true)" in gmux
assert "gmux_power_control ?" in init
assert "vga_switcheroo_init_domain_pm_ops_gmux(" in amdgpu_setup
assert "vga_switcheroo_init_domain_pm_ops(" in amdgpu_setup
assert "vga_switcheroo_init_domain_pm_ops(drm->dev->dev" in nouveau

print("GMUX PCI readiness is scoped to the GMUX switcheroo domain; ordinary PX/nouveau domains stay independent.")
PY
