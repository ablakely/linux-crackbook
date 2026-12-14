#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
patch_tree=${PATCH_SOURCE_TREE:-$root/build/patch-validation}
kunit_tree=${KUNIT_SOURCE_TREE:-$root/build/kunit-source}
pristine_tree=${PRISTINE_SOURCE_TREE:-$root/build/runtimepm-pristine}

[[ -s $patch_tree/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c ]] || {
	echo "required cumulative patch fixture missing: $patch_tree" >&2
	echo 'run scripts/validate-source.sh against the pinned Linux 6.18.67 source tree first' >&2
	exit 2
}
for tree in "$kunit_tree" "$pristine_tree"; do
	[[ -s $tree/Makefile ]] || {
		echo "required full source fixture missing: $tree" >&2
		exit 2
	}
done

if [[ -z ${IASL:-} ]]; then
	if command -v iasl >/dev/null 2>&1; then
		IASL=$(command -v iasl)
	elif [[ -x $root/build/acpica-review/root/usr/bin/iasl ]]; then
		IASL=$root/build/acpica-review/root/usr/bin/iasl
	else
		echo 'iasl is required; set IASL to the isolated pinned ACPICA executable' >&2
		exit 2
	fi
fi
export IASL

tests_run=0
for test in "$root"/tests/test-*.sh; do
	name=${test##*/}
	case $name in
		test-acpi-pr3-script.sh)
			bash "$test" "${ACPI_EVIDENCE_DIR:-$HOME/crackbook-qualification/runtime-pm}"
			;;
		test-amdgpu-display-runpm-ref-count.sh|test-pci-vendor-identities.sh)
			bash "$test" "$pristine_tree"
			;;
		test-amd-dc-status-mapping.sh|test-amdgpu-delayed-init-pm-order.sh|test-gmux-remove-device-loss.sh|test-gmux-suspend-static-blockers.sh|test-gpu-hda-runtime-link.sh)
			bash "$test" "$kunit_tree"
			;;
		test-verde-failed-fini-inventory.sh)
			bash "$test" "$pristine_tree"
			;;
		test-gmux-*.sh)
			bash "$test" "$patch_tree"
			;;
		test-switcheroo-gmux-domain.sh)
			bash "$test" "$kunit_tree"
			;;
		*)
			bash "$test"
			;;
	esac
	((tests_run += 1))
done

echo "PASS: $tests_run shell regression scripts"
