#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
baseline=${1:-$root/build/runtimepm-pristine}
compiled=${2:-$root/build/linux-crackbook/src/linux-6.18.67}
if [[ ! -f "$baseline/Makefile" ]]; then
  (
    cd "$root"
    sha256sum --check docs/source-manifest.sha256 >/dev/null
  )
  mkdir -p "$baseline"
  tar -xf "$root/dist/linux-6.18.67.tar.xz" -C "$baseline" --strip-components=1
fi
"$root/scripts/validate-source.sh" "$baseline"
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
mapfile -t paths < <(
  for patch in "${series[@]}"; do sed -n 's#^+++ b/##p' "$root/$patch"; done | sort -u
)
for path in "${paths[@]}"; do
  cmp "$root/build/patch-validation/$path" "$compiled/$path"
done
printf 'All %d patched source files match the compiled tree.\n' "${#paths[@]}"
