# Test coverage and limits

The pacman channel fixture builds tiny synthetic packages, creates local stable/candidate databases with repo-add, and uses pacman under fakeroot with an isolated root/database to check upgrade and removal ownership. It confirms revision-2 recovery and stock-LTS fixture files survive a candidate update and primary-package removal. It does not test actual kernel packages, initramfs, package hooks, signatures, GRUB, or bootability. The unprivileged fakeroot path may emit expected ownership warnings while extracting fixture packages.

Run the shell regressions from the repository root:

```sh
bash -n PKGBUILD scripts/*.sh tests/*.sh
tests/test-display-wake-collector-bounds.sh
scripts/check-static.sh
tests/test-grub-entry-generator.sh
tests/test-pci-vendor-identities.sh
tests/test-switcheroo-gmux-domain.sh
tests/test-gpu-hda-runtime-link.sh
tests/test-applesmc-charge-key-helper.sh
tests/test-gmux-open-file-gate.sh
tests/test-gmux-internal-client-gate.sh
tests/test-gmux-system-sleep-gate.sh
bash tests/test-gmux-system-sleep-pm-unwind.sh
tests/test-amd-dc-status-mapping.sh
tests/test-gmux-suspend-static-blockers.sh
bash tests/test-gmux-vrr-work-drain.sh
bash tests/test-gmux-vrr-suspend-drain.sh
tests/test-patch-series-audit.sh
tests/test-refresh-manifest.sh
tests/test-discover-arch-lts-commit.sh
bash tests/test-pacman-repository-channels.sh
tests/test-detached-signature.sh
bash tests/test-promotion-record.sh
IASL=/path/to/iasl bash tests/test-acpi-pr3-script.sh
```

`scripts/collect-display-wake-diagnostics.sh LABEL [OUTPUT_DIRECTORY]` is a read-only owner-run collector for the revision-2 display-wake investigation. It records PCI/DRM state and bounded journal, debugfs, Xorg, and `xrandr` output when run from the desktop. External queries have timeouts; journal capture is limited to 2,000 lines in the last ten minutes, and each DRM atomic-state file to 1 MiB. It has not been run against CrackBook from THICCpad.

`tests/test-display-wake-collector-bounds.sh` checks that the collector retains time and output limits for PCI/connector sysfs, debugfs, journals, and XRandR sources. It also runs the collector against synthetic sysfs/debugfs fixtures: a FIFO simulates a blocked attribute read and an oversized mode file verifies the byte cap. This exercises the script's timeout behavior, not CrackBook hardware or display wake.

The ACPI test reads owner-supplied tables from `~/crackbook-qualification/runtime-pm/` by default; raw tables are not stored in this repository. `scripts/validate-source.sh /path/to/linux-6.18.67` checks hashes and cumulatively applies every Arch and CrackBook patch to a disposable tree. `scripts/compare-compiled-source.sh BASELINE COMPILED_TREE` additionally verifies byte equality for every patched file.

Run every shell regression sequentially with `scripts/run-tests.sh`. The runner requires the retained pristine, cumulative patch-validation, and KUnit source fixtures; their paths can be overridden with `PRISTINE_SOURCE_TREE`, `PATCH_SOURCE_TREE`, and `KUNIT_SOURCE_TREE`. It uses system `iasl` when present, otherwise the isolated pinned executable under `build/acpica-review/`, and honors `IASL` and `ACPI_EVIDENCE_DIR`. Source-level `PARTIAL`/`LIMIT` output is expected coverage reporting and is not counted as a test failure.

The KUnit suite is `apple-gmux-power-transition`. UML is blocked in the current sandbox because its ptrace operation is denied. An isolated QEMU x86_64 run avoids UML ptrace; with the full patch series applied to a clean source extraction:

```sh
cd build/kunit-source
python3 tools/testing/kunit/kunit.py run \
  --arch x86_64 \
  --build_dir "$PWD/../kunit-qemu" \
  --kunitconfig "$PWD/../../tests/kunitconfig" --jobs 4 \
  --summary 'apple-gmux-power-transition.*'
```

