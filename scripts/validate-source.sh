#!/usr/bin/env bash
set -euo pipefail
src=${1:?usage: validate-source.sh KERNEL_SOURCE_DIR}
for p in patches/*.patch; do
  [[ -e "$p" ]] || continue
  git -C "$src" apply --check "$PWD/$p"
done
