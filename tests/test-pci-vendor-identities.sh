#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
source_tree=${1:-$root/build/runtimepm-pristine}
header="$source_tree/include/linux/pci_ids.h"
[[ -f "$header" ]] || { echo "pinned kernel pci_ids.h not found: $header" >&2; exit 2; }
tmp=$(mktemp -d "$root/build/pci-vendor-identities.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
cat <<'EOF' | "${CC:-cc}" -std=c11 -Wall -Wextra -Werror -I "$source_tree/include" -x c -o "$tmp/check" -
#include <linux/pci_ids.h>

_Static_assert(PCI_VENDOR_ID_ATI == 0x1002, "Radeon vendor ID must be 1002");
_Static_assert(PCI_VENDOR_ID_AMD == 0x1022, "AMD vendor ID must be 1022");
_Static_assert(PCI_VENDOR_ID_INTEL == 0x8086, "Intel vendor ID must be 8086");

struct pci_identity {
	unsigned short vendor;
	unsigned short device;
};

static int crackbook_ids_match(struct pci_identity intel,
			       struct pci_identity radeon)
{
	return intel.vendor == PCI_VENDOR_ID_INTEL && intel.device == 0x0d26 &&
	       radeon.vendor == PCI_VENDOR_ID_ATI && radeon.device == 0x6821;
}

int main(void)
{
	struct pci_identity intel = { 0x8086, 0x0d26 };
	struct pci_identity radeon = { 0x1002, 0x6821 };

	if (!crackbook_ids_match(intel, radeon))
		return 1;
	/* AMD's CPU/chipset vendor ID must not accidentally qualify as Radeon. */
	radeon.vendor = 0x1022;
	return crackbook_ids_match(intel, radeon);
}
EOF
"$tmp/check"
echo 'Pinned PCI vendor numeric regression passed: Intel 8086 and Radeon 1002 accepted; AMD 1022 rejected.'
