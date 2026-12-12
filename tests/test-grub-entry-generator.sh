#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd)
generator=$root/scripts/gen-grub-hybrid-entries.sh
args=(--boot-uuid 12345678-1234-1234-1234-123456789abc --linux-path /vmlinuz-crackbook \
	--initrd-path /initramfs-crackbook.img \
	--kernel-args 'root=UUID=deadbeef rw quiet')
first=$("$generator" "${args[@]}")
second=$("$generator" "${args[@]}")
[[ $first == "$second" ]]
[[ $(grep -c '^menuentry ' <<<"$first") == 2 ]]
grep -Fq "apple_gmux.force_igd=1 initcall_blacklist=sysfb_init" <<<"$first"
grep -Fq 'apple_gmux.force_igd=0' <<<"$first"
grep -Fq 'search --no-floppy --fs-uuid --set=root 12345678-1234-1234-1234-123456789abc' <<<"$first"
grep -Fq "menuentry 'Linux CrackBook Radeon recovery'" <<<"$first"
if "$generator" "${args[@]}" --kernel-args 'root=UUID=x; reboot' >/dev/null 2>&1; then
	echo 'unsafe kernel arguments were accepted' >&2
	exit 1
fi
if "$generator" --boot-uuid not-a-uuid --linux-path /vmlinuz --initrd-path /initrd \
	--kernel-args 'root=UUID=x' >/dev/null 2>&1; then
	echo 'invalid UUID was accepted' >&2
	exit 1
fi
if "$generator" --boot-uuid 12345678-1234-1234-1234-123456789abc \
	--linux-path /vmlinuz --initrd-path /initrd \
	--kernel-args 'root=UUID=x apple_gmux.force_igd=0' >/dev/null 2>&1; then
	echo 'generator-controlled argument override was accepted' >&2
	exit 1
fi
if "$generator" --boot-uuid 1234 --linux-path /boot/../vmlinuz \
	--initrd-path /initrd --kernel-args 'root=UUID=x' >/dev/null 2>&1; then
	echo 'path traversal was accepted' >&2
	exit 1
fi
echo 'GRUB entry generator regression checks passed'