On 2026-12-13 the revision-6 baseline command completed with 13 tests passed; after patch 0018 the updated suite passed 14 tests under QEMU TCG because `/dev/kvm` is unavailable on THICCpad. The suite exercises shared transition, identity/topology, PCI restore-order, and policy helpers. It does not execute the complete GMUX driver, VGA switcheroo runtime PM callbacks, AMDGPU driver callbacks, actual indexed I/O/GPE, HDA, PRIME, external displays, system sleep, or hardware power transitions. See `runtime-pm-qualification.md` for outstanding integration and physical gates.

`test-switcheroo-gmux-domain.sh` checks the production GMUX-domain wiring and callback order: only the explicit GMUX domain resolves the optional apple-gmux readiness export; failed GMUX power-on/readiness prevents PCI bus and driver resume; suspend checks route-to-IGD and power errors, requests ON recovery, and keeps the driver suspended if rollback cannot recover. Generic AMDGPU PX and nouveau retain the original resume path. This is static control-flow coverage; it does not inject callback failures, execute PM-core state changes, prove PCI/MMIO exclusion at runtime, or qualify hardware.

`test-gpu-hda-runtime-link.sh [SOURCE_TREE]` verifies the Linux source archive hash, extracts only `sound/hda/controllers/intel.c`, then checks the PCI HDA supplier/consumer fixup, PM-core supplier-reference order, GMUX audio-client detection, HDA runtime callbacks, and the GMUX switcheroo runtime path. It is a static source regression; it does not execute HDA callbacks, test audio streaming, or qualify operation while Radeon is powered off.

`test-applesmc-charge-key-helper.sh` runs the read-only SMC discovery helper against synthetic sysfs fixtures and checks decimal index parsing, malformed and oversized count/length rejection, exact data length, BCLM output, and detection of a changed selected key between reads. It does not exercise the physical SMC or prevent selector races with another process.

`test-gmux-suspend-rollback-error.sh` inspects the cumulative patched production runtime-suspend callback. It ensures the PCI D3hot transition rollback-failure branch remains quarantined and returns an error rather than reporting successful suspension. It is a source regression, not execution of the PM callback or a hardware transition.

`test-gmux-open-file-gate.sh` inspects the actual patched AMDGPU open, runtime-suspend, system-sleep prepare, release, and postclose functions. It requires the PM reference before delayed IB-test work, transfer into each successful per-file context, retention through DRM/AMDGPU cleanup, a file-list suspend guard, and a system-sleep veto while PM users remain. It does not execute callbacks, validate PM-core usage accounting, or cover forced removal/device-loss behavior.

`test-gmux-internal-client-gate.sh` checks the production runtime-suspend callback reads both DRM user and internal-client lists while holding `filelist_mutex`. This is a static source regression; it does not execute fbdev client operations or prove that an internal client has no outstanding GPU work.

`test-gmux-remove-device-loss.sh` defaults to `build/kunit-source`, the retained cumulative source tree, and accepts an explicit patched source-tree path. It checks failed-resume remove ordering, that the entire GMUX `drm_release()` remains in DRM's unplug SRCU section (or waits for removal completion after unplug), KMS shutdown guards, force completion of unplugged GPU fences, the Verde indirect MMIO accessors, PRT fence callbacks, managed DRM object cleanup, and the production CSA/seq64/VM teardown paths. It verifies that mapping-unlink helpers do not submit replacement page-table jobs and that UVD/VCE close-time hardware work is gated. It traces `drm_lastclose()` through the fbdev restore and AMDGPU DM atomic commit tail, where the current cumulative source has no GMUX no-access guard. It also flags a possible pre-unplug deadlock: VM postclose may wait for fences while holding SRCU, preventing remove from reaching the fence force-completion phase. These are source findings; the test does not execute AMDGPU release/remove callbacks, concurrency, fence waits, PCI removal, or powered-off display behavior.
The same test verifies patch 0025 guards each top-level/deferred IH consumer and synchronizes/cancels IRQ work before IP callback teardown. It also verifies patch 0026 skips IP power/clock ungate callbacks in the GMUX access-loss branch and performs the IRQ drain before IP teardown, and patch 0027 returns from `amdgpu_irq_disable_all()` before per-IP callbacks when access is lost. This remains static ordering coverage; it does not execute hard IRQ concurrency or prove the hardware interrupt line is electrically quiescent.

`test-gmux-system-sleep-gate.sh` checks active GMUX client lifetimes are revalidated in the PM `prepare`, `suspend`, `freeze`, and `poweroff` callbacks. This is a static callback-wiring check; it does not execute system-sleep transitions or validate PM-core locking.

