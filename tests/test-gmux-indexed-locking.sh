#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$repo/build/patch-validation}
source=$tree/drivers/platform/x86/apple-gmux.c
[[ -s $source ]] || { echo "patched GMUX source missing: $source" >&2; exit 2; }

python3 - "$source" <<'PY'
from pathlib import Path
import sys

source = Path(sys.argv[1]).read_text()

def function(signature, last=False):
    start = source.rindex(signature) if last else source.index(signature)
    opening = source.index("{", start)
    depth = 0
    for pos in range(opening, len(source)):
        if source[pos] == "{":
            depth += 1
        elif source[pos] == "}":
            depth -= 1
            if depth == 0:
                return source[start:pos + 1]
    raise AssertionError(f"unterminated function: {signature}")

clear = function("static int gmux_index_clear_power_status(", last=True)
issue = function("static int gmux_index_power_issue(")
transition = function("static int gmux_set_discrete_state_indexed(")
status = function("static int gmux_index_get_clear_interrupt_status(")
notify = function("static void gmux_notify_handler(")
route = function("static int gmux_switchto(")

# The status clear reinitializes stale completions while holding the same lock
# used by notify consumption, then intentionally transfers the held lock to
# the immediately following issue callback on success.
assert clear.index("mutex_lock(&gmux_data->index_lock)") < clear.index("reinit_completion(")
assert clear.index("reinit_completion(") < clear.index("gmux_index_read8_checked_locked(")
assert "if (ret)\n\t\tmutex_unlock(&gmux_data->index_lock);" in clear
assert issue.index("lockdep_assert_held(&gmux_data->index_lock)") < issue.index("GMUX_PORT_DISCRETE_POWER, 1")
assert issue.index("on ? 3 : 0") < issue.index("mutex_unlock(&gmux_data->index_lock)")

# Serialize the complete requested transition and its recovery under
# power_lock. This is structural source validation, not a runtime lock test.
assert transition.index("mutex_lock(&gmux_data->power_lock)") < transition.index("apple_gmux_power_transition(")
assert transition.index("apple_gmux_power_transition(") < transition.index("mutex_unlock(&gmux_data->power_lock)")

# Notify acknowledges only after successfully reading and clearing the power
# status bit under index_lock; transaction status is consumed in one section.
assert status.index("mutex_lock(&gmux_data->index_lock)") < status.index("gmux_index_read8_checked_locked(")
assert status.index("gmux_index_write8_checked_locked(") < status.index("complete(&gmux_data->powerchange_done)")
assert status.index("complete(&gmux_data->powerchange_done)") < status.index("mutex_unlock(&gmux_data->index_lock)")
assert notify.index("gmux_disable_interrupts(gmux_data)") < notify.index("gmux_index_get_clear_interrupt_status(")
assert notify.index("gmux_index_get_clear_interrupt_status(") < notify.index("gmux_enable_interrupts(gmux_data)")

# Multi-register route readback/rollback uses index_lock, but is not guarded
# by power_lock; eligibility must keep route and power-state policy distinct.
assert route.index("mutex_lock(&apple_gmux_data->index_lock)") < route.index("apple_gmux_route_transaction(")
assert route.index("apple_gmux_route_transaction(") < route.index("mutex_unlock(&apple_gmux_data->index_lock)")
assert "power_lock" not in route

print("PASS: indexed power/notify and route lock boundaries match the reviewed production source")
print("LIMIT: source-order regression only; it does not execute concurrency, IRQ timing, GMUX hardware, or rail sequencing")
PY
