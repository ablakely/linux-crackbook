#!/usr/bin/env bash
set -euo pipefail

# This changes only applesmc's temporary key_at_index sysfs selector. It never
# writes an SMC key. Run without another process using key_at_index_* because
# the selector is shared by the driver.
sysfs_root=${APPLESMC_SYSFS_ROOT:-/sys/devices/platform}
max_keys=4096
max_data_length=32 # APPLESMC_MAX_DATA_LENGTH in the pinned Linux 6.18.67 source

dev=
for path in "$sysfs_root"/applesmc.*; do
	if [[ -r "$path/key_count" && -w "$path/key_at_index" ]]; then
		dev=$path
		break
	fi
done
[[ -n "$dev" ]] || { echo 'applesmc indexed interface not found' >&2; exit 1; }

count=$(<"$dev/key_count")
[[ $count =~ ^[0-9]+$ ]] || { echo 'invalid applesmc key count' >&2; exit 1; }
[[ ${#count} -le 10 ]] || { echo 'invalid applesmc key count width' >&2; exit 1; }
count_num=$((10#$count))
(( count_num <= max_keys )) || {
	echo "applesmc key count $count exceeds safety limit $max_keys" >&2
	exit 1
}
[[ -r "$dev/key_at_index_name" && -r "$dev/key_at_index_type" &&
	-r "$dev/key_at_index_data_length" && -r "$dev/key_at_index_data" ]] || {
	echo 'applesmc indexed read attributes are incomplete' >&2
	exit 1
}

printf 'device=%s\nkey_count=%s\n' "$dev" "$count"
found=0
for ((idx = 0; idx < count_num; idx++)); do
	printf '%s\n' "$idx" > "$dev/key_at_index"
	key=$(<"$dev/key_at_index_name")
	[[ $key == BCLM || $key == BFCL ]] || continue
	found=1
	type=$(<"$dev/key_at_index_type")
	length=$(<"$dev/key_at_index_data_length")
	[[ $length =~ ^[0-9]+$ ]] || { echo "invalid length for $key" >&2; exit 1; }
	[[ ${#length} -le 2 ]] || { echo "invalid length width for $key" >&2; exit 1; }
	length_num=$((10#$length))
	(( length_num <= max_data_length )) || {
		echo "length $length for $key exceeds applesmc limit $max_data_length" >&2
		exit 1
	}
	hex=$(od -An -v -N "$length_num" -tx1 "$dev/key_at_index_data" | tr -d ' \n')
	[[ ${#hex} -eq $((length_num * 2)) && $hex =~ ^[[:xdigit:]]*$ ]] || {
		echo "short or invalid data read for $key: expected $length_num bytes" >&2
		exit 1
	}
	key_after=$(<"$dev/key_at_index_name")
	[[ $key_after == "$key" ]] || {
		echo "applesmc key selector changed while reading index $idx ($key -> $key_after)" >&2
		exit 1
	}
	printf 'index=%s key=%s type=%s length=%s data=' "$idx" "$key" "$type" "$length_num"
	printf '%s' "$hex"
	printf '\n'
done
(( found )) || echo 'BCLM and BFCL keys not present'
