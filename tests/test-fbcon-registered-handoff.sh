#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
archive="$root/dist/linux-6.18.67.tar.xz"
patch_file="$root/patches/0021-fbcon-select-registered-handoff.patch"

(
  cd "$root"
  sha256sum --check docs/source-manifest.sha256 >/dev/null
)
work=$(mktemp -d "$root/build/fbcon-handoff-test.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/drivers/video/fbdev/core"
tar -xOf "$archive" linux-6.18.67/drivers/video/fbdev/core/fbcon.c \
  > "$work/drivers/video/fbdev/core/fbcon.c"
tar -xOf "$archive" linux-6.18.67/drivers/video/fbdev/core/fbmem.c \
  > "$work/drivers/video/fbdev/core/fbmem.c"

patch --batch -Np1 -d "$work" < "$patch_file"

python - "$work" <<'PY'
from pathlib import Path
import sys

root = Path(sys.argv[1])
fbcon = (root / "drivers/video/fbdev/core/fbcon.c").read_text()
fbmem = (root / "drivers/video/fbdev/core/fbmem.c").read_text()
unbind = fbcon.index("void fbcon_fb_unbind(struct fb_info *info)")
unregistered = fbcon.index("void fbcon_fb_unregistered(struct fb_info *info)")
handoff = fbcon.index("if (new_idx == -1)", unbind, unregistered)
fallback = fbcon.index("fbcon_for_each_registered_fb(i)", handoff, unregistered)
exclude_departing = fbcon.index("if (i != idx)", fallback, unregistered)
mapped_switch = fbcon.index("if (new_idx != -1)", exclude_departing, unregistered)
dummy_fallback = fbcon.index("fbcon_unbind();", mapped_switch, unregistered)
assert handoff < fallback < exclude_departing < mapped_switch < dummy_fallback

unlink = fbmem.index("static void unlink_framebuffer(struct fb_info *fb_info)")
unregister = fbmem.index("static void do_unregister_framebuffer(struct fb_info *fb_info)")
call_unbind = fbmem.index("unbind_console(fb_info);", unlink, unregister)
clear_registered = fbmem.index("registered_fb[fb_info->node] = NULL;", unregister)
call_unregistered = fbmem.index("fbcon_fb_unregistered(fb_info);", clear_registered)
assert call_unbind < clear_registered < call_unregistered
print("fbcon replacement selection and framebuffer unregister ordering verified")
PY
