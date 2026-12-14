#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tree=${1:-$root/build/patch-validation}
file=$tree/drivers/video/fbdev/core/fbmem.c
[[ -s $file ]] || { echo "missing pinned fbmem source: $file" >&2; exit 2; }
python3 - "$file" <<'PY'
from pathlib import Path
import sys
text = Path(sys.argv[1]).read_text()
start = text.index("static int do_register_framebuffer(")
end = text.index("int\nregister_framebuffer(", start)
fn = text[start:end]
registered = fn.index("registered_fb[i] = fb_info;")
handoff = fn.index("fbcon_fb_registered(fb_info);")
success = fn.index("return 0;", handoff)
assert registered < handoff < success
assert "return fbcon_fb_registered(fb_info);" not in fn
assert "if (fb_check_foreignness(fb_info))\n\t\treturn -ENOSYS;" in fn
assert "if (num_registered_fb == FB_MAX)\n\t\treturn -ENXIO;" in fn
assert "if (err < 0)\n\t\treturn err;" in fn
print("PASS: framebuffer registration succeeds after registration even if auxiliary fbcon takeover fails; earlier registration errors still propagate")
PY

