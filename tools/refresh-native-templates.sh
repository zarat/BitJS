#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"
./tools/build-native.sh
tmp=$(mktemp "$ROOT/runtime/native-templates.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
{
    printf '# Generated runtime image template bytes. Rebuild with tools/refresh-native-templates.sh on Linux.\n'
    for pair in 'elf linux-x86_64' 'pe windows-x86_64'; do
        set -- $pair
        printf '.balign 8\nnb_%s_template:\n' "$1"
        od -v -An -tx1 -w16 "build/native/$2/runtime.bin" | awk 'NF { printf "    .byte "; for(i=1;i<=NF;i++) printf "%s0x%s", (i==1?"":","), $i; printf "\n" }'
        printf 'nb_%s_end:\n' "$1"
        cat "build/native/$2/runtime-meta.inc"
    done
} > "$tmp"
mv -fT -- "$tmp" runtime/native_templates.inc
