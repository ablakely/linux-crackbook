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
[[ $(grep -c '^menuentry ' <<<"$first") == 3 ]]
grep -Fq "apple_gmux.force_igd=1 amdgpu.gmux_runpm=0 initcall_blacklist=sysfb_init" <<<"$first"
grep -Fq "apple_gmux.force_igd=1 amdgpu.gmux_runpm=1 amdgpu.gmux_external_unplugged=1 initcall_blacklist=sysfb_init" <<<"$first"
grep -Fq 'apple_gmux.force_igd=0 amdgpu.gmux_runpm=0' <<<"$first"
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
if "$generator" --boot-uuid 12345678-1234-1234-1234-123456789abc \
	--linux-path /boot/../vmlinuz \
	--initrd-path /initrd --kernel-args 'root=UUID=x' >/dev/null 2>&1; then
	echo 'path traversal was accepted' >&2
	exit 1
fi

unsafe_args_list=($'root=UUID=x\nreboot' $'root=UUID=x\rreboot' \
	'root=UUID=x amdgpu.runpm=1' 'root=UUID=x nomodeset' \
	'root=UUID=x amdgpu.runtime_pm=-2' \
	'root=UUID=x apple_gmux.runpm=1' \
	'root=UUID=x amdgpu.gmux_runpm=1' \
	'root=UUID=x amdgpu.gmux_external_unplugged=1' \
	'root=UUID=x vfio-pci.ids=1002:6821' 'root=UUID=x acpi=off' \
	'root=UUID=x amdgpu.gpu_recovery=0' 'root=UUID=x init=/bin/sh' \
	'root=UUID=x rd.break' 'root=UUID=x pcie_aspm=force' \
	'root=UUID=x iommu=off')
for unsafe_args in "${unsafe_args_list[@]}"; do
	if "$generator" --boot-uuid 12345678-1234-1234-1234-123456789abc \
		--linux-path /vmlinuz --initrd-path /initrd \
		--kernel-args "$unsafe_args" >/dev/null 2>&1; then
		echo "unsafe or conflicting kernel arguments were accepted: $unsafe_args" >&2
		exit 1
	fi
done

for bad_root_args in 'rw quiet' 'root=UUID=a root=UUID=b'; do
	if "$generator" --boot-uuid 12345678-1234-1234-1234-123456789abc \
		--linux-path /vmlinuz --initrd-path /initrd \
		--kernel-args "$bad_root_args" >/dev/null 2>&1; then
		echo "missing/duplicate root argument was accepted: $bad_root_args" >&2
		exit 1
	fi
done

custom_args=$("$generator" --boot-uuid 12345678-1234-1234-1234-123456789abc \
	--linux-path /EFI/Linux/vmlinuz-crackbook \
	--initrd-path /EFI/Linux/initramfs-crackbook.img \
	--kernel-args 'root=UUID=deadbeef rw quiet splash acpi_osi=Linux')
grep -Fq 'root=UUID=deadbeef rw quiet splash acpi_osi=Linux' <<<"$custom_args"
echo 'GRUB entry generator regression checks passed'
