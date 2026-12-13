#!/usr/bin/env bash
# Print additive GRUB menu entries. This script never edits a GRUB config.
set -euo pipefail

usage() {
	cat >&2 <<'EOF'
Usage: gen-grub-hybrid-entries.sh --boot-uuid UUID --linux-path PATH \
       --initrd-path PATH --kernel-args 'ARGS'

Print additive menuentries (hybrid with PM disabled, experimental PM opt-in,
and Radeon fallback) to stdout.
Review and integrate them manually into a separate GRUB custom entry file.
EOF
}

boot_uuid=
linux_path=
initrd_path=
kernel_args=
while (($#)); do
	case "$1" in
		--boot-uuid) (($# >= 2)) || { usage; exit 2; }; boot_uuid=$2; shift 2 ;;
		--linux-path) (($# >= 2)) || { usage; exit 2; }; linux_path=$2; shift 2 ;;
		--initrd-path) (($# >= 2)) || { usage; exit 2; }; initrd_path=$2; shift 2 ;;
		--kernel-args) (($# >= 2)) || { usage; exit 2; }; kernel_args=$2; shift 2 ;;
		-h|--help) usage; exit 0 ;;
		*) usage; exit 2 ;;
	esac
done

[[ $boot_uuid =~ ^[A-Fa-f0-9]{8}(-[A-Fa-f0-9]{4}){3}-[A-Fa-f0-9]{12}$ ]] || {
	echo 'invalid boot UUID' >&2
	exit 2
}
valid_grub_path() {
	[[ $1 == /* && $1 != *..* && $1 =~ ^/[A-Za-z0-9_./+-]+$ ]]
}
valid_grub_path "$linux_path" || { echo 'invalid GRUB kernel path' >&2; exit 2; }
valid_grub_path "$initrd_path" || { echo 'invalid GRUB initrd path' >&2; exit 2; }
[[ -n $kernel_args && $kernel_args != *$'\n'* && $kernel_args != *$'\r'* &&
	$kernel_args =~ ^[A-Za-z0-9_.=/,:+-]+([[:space:]][A-Za-z0-9_.=/,:+-]+)*$ ]] || {
	echo 'invalid kernel arguments' >&2; exit 2;
}

root_arg_count=0
for arg in $kernel_args; do
	if [[ $arg == root=* ]]; then
		((root_arg_count += 1))
	fi
	case "$arg" in
		apple_gmux.force_igd=*|apple_gmux.runpm=*|amdgpu.gmux_runpm=*|amdgpu.gmux_external_unplugged=*|amdgpu.runtime_pm=*|initcall_blacklist=*|init=*|rd.break|rd.shell|single|rescue|emergency|1|systemd.unit=*|module.sig_enforce=0|lockdown=none|pcie_aspm=force|radeon.si_support=*|amdgpu.si_support=*|acpi_backlight=*|amdgpu.dc=*|amdgpu.runpm=*|radeon.runpm=*|nouveau.runpm=*|amdgpu.gpu_recovery=0|nomodeset|i915.modeset=0|amdgpu.modeset=0|radeon.modeset=0|module_blacklist=*|modprobe.blacklist=*|rd.driver.blacklist=*|vfio-pci.ids=*|acpi=off|pci=noacpi|iommu=off|amd_iommu=off|intel_iommu=off)
			echo "kernel argument is set by this generator: $arg" >&2
			exit 2
			;;
	esac
done
[[ $root_arg_count == 1 ]] || { echo 'kernel arguments must contain exactly one root= argument' >&2; exit 2; }

common_args="$kernel_args radeon.si_support=0 amdgpu.si_support=1 acpi_backlight=native amdgpu.dc=1"
cat <<EOF
# Additive entries for Linux CrackBook. Existing Arch entries remain untouched.
menuentry 'Linux CrackBook hybrid Intel (runtime PM disabled)' --id crackbook-hybrid {
    search --no-floppy --fs-uuid --set=root $boot_uuid
    linux $linux_path $common_args apple_gmux.force_igd=1 amdgpu.gmux_runpm=0 initcall_blacklist=sysfb_init
    initrd $initrd_path
}

menuentry 'Linux CrackBook hybrid Intel (GMUX runtime PM; no external display/audio)' --id crackbook-hybrid-gmux-runpm {
    search --no-floppy --fs-uuid --set=root $boot_uuid
    linux $linux_path $common_args apple_gmux.force_igd=1 amdgpu.gmux_runpm=1 amdgpu.gmux_external_unplugged=1 initcall_blacklist=sysfb_init
    initrd $initrd_path
}

menuentry 'Linux CrackBook Radeon recovery' --id crackbook-radeon {
    search --no-floppy --fs-uuid --set=root $boot_uuid
    linux $linux_path $common_args apple_gmux.force_igd=0 amdgpu.gmux_runpm=0
    initrd $initrd_path
}
EOF
