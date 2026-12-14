#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
helper=$repo/scripts/inspect-applesmc-charge-keys.sh
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

expect_fail() {
	local label=$1 root=$2
	if APPLESMC_SYSFS_ROOT="$root/platform" "$helper" >"$tmp/$label.out" 2>"$tmp/$label.err"; then
		echo "FAIL: $label unexpectedly succeeded" >&2
		exit 1
	fi
}

root=$(mktemp -d "$tmp/valid.XXXX")
fixture_dir="$root/platform/applesmc.768"
mkdir -p "$fixture_dir"
printf '01\n' > "$fixture_dir/key_count"
: > "$fixture_dir/key_at_index"
printf 'BCLM\n' > "$fixture_dir/key_at_index_name"
printf 'ui16\n' > "$fixture_dir/key_at_index_type"
printf '02\n' > "$fixture_dir/key_at_index_data_length"
printf '\001\002' > "$fixture_dir/key_at_index_data"
APPLESMC_SYSFS_ROOT="$root/platform" "$helper" > "$tmp/valid.out"
grep -q 'key=BCLM type=ui16 length=2 data=0102' "$tmp/valid.out"

root=$(mktemp -d "$tmp/raced.XXXX")
fixture_dir="$root/platform/applesmc.768"
mkdir -p "$fixture_dir"
printf '1\n' > "$fixture_dir/key_count"
: > "$fixture_dir/key_at_index"
mkfifo "$fixture_dir/key_at_index_name"
printf 'ui8\n' > "$fixture_dir/key_at_index_type"
printf '1\n' > "$fixture_dir/key_at_index_data_length"
printf '\001' > "$fixture_dir/key_at_index_data"
(
	printf 'BCLM\n' > "$fixture_dir/key_at_index_name"
	sleep 0.1
	printf 'OTHER\n' > "$fixture_dir/key_at_index_name"
) &
writer_pid=$!
expect_fail selector-race "$root"
wait "$writer_pid"
grep -q 'selector changed while reading' "$tmp/selector-race.err"

root=$(mktemp -d "$tmp/count.XXXX")
fixture_dir="$root/platform/applesmc.768"
mkdir -p "$fixture_dir"
printf '4097\n' > "$fixture_dir/key_count"
: > "$fixture_dir/key_at_index"
for attr in key_at_index_name key_at_index_type key_at_index_data_length key_at_index_data; do : > "$fixture_dir/$attr"; done
expect_fail excessive-key-count "$root"
grep -q 'exceeds safety limit' "$tmp/excessive-key-count.err"

root=$(mktemp -d "$tmp/malformed-count.XXXX")
fixture_dir="$root/platform/applesmc.768"
mkdir -p "$fixture_dir"
printf '12x\n' > "$fixture_dir/key_count"
: > "$fixture_dir/key_at_index"
expect_fail malformed-key-count "$root"
grep -q 'invalid applesmc key count' "$tmp/malformed-key-count.err"

root=$(mktemp -d "$tmp/count-width.XXXX")
fixture_dir="$root/platform/applesmc.768"
mkdir -p "$fixture_dir"
printf '99999999999\n' > "$fixture_dir/key_count"
: > "$fixture_dir/key_at_index"
expect_fail excessive-key-count-width "$root"
grep -q 'invalid applesmc key count width' "$tmp/excessive-key-count-width.err"

root=$(mktemp -d "$tmp/length.XXXX")
fixture_dir="$root/platform/applesmc.768"
mkdir -p "$fixture_dir"
printf '1\n' > "$fixture_dir/key_count"
: > "$fixture_dir/key_at_index"
printf 'BCLM\n' > "$fixture_dir/key_at_index_name"
printf 'ui8\n' > "$fixture_dir/key_at_index_type"
printf '33\n' > "$fixture_dir/key_at_index_data_length"
: > "$fixture_dir/key_at_index_data"
expect_fail excessive-data-length "$root"
grep -q 'exceeds applesmc limit' "$tmp/excessive-data-length.err"

root=$(mktemp -d "$tmp/malformed-length.XXXX")
fixture_dir="$root/platform/applesmc.768"
mkdir -p "$fixture_dir"
printf '1\n' > "$fixture_dir/key_count"
: > "$fixture_dir/key_at_index"
printf 'BCLM\n' > "$fixture_dir/key_at_index_name"
printf 'ui8\n' > "$fixture_dir/key_at_index_type"
printf 'bad\n' > "$fixture_dir/key_at_index_data_length"
: > "$fixture_dir/key_at_index_data"
expect_fail malformed-data-length "$root"
grep -q 'invalid length for BCLM' "$tmp/malformed-data-length.err"

root=$(mktemp -d "$tmp/short.XXXX")
fixture_dir="$root/platform/applesmc.768"
mkdir -p "$fixture_dir"
printf '1\n' > "$fixture_dir/key_count"
: > "$fixture_dir/key_at_index"
printf 'BFCL\n' > "$fixture_dir/key_at_index_name"
printf 'ui8\n' > "$fixture_dir/key_at_index_type"
printf '2\n' > "$fixture_dir/key_at_index_data_length"
printf '\001' > "$fixture_dir/key_at_index_data"
expect_fail short-read "$root"
grep -q 'short or invalid data read' "$tmp/short-read.err"

echo 'PASS: bounded key scan, malformed/oversized count and length rejection, exact reads, selector recheck, and BCLM output'
