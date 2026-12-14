#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
bash -n "$root/scripts/run-tests.sh"
gmux="$root/patches/0002-apple-gmux-indexed-igd-routing.patch"
pkg="$root/PKGBUILD"
source_tree=${1:-$root/build/runtimepm-pristine}
"$root/tests/test-patch-inventory-consistency.sh"
"$root/tests/test-build-jobs-cap.sh"
"$root/tests/test-detached-signature.sh"
"$root/tests/test-discover-arch-lts-commit.sh"
bash "$root/tests/test-pacman-repository-channels.sh"
grep -Fq 'vupdate_workqueue' "$root/patches/0031-amdgpu-dm-drain-vrr-offload-work.patch"
grep -Fq 'flush_workqueue(dm->vupdate_workqueue)' "$root/patches/0032-amdgpu-dm-flush-vrr-before-d3.patch"
grep -Fq 'fbcon_fb_registered(fb_info);' "$root/patches/0039-fbmem-ignore-fbcon-takeover-failure.patch"
grep -Fq 'static bool force_igd;' "$gmux"
grep -Fq 'module_param(force_igd, bool, 0444);' "$gmux"
grep -Fq 'DMI_SYS_VENDOR, "Apple Inc."' "$gmux"
grep -Fq 'DMI_PRODUCT_NAME, "MacBookPro11,5"' "$gmux"
grep -Fq 'PCI_DEVFN(2, 0)' "$gmux"
grep -Fq 'PCI_DEVFN(0, 0)' "$gmux"
grep -Fq '(*igd)->device != 0x0d26' "$gmux"
grep -Fq '(*dis)->vendor != PCI_VENDOR_ID_ATI' "$gmux"
! grep -Fq '(*dis)->vendor != PCI_VENDOR_ID_AMD' "$gmux"
grep -Fq '(*dis)->device != 0x6821' "$gmux"
grep -Fq 'type != APPLE_GMUX_TYPE_INDEXED' "$gmux"
grep -Fq 'pci_dev_put(*igd)' "$gmux"
grep -Fq 'pci_dev_put(*dis)' "$gmux"
grep -Fq 'force_igd: GMUX route readback failed' "$gmux"
grep -Fq 'gmux_force_igd_rollback(gmux_data)' "$gmux"
grep -Fq 'CONFIG_LOCALVERSION' "$root/config.x86_64"
grep -Fq 'bool amdgpu_gmux_runpm;' "$root/patches/0006-amdgpu-indexed-gmux-runtime-pm.patch"
grep -Fq 'module_param_named(gmux_runpm, amdgpu_gmux_runpm, bool, 0444);' \
	"$root/patches/0006-amdgpu-indexed-gmux-runtime-pm.patch"
grep -Fq 'amdgpu_runtime_pm != -1' "$root/patches/0006-amdgpu-indexed-gmux-runtime-pm.patch"
grep -Fq 'amdgpu_gmux_external_unplugged' "$root/patches/0010-amdgpu-gmux-external-route-policy.patch"
grep -Fq 'external_unplugged_policy' "$root/patches/0010-amdgpu-gmux-external-route-policy.patch"
grep -Fq 'init_completion(&gmux_data->powerchange_done)' \
	"$root/patches/0011-apple-gmux-initialize-completion-before-notify.patch"
grep -Fq 'amdgpu_device_detect_runtime_pm_mode(adev)' \
	"$root/patches/0012-amdgpu-detect-runtime-pm-once.patch"
grep -Fq 'partial-suspend rollback failed' \
	"$root/patches/0013-amdgpu-gmux-suspend-rollback.patch"
grep -Fq 'vga_switcheroo_init_domain_pm_ops_gmux' \
	"$root/patches/0014-vga-switcheroo-gmux-only-readiness.patch"
grep -Fq 'pm_runtime_resume_and_get(dev->dev)' \
	"$root/patches/0015-amdgpu-gmux-postclose-resume-failure.patch"
grep -Fq 'apple_gmux_client_cleanup_access_allowed' \
	"$root/patches/0015-amdgpu-gmux-postclose-resume-failure.patch"
grep -Fq 'gmux_client_cleanup_access_test' \
	"$root/patches/0016-amdgpu-gmux-postclose-access-test.patch"
grep -Fq 'return ret;' \
	"$root/patches/0017-amdgpu-gmux-suspend-rollback-error.patch"
grep -Fq 'fpriv->gmux_runtime_ref = true;' \
	"$root/patches/0018-amdgpu-gmux-open-file-cleanup-gate.patch"
grep -Fq 'filelist_internal' \
	"$root/patches/0019-amdgpu-gmux-internal-client-suspend-gate.patch"
grep -Fq 'amdgpu_gmux_check_system_sleep_users' \
	"$root/patches/0020-amdgpu-gmux-system-sleep-client-gate.patch"
grep -Fq 'apple_gmux_register_access_allowed' \
	"$root/patches/0008-amdgpu-gmux-off-access-guards.patch"
