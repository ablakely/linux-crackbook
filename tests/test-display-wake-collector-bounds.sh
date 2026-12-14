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

# Exercise a blocked sysfs open and oversized connector attribute using an
# isolated fake sysfs root. The fake lspci/journalctl commands keep this test
# independent of host diagnostics and hardware.
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
sys="$tmp/sys"
fakebin="$tmp/bin"
out="$tmp/capture"
mkdir -p "$fakebin" "$tmp/home" "$sys/bus/pci/devices/0000:00:02.0/power" \
	"$sys/class/drm/card0-eDP-1" "$tmp/debugfs/vgaswitcheroo"
for tool in lspci journalctl; do
	cat >"$fakebin/$tool" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
	chmod +x "$fakebin/$tool"
done
for property in vendor device subsystem_vendor subsystem_device power/runtime_status power/runtime_suspended_time; do
	case $property in
		power/*) continue ;;
	esac
	printf '0x0000\n' >"$sys/bus/pci/devices/0000:00:02.0/$property"
done
mkfifo "$sys/bus/pci/devices/0000:00:02.0/power/control"
printf 'connected\n' >"$sys/class/drm/card0-eDP-1/status"
printf 'enabled\n' >"$sys/class/drm/card0-eDP-1/enabled"
printf 'fake switcheroo state\n' >"$tmp/debugfs/vgaswitcheroo/switch"
python3 - "$sys/class/drm/card0-eDP-1/modes" <<'PY'
from pathlib import Path
import sys
Path(sys.argv[1]).write_text("1920x1080\n" * 12000)
PY
CRACKBOOK_SYSFS_ROOT="$sys" CRACKBOOK_DEBUGFS_ROOT="$tmp/debugfs" \
	HOME="$tmp/home" PATH="$fakebin:$PATH" \
	DISPLAY= bash "$script" bounds "$out" >"$tmp/stdout" 2>"$tmp/stderr" &
collector_pid=$!
started=$(date +%s)
wait "$collector_pid"
elapsed=$(($(date +%s) - started))
(( elapsed < 8 )) || { echo "FAIL: blocked sysfs read took ${elapsed}s" >&2; exit 1; }
grep -q 'read failed or timed out: status 124' "$out/pci-runtime-status.txt"
grep -q 'fake switcheroo state' "$out/switcheroo.txt"
[[ $(wc -c <"$out/drm-connectors.txt") -lt 66000 ]] || {
	echo 'FAIL: connector sysfs output exceeded the configured byte bound' >&2
	exit 1
}
echo 'PASS: display-wake collector bounds PCI/connector reads; synthetic blocked sysfs read timed out and output stayed capped'
