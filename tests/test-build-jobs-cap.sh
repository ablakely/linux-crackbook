#!/usr/bin/env bash
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
build=$root/scripts/build-packages.sh
[[ $(JOBS=4 "$build" --print-jobs) == 4 ]]
[[ $(JOBS=8 "$build" --print-jobs) == 8 ]]
[[ $(env -u JOBS "$build" --print-jobs) == 8 ]]
for jobs in 0 9 abc 08; do
	if JOBS=$jobs "$build" --print-jobs > /dev/null 2>&1; then
		echo "FAIL: JOBS=$jobs exceeded or violated the temporary build cap" >&2
		exit 1
	fi
done
if JOBS=8 "$build" unexpected-argument > /dev/null 2>&1; then
	echo 'FAIL: build wrapper accepted an unsupported argument' >&2
	exit 1
fi

echo 'PASS: package build wrapper defaults to eight jobs, accepts 1-8, and rejects overrides above the temporary cap'
