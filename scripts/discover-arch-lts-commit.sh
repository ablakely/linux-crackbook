#!/usr/bin/env bash
set -euo pipefail

# Discover only. This does not fetch a checkout, trust a signature, or edit files.
remote='https://gitlab.archlinux.org/archlinux/packaging/packages/linux-lts.git'
ref='refs/heads/main'

if ! output=$(git ls-remote --exit-code --refs "$remote" "$ref"); then
	echo "failed to query Arch linux-lts packaging ref: $remote $ref" >&2
	exit 1
fi

python3 - "$remote" "$ref" "$output" <<'PY'
import json
import re
import sys

remote, expected_ref, output = sys.argv[1:]
lines = output.splitlines()
if len(lines) != 1:
    raise SystemExit("expected exactly one remote ref result")
match = re.fullmatch(r"([0-9a-f]{40}|[0-9a-f]{64})\t([^\t]+)", lines[0])
if not match or match.group(2) != expected_ref:
    raise SystemExit("remote returned a malformed or unexpected ref")
print(json.dumps({
    "schema": 1,
    "repository": remote,
    "ref": expected_ref,
    "commit": match.group(1),
}, sort_keys=True))
PY
