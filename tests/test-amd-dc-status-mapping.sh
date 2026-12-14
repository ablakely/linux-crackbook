#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/kunit-source}
status=$tree/drivers/gpu/drm/amd/display/dc/inc/core_status.h
debug=$tree/drivers/gpu/drm/amd/display/dc/core/dc_debug.c
resource=$tree/drivers/gpu/drm/amd/display/dc/core/dc_resource.c
state=$tree/drivers/gpu/drm/amd/display/dc/core/dc_state.c
dm=$tree/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm.c
signals=$tree/drivers/gpu/drm/amd/display/include/signal_types.h
link_caps=$tree/drivers/gpu/drm/amd/display/dc/link/protocols/link_dp_capability.c
for file in "$status" "$debug" "$resource" "$state" "$dm" "$signals" "$link_caps"; do
	[[ -s $file ]] || { echo "required pinned AMD DC source missing: $file" >&2; exit 2; }
done

python3 - "$status" "$debug" "$resource" "$state" "$dm" "$signals" "$link_caps" <<'PY'
from pathlib import Path
import re
import sys

status, debug, resource, state, dm, signals, link_caps = (Path(path).read_text() for path in sys.argv[1:])
assert re.search(r"\bDC_FAIL_DP_LINK_BANDWIDTH\s*=\s*28\s*,", status)
assert re.search(
    r"case\s+DC_FAIL_DP_LINK_BANDWIDTH\s*:\s*return\s+\"Insufficient DP link bandwidth\"\s*;",
    debug,
    re.S,
)

start = resource.index("enum dc_status resource_map_pool_resources(")
end = resource.index("\nenum dc_status ", start + 1)
mapping = resource[start:end]
assert "dc_is_dp_signal(stream->signal)" in mapping
assert "dc_is_virtual_signal(stream->signal)" in mapping
assert "!dc->link_srv->dp_decide_link_settings(stream," in mapping
assert "return DC_FAIL_DP_LINK_BANDWIDTH;" in mapping

start = state.index("enum dc_status dc_state_add_stream(")
end = state.index("\nenum dc_status dc_state_remove_stream(", start)
add = state[start:end]
assert "dc_stream_retain(stream);" in add
assert "resource_add_otg_master_for_stream_output" in add
assert "DC stream %p failed (%d): sig=%d link=%d %ux%u@%u kHz" in add
assert "stream->timing.pix_clk_100hz / 10" in add

assert re.search(r"static inline bool dc_is_dp_signal\(enum signal_type signal\).*?signal == SIGNAL_TYPE_EDP",
                 signals, re.S)

def body(source, signature):
    start = source.index(signature)
    opening = source.index("{", start)
    depth = 0
    for pos in range(opening, len(source)):
        if source[pos] == "{":
            depth += 1
        elif source[pos] == "}":
            depth -= 1
            if depth == 0:
                return source[opening:pos + 1]
    raise AssertionError(f"unterminated function: {signature}")

dp_signal = body(signals, "static inline bool dc_is_dp_signal(")
assert "SIGNAL_TYPE_HDMI_TYPE_A" not in dp_signal
decide = body(link_caps, "bool link_decide_link_settings(")
assert "dc_is_dp_signal(stream->signal)" in decide
assert "link->connector_signal == SIGNAL_TYPE_EDP" in decide
assert "link_setting->lane_count != LANE_COUNT_UNKNOWN" in decide
edp_decide = body(link_caps, "bool edp_decide_link_settings(")
assert "link->verified_link_cap" in edp_decide
assert "link->dpcd_caps.edp_supported_link_rates[0]" in edp_decide

mode_valid = body(dm, "enum drm_mode_status amdgpu_dm_connector_mode_valid(")
assert "create_validate_stream_for_sink(" in mode_valid
validate = body(dm, "create_validate_stream_for_sink(")
assert "dm_validate_stream_and_context(adev->dm.dc, stream)" in validate
assert "requested_bpc -= 2" in validate
assert "while (stream == NULL && requested_bpc >= bpc_limit)" in validate
validate_context = body(dm, "static enum dc_status dm_validate_stream_and_context(")
assert "dc_state_add_stream(dc, dc_state, stream)" in validate_context

match_connector = body(dm, "struct drm_connector *\namdgpu_dm_find_first_crtc_matching_connector(")
assert "crtc_from_state = new_con_state->crtc;" in match_connector
assert "if (crtc_from_state == crtc)" in match_connector
atomic_update = body(dm, "static int dm_update_crtc_state(")
assert "amdgpu_dm_find_first_crtc_matching_connector(state, crtc)" in atomic_update
assert "create_validate_stream_for_sink(connector," in atomic_update
assert "dc_state_add_stream(" in atomic_update
assert 'connector=%s mode=%dx%d@%d sig=%d link=%d %s %s: %s' in validate
assert 'connector->name' in validate
mode_probe = body(dm, "enum drm_mode_status amdgpu_dm_connector_mode_valid(")
assert 'rejected %s mode %dx%d@%d kHz' in mode_probe
assert '__func__' in mode_probe
assert 'stream->signal' in validate
assert 'stream->link ? (int)stream->link->link_index : -1' in validate

print("PASS: status 28 mapping, mode-probe/atomic paths, and diagnostics identify the candidate connector, signal, link index, and mode without additional hardware access")
PY
