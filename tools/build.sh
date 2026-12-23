#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
. "$ROOT/tools/common.sh"
[ "$(uname -s)" = Linux ] && [ "$(uname -m)" = x86_64 ] || die "build.sh requires Linux x86-64"
target=all
case "$#" in
  0) ;;
  1) case "$1" in --help|-h) printf 'Usage: tools/build.sh [--target linux-x86_64|windows-x86_64|all]\n'; exit 0;; *) die "expected --target TARGET";; esac;;
  2) [ "$1" = --target ] || die "expected --target TARGET"; target=$2;;
  *) die "expected --target TARGET";;
esac
if [ "$target" = all ]; then
    for target in "$LINUX" "$WINDOWS"; do
        ensure_core "$target" 1
        printf 'Built %s: %s\n' "$target" "$(core_path "$target")"
    done
else
    valid_target "$target" || die "unsupported target: $target"
    ensure_core "$target" 1
    printf 'Built %s: %s\n' "$target" "$(core_path "$target")"
fi
