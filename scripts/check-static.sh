#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
gmux="$root/patches/0002-apple-gmux-indexed-igd-routing.patch"
pkg="$root/PKGBUILD"
source_tree=${1:-$root/build/pristine-full}
grep -Fq 'static bool force_igd;' "$gmux"
grep -Fq 'module_param(force_igd, bool, 0444);' "$gmux"
grep -Fq 'DMI_SYS_VENDOR, "Apple Inc."' "$gmux"
grep -Fq 'DMI_PRODUCT_NAME, "MacBookPro11,5"' "$gmux"
grep -Fq 'PCI_DEVFN(2, 0)' "$gmux"
grep -Fq 'PCI_DEVFN(0, 0)' "$gmux"
grep -Fq '(*igd)->device != 0x0d26' "$gmux"
grep -Fq '(*dis)->vendor != PCI_VENDOR_ID_ATI' "$gmux"
! grep -Fq '(*dis)->vendor != PCI_VENDOR_ID_AMD' "$gmux"
grep -Fq '(*dis)->device != 0x6821' "$gmux"
grep -Fq 'type != APPLE_GMUX_TYPE_INDEXED' "$gmux"
grep -Fq 'pci_dev_put(*igd)' "$gmux"
grep -Fq 'pci_dev_put(*dis)' "$gmux"
grep -Fq 'force_igd: GMUX route readback failed' "$gmux"
grep -Fq 'gmux_force_igd_rollback(gmux_data)' "$gmux"
grep -Fq 'CONFIG_LOCALVERSION' "$root/config.x86_64"
grep -Fq 'pkgbase=linux-crackbook' "$pkg"
grep -Fq 'linux-crackbook-headers' "$pkg" || grep -Fq '"$pkgbase-headers"' "$pkg"
grep -Fq 'EXPORT_SYMBOL_GPL(vga_set_default_device)' "$root/patches/0002-apple-gmux-indexed-igd-routing.patch"
"$root/tests/test-pci-vendor-identities.sh" "$source_tree"
echo 'Static guards, default-disabled parameter, VGA export, and package naming verified.'
