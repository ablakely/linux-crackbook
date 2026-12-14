#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
mode=${1:?usage: build-fingerprint.sh record|verify [kernel-source-dir]}
src=${2:-$root/build/linux-crackbook/src/linux-6.18.67}
src=$(realpath "$src")
fingerprint_jobs=${FINGERPRINT_JOBS:-8}
[[ $fingerprint_jobs =~ ^[1-9][0-9]*$ ]] || {
  echo 'FINGERPRINT_JOBS must be a positive integer' >&2
  exit 2
}
stamp="$root/build/completed-build.sha256"
patches=(
  0001-add-sysctl-to-allow-disabling-unprivileged-CLONE_NEW.patch
  0002-drm-amdgpu-avoid-memory-allocation-in-the-critical-c.patch
  0003-drm-amdgpu-use-GFP_ATOMIC-instead-of-NOWAIT-in-the-c.patch
  patches/0001-i915-macbookpro11-5-ddi-a-four-lanes.patch
  patches/0002-apple-gmux-indexed-igd-routing.patch
  patches/0003-apple-gmux-routing-diagnostics.patch
  0004-apple-gmux-indexed-transactions.patch
  0005-vga-switcheroo-power-errors.patch
  0006-amdgpu-indexed-gmux-runtime-pm.patch
  0007-apple-gmux-kunit-tests.patch
  0008-amdgpu-gmux-off-access-guards.patch
  0009-apple-gmux-access-guard-tests.patch
  patches/0010-amdgpu-gmux-external-route-policy.patch
  patches/0011-apple-gmux-initialize-completion-before-notify.patch
  patches/0012-amdgpu-detect-runtime-pm-once.patch
  patches/0013-amdgpu-gmux-suspend-rollback.patch
  patches/0014-vga-switcheroo-gmux-only-readiness.patch
  patches/0015-amdgpu-gmux-postclose-resume-failure.patch
  patches/0016-amdgpu-gmux-postclose-access-test.patch
  patches/0017-amdgpu-gmux-suspend-rollback-error.patch
  patches/0018-amdgpu-gmux-open-file-cleanup-gate.patch
  patches/0019-amdgpu-gmux-internal-client-suspend-gate.patch
  patches/0020-amdgpu-gmux-system-sleep-client-gate.patch
  patches/0021-fbcon-select-registered-handoff.patch
  patches/0022-amdgpu-dm-guard-irq-on-gmux-loss.patch
  patches/0023-amdgpu-skip-kms-shutdown-on-device-loss.patch
  patches/0024-amdgpu-gmux-release-remove-serialization.patch
  patches/0025-amdgpu-gmux-quiesce-irq-after-access-loss.patch
  patches/0026-amdgpu-gmux-skip-ip-ungate-after-access-loss.patch
  patches/0027-amdgpu-gmux-skip-irq-disable-callbacks-after-access-loss.patch
  patches/0028-amdgpu-dm-guard-queued-work-after-gmux-loss.patch
  patches/0029-amdgpu-dm-guard-async-work-after-gmux-loss.patch
  patches/0030-amdgpu-dm-flush-pending-idle-work.patch
  patches/0031-amdgpu-dm-drain-vrr-offload-work.patch
  patches/0032-amdgpu-dm-flush-vrr-before-d3.patch
  patches/0033-amdgpu-dm-irq-handler-lifetime.patch
  patches/0034-amdgpu-gmux-hpd-work-reference.patch
  patches/0035-amdgpu-gmux-clear-bus-master-on-resume-failure.patch
  patches/0036-amdgpu-dm-display-validation-context.patch
  patches/0037-amdgpu-gmux-suspend-rollback-stage.patch
  patches/0038-amdgpu-gmux-preserve-sleep-state-on-resume-error.patch
  patches/0039-fbmem-ignore-fbcon-takeover-failure.patch
)
hash_build_objects() {
	(
		cd "$src"
		tar --format=posix --sort=name --mtime='@0' --owner=0 --group=0 \
			--numeric-owner --pax-option=delete=atime,delete=ctime \
			--null --files-from=<(find . -type f \
				\( -name '*.o' -o -name '*.a' -o -name '*.ko' -o -name '*.cmd' \) \
				-print0 | sort -z) -cf -
	) | sha256sum
}
artifacts=(
  .config
  version
  include/generated/autoconf.h
  include/config/auto.conf
  Module.symvers
  vmlinux
  arch/x86/boot/bzImage
  drivers/pci/vgaarb.o
  drivers/platform/x86/apple-gmux.ko
  drivers/gpu/drm/i915/i915.ko
  drivers/gpu/drm/amd/amdgpu/amdgpu.ko
)
[[ -f "$root/dist/linux-6.18.67.tar.xz" ]] || { echo 'verified kernel source archive missing' >&2; exit 2; }
[[ -s "$src/.config" && -s "$root/config.x86_64" ]] || { echo 'kernel configuration missing' >&2; exit 2; }
cmp -s "$src/.config" "$root/config.x86_64" || { echo 'prepared kernel configuration differs from config.x86_64' >&2; exit 1; }
(
  cd "$root"
  sha256sum --check docs/source-manifest.sha256 >/dev/null
)
mapfile -t patched < <(for p in "${patches[@]}"; do sed -n 's#^+++ b/##p' "$root/$p"; done | sort -u)
if [[ $mode == record-resume || $mode == verify-resume ]]; then
  resume_stamp="$root/build/in-progress-build.sha256"
  resume_current="$root/build/in-progress-build.current"
  resume_artifacts=(.config version include/generated/autoconf.h include/config/auto.conf)
  for path in "${resume_artifacts[@]}" "${patched[@]}"; do
    [[ -s "$src/$path" ]] || { echo "required resumable-build file missing: $src/$path" >&2; exit 2; }
  done
  object_count=$(find "$src" -type f \( -name '*.o' -o -name '*.a' -o -name '*.ko' -o -name '*.cmd' \) -printf . | wc -c)
  (( object_count > 1000 )) || { echo "resumable build tree has too few compiled objects: $object_count" >&2; exit 2; }
  {
    cd "$root"
    sha256sum PKGBUILD PKGBUILD.arch config.x86_64 docs/source-manifest.sha256 \
      scripts/build-packages.sh scripts/build-fingerprint.sh scripts/validate-source.sh scripts/run-tests.sh scripts/check-static.sh \
      scripts/compare-compiled-source.sh tests/test-gmux-vrr-work-drain.sh tests/test-gmux-vrr-suspend-drain.sh tests/test-gmux-dm-irq-lifetime.sh tests/test-gmux-hpd-work-reference.sh tests/test-amdgpu-delayed-init-pm-order.sh tests/test-gmux-system-sleep-pm-unwind.sh tests/test-patch-inventory-consistency.sh tests/test-build-jobs-cap.sh tests/test-gmux-suspend-stage.sh tests/test-gmux-indexed-locking.sh tests/test-switcheroo-gmux-domain.sh tests/test-verde-failed-fini-inventory.sh \
      dist/linux-6.18.67.tar.xz "${patches[@]}"
    cd "$src"
    sha256sum "${resume_artifacts[@]}" "${patched[@]}"
    hash_build_objects
  } > "$resume_current"
  if [[ $mode == record-resume ]]; then
    mv "$resume_current" "$resume_stamp"
    echo "Recorded resumable build-state fingerprint: $resume_stamp"
  elif [[ ! -s "$resume_stamp" ]] || ! cmp -s "$resume_current" "$resume_stamp"; then
    rm -f "$resume_current"
    echo 'resumable build-state fingerprint missing or mismatched; refusing reuse' >&2
    exit 1
  else
    rm -f "$resume_current"
    echo 'Resumable source, patch, configuration, and object fingerprints match.'
  fi
  exit 0
