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
grep -Fq 'read_sysfs() {' "$script"
grep -Fq 'timeout --signal=TERM --kill-after=1s 2s head -c 65536 -- "$path"' "$script"
grep -Fq 'read_sysfs "$base/$property"' "$script"
grep -Fq 'read_sysfs "$connector/$property"' "$script"
grep -Fq 'read failed or timed out: status' "$script"
echo 'PASS: display-wake collector bounds PCI/connector sysfs reads, journals, DRM state, and XRandR queries'