grep -Fq 'pm_runtime_get_if_active(adev->dev)' \
	"$root/patches/0008-amdgpu-gmux-off-access-guards.patch"
grep -Eq '^pkgrel=[1-9][0-9]*$' "$pkg"
grep -Fq 'pkgbase=linux-crackbook' "$pkg"
grep -Fq 'linux-crackbook-headers' "$pkg" || grep -Fq '"$pkgbase-headers"' "$pkg"
grep -Fq 'fbcon_for_each_registered_fb(i)' \
	"$root/patches/0021-fbcon-select-registered-handoff.patch"
"$root/tests/test-fbcon-registered-handoff.sh"
grep -Fq 'amdgpu_device_skip_hw_access(adev)' \
	"$root/patches/0022-amdgpu-dm-guard-irq-on-gmux-loss.patch"
grep -Fq 'GPU access unavailable; skipping KMS hardware shutdown' \
	"$root/patches/0023-amdgpu-skip-kms-shutdown-on-device-loss.patch"
grep -Fq 'complete_all(&adev->gmux_remove_done)' \
	"$root/patches/0024-amdgpu-gmux-release-remove-serialization.patch"
grep -Fq 'amdgpu_irq_quiesce(adev)' \
	"$root/patches/0025-amdgpu-gmux-quiesce-irq-after-access-loss.patch"
grep -Fq 'skipping IP state changes' \
	"$root/patches/0026-amdgpu-gmux-skip-ip-ungate-after-access-loss.patch"
grep -Fq 'skipping interrupt disable callbacks' \
	"$root/patches/0027-amdgpu-gmux-skip-irq-disable-callbacks-after-access-loss.patch"
grep -Fq 'EXPORT_SYMBOL_GPL(vga_set_default_device)' "$root/patches/0002-apple-gmux-indexed-igd-routing.patch"
"$root/tests/test-pci-vendor-identities.sh" "$source_tree"
if [[ -s "$root/build/kunit-source/drivers/gpu/vga/vga_switcheroo.c" ]]; then
	bash "$root/tests/test-switcheroo-gmux-domain.sh" "$root/build/kunit-source"
fi
if [[ -s "$root/build/patch-validation/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c" ]]; then
	bash "$root/tests/test-fbmem-ignore-fbcon-error.sh" "$root/build/patch-validation"
	bash "$root/tests/test-gmux-indexed-locking.sh" "$root/build/patch-validation"
	"$root/tests/test-gmux-suspend-rollback-error.sh" "$root/build/patch-validation"
	"$root/tests/test-gmux-open-file-gate.sh" "$root/build/patch-validation"
	"$root/tests/test-gmux-internal-client-gate.sh" "$root/build/patch-validation"
	"$root/tests/test-gmux-system-sleep-gate.sh" "$root/build/patch-validation"
	bash "$root/tests/test-gmux-system-sleep-pm-unwind.sh" "$root/build/patch-validation" "$root/build/runtimepm-pristine"
	"$root/tests/test-gmux-dm-irq-guard.sh" "$root/build/patch-validation"
	"$root/tests/test-gmux-dm-work-guard.sh" "$root/build/patch-validation"
	"$root/tests/test-gmux-dm-async-work-guard.sh" "$root/build/patch-validation"
	"$root/tests/test-gmux-idle-work-drain.sh" "$root/build/patch-validation"
	bash "$root/tests/test-gmux-vrr-work-drain.sh" "$root/build/patch-validation"
	bash "$root/tests/test-gmux-vrr-suspend-drain.sh" "$root/build/patch-validation"
	"$root/tests/test-gmux-remove-device-loss.sh" "$root/build/kunit-source"
fi
if [[ -s "$root/build/kunit-source/drivers/gpu/drm/amd/display/dc/inc/core_status.h" ]]; then
	"$root/tests/test-amd-dc-status-mapping.sh" "$root/build/kunit-source"
fi
if [[ -s "$root/build/runtimepm-pristine/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c" ]]; then
	"$root/tests/test-amdgpu-display-runpm-ref-count.sh" "$root/build/runtimepm-pristine"
	bash "$root/tests/test-verde-failed-fini-inventory.sh" "$root/build/runtimepm-pristine"
fi
if [[ -s "$root/build/kunit-source/drivers/gpu/drm/clients/drm_fbdev_client.c" ]]; then
	"$root/tests/test-gmux-suspend-static-blockers.sh" "$root/build/kunit-source"
fi
echo 'Static guards, default-disabled parameter, VGA export, and package naming verified.'

bash "$root/tests/test-gmux-dm-irq-lifetime.sh" "$root/build/patch-validation"

bash "$root/tests/test-gmux-hpd-work-reference.sh" "$root/build/patch-validation"

bash "$root/tests/test-gmux-pci-resume-quiesce.sh" "$root/build/patch-validation"
bash "$root/tests/test-amdgpu-delayed-init-pm-order.sh" "$root/build/kunit-source"
bash "$root/tests/test-gmux-suspend-stage.sh" "$root/build/patch-validation"
