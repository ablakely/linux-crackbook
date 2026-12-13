#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
script="$root/scripts/collect-display-wake-diagnostics.sh"

grep -Fq 'capture gpu-pci timeout 10s lspci' "$script"
grep -Fq 'capture switcheroo timeout 5s cat' "$script"
grep -Fq 'timeout 15s journalctl -k -b --no-pager --since' "$script"
grep -Fq 'timeout 15s journalctl -b --no-pager --since' "$script"
grep -Fq -- '--lines=2000' "$script"
grep -Fq 'timeout 5s head -c 1048576 -- "$state"' "$script"
grep -Fq 'timeout 5s xrandr --listproviders' "$script"
grep -Fq 'timeout 10s xrandr --verbose' "$script"
echo 'PASS: display-wake collector applies time and output bounds to PCI, journals, DRM state, and XRandR queries'
