#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
src=${1:-$root/build/patch-validation}
header="$src/include/linux/apple-gmux.h"
drv="$src/drivers/gpu/drm/amd/amdgpu/amdgpu_drv.c"
test_src="$src/lib/kunit/apple-gmux-power-test.c"
for file in "$header" "$drv" "$test_src"; do
  [[ -s $file ]] || { echo "missing GMUX PCI resume source: $file" >&2; exit 2; }
done
python3 - "$header" "$drv" "$test_src" <<'PY'
import pathlib, sys
header, driver, test = map(lambda p: pathlib.Path(p).read_text(), sys.argv[1:])
helper = header[header.index('apple_gmux_pci_resume('):]
assert helper.index('ops->set_d0(context)') < helper.index('ops->check_identity(context)')
assert helper.index('ops->check_identity(context)') < helper.index('ops->restore_config(context)')
assert helper.index('ops->restore_config(context)') < helper.index('ops->enable(context)')
assert helper.count('goto quiesce;') == 2
assert helper.index('quiesce:') < helper.index('ops->quiesce(context)')
assert 'return quiesce_ret;' in helper
callback_start = driver.index('static int amdgpu_gmux_pci_quiesce(')
callback_end = driver.index('\nstatic void amdgpu_gmux_pci_set_master', callback_start)
callback = driver[callback_start:callback_end]
assert callback.index('pci_clear_master(') < callback.index('pci_read_config_word(')
assert 'PCI_COMMAND_MASTER' in callback and 'return -EIO;' in callback
resume = driver[driver.index('static int amdgpu_pmops_runtime_resume('):]
call = resume.index('apple_gmux_pci_resume(')
assert call < resume.index('adev->no_hw_access = false;', call)
assert 'quiesce = gmux_pci_fake_quiesce' in test
assert 'fail_quiesce = true' in test
assert 'fake.calls[fake.call_count - 1], 6' in test
print('PASS: production GMUX resume orders checked D0/identity/config/enable, clears and verifies bus mastering on config/enable failure, and keeps AMDGPU access quarantined until helper success')
print('LIMIT: source assertion plus helper KUnit only; real PCI config failures and PM-core callback execution remain unqualified')
PY
