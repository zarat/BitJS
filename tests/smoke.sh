#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
mkdir -p "$ROOT/bin"
tmp=$(mktemp -d "$ROOT/bin/smoke.XXXXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
"$ROOT/tools/build.sh" --target linux-x86_64
"$ROOT/bitjs-legacy" "$ROOT/tests/smoke.bjs" -o "$tmp/smoke"
"$tmp/smoke" < "$ROOT/tests/smoke-input.txt" > "$tmp/output"
cmp "$ROOT/tests/smoke-expected.txt" "$tmp/output"
printf 'PASS: native Linux smoke test (no Python)\n'
