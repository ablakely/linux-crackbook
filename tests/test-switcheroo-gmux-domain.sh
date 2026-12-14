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
suspend = function_body(
    switcheroo, "static int vga_switcheroo_runtime_suspend(struct device *dev)",
)
init = function_body(
    switcheroo, "static int vga_switcheroo_init_domain_pm_ops_common(",
)
amdgpu_setup = function_body(
    amdgpu, "int amdgpu_device_init(struct amdgpu_device *adev,",
)

assert "if (gmux_power_control)" in common
assert "symbol_get(apple_gmux_runtime_pm_pci_ready)" in common
power_on = common.index("ret = vga_switcheroo_power_switch(pdev, VGA_SWITCHEROO_ON);")
power_error = common.index("if (ret)\n\t\treturn ret;", power_on)
readiness = common.index("ret = gmux_pci_ready(pdev);", power_error)
ready_error = common.index("if (ret)\n\t\t\treturn ret;", readiness)
pci_resume = common.index("pci_resume_bus(pdev->bus);", ready_error)
driver_resume = common.index("return dev->bus->pm->runtime_resume(dev);", pci_resume)
assert power_on < power_error < readiness < ready_error < pci_resume < driver_resume
assert "vga_switcheroo_runtime_resume_common(dev, false)" in normal
assert "vga_switcheroo_runtime_resume_common(dev, true)" in gmux

# Suspend checks route-to-IGD before OFF, and OFF recovery never resumes the
# AMDGPU driver until checked ON succeeds. A failed recovery keeps the
# driver-suspended state and returns explicitly with an error diagnostic.
driver_suspend = suspend.index("ret = dev->bus->pm->runtime_suspend(dev);")
route = suspend.index("ret = vgasr_priv.handler->switchto(VGA_SWITCHEROO_IGD);")
route_error = suspend.index("if (ret)\n\t\t\tgoto recover_driver;", route)
power_off = suspend.index("ret = vga_switcheroo_power_switch(pdev, VGA_SWITCHEROO_OFF);", route_error)
off_failure = suspend.index("if (ret) {", power_off)
recover_on = suspend.index("recovery_ret = vga_switcheroo_power_switch(pdev, VGA_SWITCHEROO_ON);", off_failure)
recover_failure = suspend.index("if (recovery_ret) {", recover_on)
blocked_success = suspend.index("return 0;", recover_failure)
recover_driver = suspend.index("recover_driver:", recover_failure)
driver_resume_after_failure = suspend.index("resume_ret = dev->bus->pm->runtime_resume(dev);", recover_driver)
return_original = suspend.index("return ret;", driver_resume_after_failure)
assert driver_suspend < route < route_error < power_off < off_failure < recover_on < recover_failure < blocked_success < recover_driver < driver_resume_after_failure < return_original
assert "power-on recovery failed" in suspend
assert "keeping driver suspended with GPU access blocked" in suspend
assert "gmux_power_control ?" in init
assert "vga_switcheroo_init_domain_pm_ops_gmux(" in amdgpu_setup
assert "vga_switcheroo_init_domain_pm_ops(" in amdgpu_setup
assert "vga_switcheroo_init_domain_pm_ops(drm->dev->dev" in nouveau

print("GMUX PCI readiness is scoped to the GMUX switcheroo domain; ordinary PX/nouveau domains stay independent.")
print("PASS: GMUX resume errors stop before PCI/driver resume; suspend checks route and power errors with guarded rollback ordering")
print("LIMIT: production-source control-flow check only; no callback fault injection, PM-core execution, or hardware qualification")
PY
