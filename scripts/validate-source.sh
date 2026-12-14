#!/usr/bin/env bash
set -euo pipefail
src=${1:?usage: validate-source.sh KERNEL_SOURCE_DIR}
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
series=(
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
[[ -f "$src/Makefile" ]] || { echo "not a kernel source tree: $src" >&2; exit 2; }
(
  cd "$root"
  sha256sum --check docs/source-manifest.sha256
)
grep -q '^VERSION = 6$' "$src/Makefile"
grep -q '^PATCHLEVEL = 18$' "$src/Makefile"
grep -q '^SUBLEVEL = 67$' "$src/Makefile"
if grep -q 'QUIRK_DDI_A_FORCE_4_LANES\|Apple MacBookPro11,5' \
  "$src/drivers/gpu/drm/i915/display/intel_quirks.c"; then
  echo "baseline already contains the MacBookPro11,5 DDI-A quirk; review for duplication" >&2
  exit 1
fi
for patch in "${series[@]}"; do
  [[ -s "$root/$patch" ]] || { echo "missing required patch: $patch" >&2; exit 2; }
done
work="$root/build/patch-validation"
rm -rf -- "$work"
mkdir -p "$work"
mapfile -t paths < <(
  for patch in "${series[@]}"; do
    awk '$1 == "---" { old = $2; next }
         $1 == "+++" { if (old != "/dev/null") {
             sub(/^b\//, "", $2); print $2
         }; old = "" }' "$root/$patch"
  done | sort -u
)
for path in "${paths[@]}"; do
	# A later patch may modify a source file created by an earlier patch in
	# this same ordered series (for example the KUnit test translation unit).
	# Copy only files present in the pristine tree; patch application below
	# remains the fail-closed check that every target exists at the right point.
	[[ -f "$src/$path" ]] || continue
  mkdir -p "$work/$(dirname "$path")"
  cp "$src/$path" "$work/$path"
done
for patch in "${series[@]}"; do
  echo "Applying $patch"
  patch --batch --dry-run -Np1 -d "$work" < "$root/$patch"
  patch --batch -Np1 -d "$work" < "$root/$patch"
done
echo "Ordered patch series applied cumulatively to disposable tree: $work"
