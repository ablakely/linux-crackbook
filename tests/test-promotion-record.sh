#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
validator=$root/scripts/validate-promotion-record.py
tmp=$(mktemp -d "$root/build/promotion-record-test.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/root"
printf 'pinned source manifest\n' > "$tmp/root/source.json"
printf 'completed build fingerprint\n' > "$tmp/root/build.sha256"
printf 'software pass, physical not qualified\n' > "$tmp/root/qualification.md"
printf 'kernel package\n' > "$tmp/root/linux-crackbook-6.18.67-13-x86_64.pkg.tar.zst"
printf 'headers package\n' > "$tmp/root/linux-crackbook-headers-6.18.67-13-x86_64.pkg.tar.zst"
printf 'verified recovery kernel\n' > "$tmp/root/recovery.pkg"

write_record() {
	python3 - "$tmp/root" "$1" <<'PY'
import hashlib
import json
from pathlib import Path
import sys

root = Path(sys.argv[1])
channel = sys.argv[2]
digest = lambda name: hashlib.sha256((root / name).read_bytes()).hexdigest()
record = {
    "schema": 1,
    "channel": channel,
    "kernel_release": "6.18.67-13-crackbook",
    "source_manifest": {"path": "source.json", "sha256": digest("source.json")},
    "completed_build": {"path": "build.sha256", "sha256": digest("build.sha256")},
    "qualification": {
        "path_record": {"path": "qualification.md", "sha256": digest("qualification.md")},
        "software": "pass",
        "physical": "not_qualified",
    },
    "packages": [
        {"name": "linux-crackbook", "path": "linux-crackbook-6.18.67-13-x86_64.pkg.tar.zst", "sha256": digest("linux-crackbook-6.18.67-13-x86_64.pkg.tar.zst")},
        {"name": "linux-crackbook-headers", "path": "linux-crackbook-headers-6.18.67-13-x86_64.pkg.tar.zst", "sha256": digest("linux-crackbook-headers-6.18.67-13-x86_64.pkg.tar.zst")},
    ],
}
if channel == "stable":
    record["qualification"]["physical"] = "pass"
    record["recovery"] = {
        "path": "recovery.pkg", "sha256": digest("recovery.pkg"),
        "kernel_release": "6.18.67-2-crackbook", "independently_bootable": True,
    }
(root / "record.json").write_text(json.dumps(record) + "\n")
PY
}
expect_reject() {
	local label=$1
	if python3 "$validator" "$tmp/root/record.json" --root "$tmp/root" >/dev/null 2>&1; then
		echo "FAIL: validator accepted $label" >&2
		exit 1
	fi
}

write_record candidate
python3 "$validator" "$tmp/root/record.json" --root "$tmp/root" >/dev/null
printf 'PASS: verified software-qualified candidate record\n'

write_record stable
rm "$tmp/root/recovery.pkg"
expect_reject 'stable promotion with recovery file missing'
printf 'PASS: stable promotion requires recovery artifact\n'
printf 'verified recovery kernel\n' > "$tmp/root/recovery.pkg"
write_record stable
python3 "$validator" "$tmp/root/record.json" --root "$tmp/root" >/dev/null
printf 'PASS: physically qualified stable record with distinct recovery release\n'

printf 'mutated package\n' > "$tmp/root/linux-crackbook-6.18.67-13-x86_64.pkg.tar.zst"
expect_reject 'modified package digest'
printf 'PASS: package digest mutation rejected\n'

write_record candidate
python3 - "$tmp/root/record.json" <<'PY'
import json
from pathlib import Path
import sys
p = Path(sys.argv[1])
r = json.loads(p.read_text())
r["packages"][0]["path"] = "../linux-crackbook-6.18.67-13-x86_64.pkg.tar.zst"
p.write_text(json.dumps(r) + "\n")
PY
expect_reject 'path traversal'
printf 'PASS: path traversal rejected\n'
