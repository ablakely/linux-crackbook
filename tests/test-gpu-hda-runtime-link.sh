#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
src=${1:-$root/build/kunit-source}
python3 - "$src" <<'PY'
from pathlib import Path
import sys

root = Path(sys.argv[1])
quirks = (root / "drivers/pci/quirks.c").read_text()
core = (root / "drivers/base/core.c").read_text()
doc = (root / "Documentation/driver-api/device_link.rst").read_text()
runtime = (root / "drivers/base/power/runtime.c").read_text()
doc_flat = " ".join(doc.split())

def body(source, signature):
    search = 0
    while True:
        start = source.find(signature, search)
        if start < 0:
            raise SystemExit(f"missing production source: {signature}")
        opening = source.find("{", start)
        semicolon = source.find(";", start)
        if opening >= 0 and (semicolon < 0 or opening < semicolon):
            break
        search = semicolon + 1
    depth = 0
    for pos in range(opening, len(source)):
        if source[pos] == "{":
            depth += 1
        elif source[pos] == "}":
            depth -= 1
            if depth == 0:
                return source[opening + 1:pos]
    raise SystemExit(f"unterminated function: {signature}")

create = body(quirks, "static void pci_create_device_link(")
gpu_hda = body(quirks, "static void quirk_gpu_hda(")
get_suppliers = body(runtime, "static int rpm_get_suppliers(")
callback = body(runtime, "static int __rpm_callback(int (*cb)(struct device *), struct device *dev)")
put_suppliers = body(runtime, "static void __rpm_put_suppliers(")
suspend_suppliers = body(runtime, "static void rpm_suspend_suppliers(")

assert "device_link_add(&pdev->dev, &supplier_pdev->dev" in create
assert "DL_FLAG_STATELESS | DL_FLAG_PM_RUNTIME" in create
assert "pm_runtime_allow(&pdev->dev)" in create
assert "pci_create_device_link(hda, 1, 0, PCI_BASE_CLASS_DISPLAY, 16)" in gpu_hda
for vendor in ("PCI_VENDOR_ID_ATI", "PCI_VENDOR_ID_AMD", "PCI_VENDOR_ID_NVIDIA"):
    assert f"DECLARE_PCI_FIXUP_CLASS_FINAL({vendor}, PCI_ANY_ID" in quirks
assert "PM core is instructed to runtime resume the supplier and keep it active whenever and for as long as the consumer is runtime resumed" in doc_flat
assert "DL_FLAG_PM_RUNTIME" in core
assert "pm_runtime_get_sync(link->supplier)" in get_suppliers
assert "retval = rpm_get_suppliers(dev)" in callback
assert callback.find("retval = rpm_get_suppliers(dev)") < callback.find("if (cb)")
assert "__rpm_put_suppliers(dev, false)" in callback
assert "pm_runtime_release_supplier(link)" in put_suppliers
assert "pm_request_idle(link->supplier)" in suspend_suppliers

print("GPU HDA fixup links audio function 1 as a runtime-PM consumer of same-slot display function 0; no second link is needed.")
PY