fi
for path in "${artifacts[@]}" "${patched[@]}"; do
  [[ -s "$src/$path" ]] || { echo "required completed-build file missing: $src/$path" >&2; exit 2; }
done
module_count=$(find "$src" -type f -name '*.ko' -printf . | wc -c)
(( module_count > 0 )) || { echo 'completed build contains no kernel modules' >&2; exit 2; }

current="$root/build/completed-build.current"
{
  cd "$root"
  sha256sum PKGBUILD PKGBUILD.arch config.x86_64 docs/source-manifest.sha256 \
    scripts/build-packages.sh scripts/build-fingerprint.sh \
      scripts/validate-source.sh scripts/compare-compiled-source.sh scripts/run-tests.sh \
      tests/test-gmux-vrr-work-drain.sh tests/test-gmux-vrr-suspend-drain.sh tests/test-gmux-dm-irq-lifetime.sh tests/test-gmux-hpd-work-reference.sh tests/test-amdgpu-delayed-init-pm-order.sh tests/test-gmux-system-sleep-pm-unwind.sh tests/test-patch-inventory-consistency.sh tests/test-build-jobs-cap.sh tests/test-gmux-suspend-stage.sh \
    scripts/check-static.sh scripts/inspect-packages.sh \
    scripts/gen-grub-hybrid-entries.sh \
    tests/test-pci-vendor-identities.sh tests/test-switcheroo-gmux-domain.sh \
    tests/test-grub-entry-generator.sh tests/test-acpi-pr3-script.sh \
    tests/test-recovery-package-coexistence.sh \
    tests/test-applesmc-charge-key-helper.sh \
      tests/test-gmux-suspend-rollback-error.sh tests/test-gmux-indexed-locking.sh tests/test-verde-failed-fini-inventory.sh \
    tests/test-gmux-open-file-gate.sh \
    dist/linux-6.18.67.tar.xz "${patches[@]}"
  cd "$src"
  sha256sum "${artifacts[@]}" "${patched[@]}"
  find . -type f -name '*.ko' -print0 | sort -z | \
    xargs -0 -r -P "$fingerprint_jobs" -n 64 sha256sum | LC_ALL=C sort
} > "$current"

case "$mode" in
  record)
    mv "$current" "$stamp"
    rm -f "$root/build/in-progress-build.sha256"
    echo "Recorded completed-build fingerprint: $stamp"
    ;;
  verify)
    if [[ ! -s "$stamp" ]] || ! cmp -s "$current" "$stamp"; then
      rm -f "$current"
      echo 'completed-build fingerprint missing or mismatched; refusing incremental/NO_BUILD reuse' >&2
      exit 1
    fi
    rm -f "$current"
    echo 'Source, patch, configuration, compiled source, and output fingerprints match.'
    ;;
  *) echo "unknown mode: $mode" >&2; exit 2 ;;
esac