`test-amd-dc-status-mapping.sh` checks the pinned AMD Display Core enum value, human-readable status string, DP/virtual-only link-settings failure branch, eDP's verified-link-capability decision, `dc_state_add_stream()` warning path, connector mode probing through temporary DC stream validation including its BPC retries, and atomic `dm_update_crtc_state()` connector selection through stream addition. It guards source interpretation for the owner-reported display-wake log; it does not identify the physical stream, reproduce DPMS behavior, or validate a fix.

`test-gmux-suspend-static-blockers.sh` checks the pinned config/source path from AMDGPU probe through the configured fbdev DRM client's persistent internal-list membership, plus the current connector-connected and AMDGPU runtime-PM policy gates. It records a source-derived expectation that this configuration will remain runtime-busy; it does not execute the callbacks or confirm actual CrackBook runtime behavior.

`test-patch-series-audit.sh` covers ordered patch application, already-present upstream changes, and conflicting drift. `test-refresh-manifest.sh` uses a temporary Git packaging checkout and synthetic kernel source archive to test immutable commit/hash recording, package/source version matching, and fail-closed source/config digest mismatches. `test-detached-signature.sh` checks verifier status parsing with a mocked `gpgv` protocol fixture; it does not perform cryptographic verification. At use time the production helper invokes real `gpgv` on private snapshots of the supplied files. The signer and keyring digest still require independent trust establishment. These tests do not fetch source, evaluate dynamic PKGBUILD shell logic, sign packages, or test a live repository transaction.

`test-discover-arch-lts-commit.sh` mocks `git ls-remote` and checks immutable commit output plus malformed, duplicate, wrong-ref, and failed-response rejection. It does not test connectivity to Arch GitLab or establish source trust/signatures.

`test-promotion-record.sh` verifies candidate metadata, rejects stable promotion without a distinct recovery artifact, and detects changed package bytes and path traversal. It exercises local record validation only; it does not sign repository metadata, prove qualification claims, or test pacman promotion.

test-gmux-dm-work-guard.sh statically checks that queued Display Core idle/vblank work skips hardware-facing callbacks after GMUX access loss and still releases its software references. It cannot execute the callbacks or serialize a concurrent transition already in progress.

`test-gmux-dm-async-work-guard.sh` statically checks readiness tests before queued VRR, DMUB, HPD RX and HDMI debounce hardware-facing work and verifies retained work/reference cleanup. It does not execute callbacks or serialize a transition racing a worker already inside Display Core.

`test-gmux-idle-work-drain.sh` checks vblank-producer shutdown, idle worker disable/flush order, `READ_ONCE`/`WRITE_ONCE` state access, and that the work container is freed only after flush. It is static ordering coverage, not concurrent callback execution.

`test-gmux-vrr-work-drain.sh` checks that VMIN/VRR work uses a per-device queue, retains/releases its stream safely, and drains after IRQ producer removal but before DRM/DC/lock teardown on both normal remove and initialization failure. It is production-source ordering coverage; it does not execute concurrent callbacks or serialize an active worker against a runtime power transition.

`test-gmux-vrr-suspend-drain.sh` checks that AMDGPU DM drains queued VMIN/VRR work after state caching/IRQ and HPD work quiesce but before Display Core enters D3. It checks production source ordering only; it does not execute runtime suspend, prove producers cannot race the drain, or establish a universal DC transition barrier.

`test-gmux-system-sleep-pm-unwind.sh` reads the patched AMDGPU callback source and the complete pinned Linux PM-core tree. It checks that failed system suspend/freeze callbacks return through PM-core resume processing, that the GMUX client veto remains before AMDGPU suspend, and that generic PM and AMDGPU sleep flags have a possible mismatch after resume failure. This is static control-flow coverage; it does not execute PM callbacks or prove partially completed AMDGPU suspend rollback.

`test-gmux-indexed-locking.sh` checks that the cumulative indexed GMUX source holds `power_lock` across the complete request/wait/recovery helper and that `index_lock` serializes completion reset, command writes, route readback/rollback, and indexed notify status consumption. It also checks that route transactions remain separate from the power-transition mutex. This is a production-source structural regression only; it does not execute lock contention, interrupt timing, callback concurrency, indexed hardware, or rail sequencing. A delayed POWER completion still has no transaction identifier and requires the downstream PCI readiness check.
