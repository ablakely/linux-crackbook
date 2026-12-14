#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
python3 - "$root" <<'PY'
from pathlib import Path
import re
import sys

root = Path(sys.argv[1])
pattern = re.compile(r"(?:patches/)?\d{4}-[A-Za-z0-9_.-]+\.patch")

def block(path, marker):
    text = (root / path).read_text()
    start = text.index(marker)
    left = text.index("(", start)
    right = text.index("\n)", left)
    return [match.removeprefix("patches/") for match in pattern.findall(text[left:right])]

inventories = {
    "PKGBUILD source": block("PKGBUILD", "source=("),
    "cumulative validation": block("scripts/validate-source.sh", "series=("),
    "compiled-source comparison": block("scripts/compare-compiled-source.sh", "series=("),
    "build fingerprint": block("scripts/build-fingerprint.sh", "patches=("),
}
reference = inventories["PKGBUILD source"]
if len(reference) != len(set(reference)):
    raise SystemExit("PKGBUILD source patch inventory contains duplicates")
for name, inventory in inventories.items():
    if inventory != reference:
        limit = max(len(reference), len(inventory))
        first = next((i for i in range(limit) if i >= len(reference) or i >= len(inventory) or reference[i] != inventory[i]), limit)
        expected = reference[first] if first < len(reference) else "<end>"
        actual = inventory[first] if first < len(inventory) else "<end>"
        raise SystemExit(f"{name} patch order mismatch at {first}: expected={expected}; actual={actual}")

manifest = (root / "docs/source-manifest.sha256").read_text()
manifested = {
    match.removeprefix("patches/")
    for match in re.findall(r"(?:patches/)?\d{4}-[A-Za-z0-9_.-]+\.patch(?=\s*$)", manifest, re.M)
}
missing_manifest = sorted(set(reference) - manifested)
if missing_manifest:
    raise SystemExit(f"source manifest omits patches: {missing_manifest}")

print(f"PASS: all {len(reference)} PKGBUILD patches match in order across cumulative validation, source comparison, build fingerprints, and the hash manifest")
PY
