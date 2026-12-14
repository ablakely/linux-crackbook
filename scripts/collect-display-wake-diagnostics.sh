#!/usr/bin/env bash
# Read-only capture helper for the MacBookPro11,5 Radeon display-wake issue.
set -uo pipefail

label=${1:-capture}
if [[ ! $label =~ ^[A-Za-z0-9._-]{1,32}$ ]]; then
	echo 'label must contain 1-32 letters, digits, dot, underscore, or dash' >&2
	exit 2
fi
stamp=$(date -u +%Y%m%dT%H%M%SZ)
out=${2:-${HOME:-.}/crackbook-display-wake-${label}-${stamp}}
sysfs_root=${CRACKBOOK_SYSFS_ROOT:-/sys}
debugfs_root=${CRACKBOOK_DEBUGFS_ROOT:-/sys/kernel/debug}
if ! mkdir -m 700 -- "$out"; then
	echo "cannot create capture directory: $out" >&2
	exit 1
fi

capture() {
	local name=$1
	local command_status
	shift
	{
		printf 'command:'
		printf ' %q' "$@"
		printf '\n'
		if command -v "$1" >/dev/null 2>&1; then
			"$@"
			command_status=$?
			printf '\nexit status: %d\n' "$command_status"
		else
			printf 'unavailable: %s\n' "$1"
		fi
	} >"$out/$name.txt" 2>&1
}

# sysfs attributes are normally tiny, but driver callbacks can block while a
# device is unhealthy. Bound both time and bytes so a diagnostic capture can
# still finish and preserve the surrounding evidence.
read_sysfs() {
	local path=$1
	local status
	timeout --signal=TERM --kill-after=1s 2s head -c 65536 -- "$path"
	status=$?
	if (( status != 0 )); then
		printf '\n[read failed or timed out: status %d]\n' "$status"
	fi
}

{
	printf 'label=%s\n' "$label"
	printf 'captured_utc=%s\n' "$stamp"
	printf 'hostname=%s\n' "$(hostname 2>/dev/null || echo unknown)"
	printf 'kernel=%s\n' "$(uname -r 2>/dev/null || echo unknown)"
	printf 'display=%s\n' "${DISPLAY:-unset}"
	printf 'boot_id='
	cat /proc/sys/kernel/random/boot_id 2>/dev/null || true
} >"$out/metadata.txt"

capture kernel-command-line cat /proc/cmdline
capture gpu-pci timeout 10s lspci -nnvv -s 00:01.0 -s 00:02.0 -s 01:00.0 -s 01:00.1
capture switcheroo timeout 5s cat "$debugfs_root/vgaswitcheroo/switch"
capture recent-kernel-journal timeout 15s journalctl -k -b --no-pager --since '10 minutes ago' --lines=2000
capture recent-system-journal timeout 15s journalctl -b --no-pager --since '10 minutes ago' --lines=2000

{
	for device in 0000:00:02.0 0000:01:00.0 0000:01:00.1; do
		base=$sysfs_root/bus/pci/devices/$device
		printf '\n[%s]\n' "$device"
		for property in vendor device subsystem_vendor subsystem_device power/control \
			power/runtime_status power/runtime_suspended_time; do
			if [[ -r $base/$property ]]; then
				printf '%s=' "$property"
				read_sysfs "$base/$property"
			fi
		done
	done
} >"$out/pci-runtime-status.txt" 2>&1

{
	for connector in "$sysfs_root"/class/drm/card*-*; do
		[[ -e $connector ]] || continue
		printf '\n[%s]\n' "${connector##*/}"
		for property in status enabled dpms modes; do
			if [[ -r $connector/$property ]]; then
				printf '%s:\n' "$property"
				read_sysfs "$connector/$property"
			fi
		done
	done
} >"$out/drm-connectors.txt" 2>&1

if [[ -r $debugfs_root/dri/0/state || -r $debugfs_root/dri/1/state ]]; then
	{
		for state in "$debugfs_root"/dri/*/state; do
			[[ -r $state ]] || continue
			printf '\n[%s]\n' "$state"
			timeout 5s head -c 1048576 -- "$state"
			printf '\n[state read exit status: %d]\n' "$?"
		done
	} >"$out/drm-atomic-state.txt" 2>&1
fi

if [[ -n ${DISPLAY:-} ]]; then
	capture xrandr-providers timeout 5s xrandr --listproviders
	capture xrandr-query timeout 5s xrandr --query
	capture xrandr-verbose timeout 10s xrandr --verbose
else
	printf 'DISPLAY is unset; run from the Xorg session for xrandr output.\n' >"$out/xrandr-unavailable.txt"
fi

user_home=${HOME:-.}
for logfile in "$user_home"/.local/share/xorg/Xorg.0.log /var/log/Xorg.0.log; do
	if [[ -r $logfile ]]; then
		name=$(printf '%s' "$logfile" | tr '/' '_')
		tail -n 3000 -- "$logfile" >"$out/${name}.txt" 2>&1
	fi
done

printf 'capture directory: %s\n' "$out"
printf 'This helper only reads diagnostics and writes files in the capture directory.\n'
