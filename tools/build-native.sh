#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$ROOT"
. "$ROOT/tools/common.sh"
[ "$(uname -s)" = Linux ] && [ "$(uname -m)" = x86_64 ] || die "native bootstrap currently requires Linux x86-64 with GNU ELF/PE binutils"
mkdir -p build/native bin
# Read the PE section table of a linker probe. x86-64 bootstrap hosts are
# little-endian; od -tu2/-tu4 reads the PE little-endian fields directly.
pe_u16() { od -An -tu2 -j "$2" -N2 "$1" | tr -d '[:space:]'; }
pe_u32() { od -An -tu4 -j "$2" -N4 "$1" | tr -d '[:space:]'; }
pe_user_address() (
    f=$1
    pe=$(pe_u32 "$f" 60)
    [ "$(pe_u32 "$f" "$pe")" = 17744 ] || die "invalid PE template probe"
    n=$(pe_u16 "$f" "$((pe+6))")
    opts=$(pe_u16 "$f" "$((pe+20))")
    opt=$((pe+24))
    [ "$n" -gt 1 ] && [ "$n" -le 96 ] || die "invalid PE section count"
    [ "$(pe_u32 "$f" "$((opt+32))")" = 4096 ] || die "unexpected PE section alignment"
    [ "$(pe_u32 "$f" "$((opt+36))")" = 512 ] || die "unexpected PE file alignment"
    hdr=$(pe_u32 "$f" "$((opt+60))")
    next=$(((hdr+4095)&~4095))
    s=$((opt+opts))
    i=1
    while [ "$i" -lt "$n" ]; do
        va=$(pe_u32 "$f" "$((s+12))")
        vs=$(pe_u32 "$f" "$((s+8))")
        raw=$(pe_u32 "$f" "$((s+16))")
        [ "$va" -eq "$next" ] || die "nonadjacent runtime PE sections"
        [ "$vs" -ge "$raw" ] || vs=$raw
        [ "$vs" -gt 0 ] || die "empty runtime PE section"
        next=$((va+((vs+4095)&~4095)))
        s=$((s+40))
        i=$((i+1))
    done
    # The provisional .bjs must be last. Its gap is only in the build probe.
    [ "$(pe_u32 "$f" "$s")" = 1936351790 ] && [ "$(pe_u32 "$f" "$((s+4))")" = 0 ] || die "missing final .bjs section"
    if [ "${2:-}" = final ]; then
        [ "$(pe_u32 "$f" "$((s+12))")" -eq "$next" ] || die "final .bjs is not adjacent"
    fi
    printf '0x%x\n' "$((0x140000000+next))"
)
for target in "$LINUX" "$WINDOWS"; do
    d="$ROOT/build/native/$target"
    mkdir -p "$d"
    : > "$d/empty"
    {
        printf '.equ NATIVE_TEMPLATE,1\n.equ RUNTIME_LINK_PARTS,1\n'
        emit_program "$target" "$d/empty"
        printf '.section .bjs,"ax"\n.global bjs_main\nbjs_main:\n.byte 0,0,0,0,0\n'
    } > "$d/runtime.s"
    "$(tool_as "$target")" -I "$ROOT" --64 -o "$d/runtime.o" "$d/runtime.s"
    if [ "$target" = "$LINUX" ]; then
        "$(tool_ld "$target")" -m elf_x86_64 -z noexecstack --section-start=.bjs=0x800000 -o "$d/runtime-unstripped.bin" "$d/runtime.o"
        "$(tool_ld "$target")" -m elf_x86_64 -z noexecstack --section-start=.bjs=0x800000 -s -o "$d/runtime.bin" "$d/runtime.o"
    else
        imports=$(windows_imports "$d")
        # Provisional layout only to discover the end of the runtime sections.
        # Windows image sections must be contiguous in virtual address space.
        "$(tool_ld "$target")" -m i386pep --subsystem console --entry _start --image-base=0x140000000 --section-start=.bjs=0x140400000 --dynamicbase --nxcompat --no-insert-timestamp -s -o "$d/runtime-probe.bin" "$d/runtime.o" "$imports"
        user_address=$(pe_user_address "$d/runtime-probe.bin") || die "could not determine contiguous PE user section"
        "$(tool_ld "$target")" -m i386pep --subsystem console --entry _start --image-base=0x140000000 --section-start=".bjs=$user_address" --dynamicbase --nxcompat --no-insert-timestamp -o "$d/runtime-unstripped.bin" "$d/runtime.o" "$imports"
        "$(tool_ld "$target")" -m i386pep --subsystem console --entry _start --image-base=0x140000000 --section-start=".bjs=$user_address" --dynamicbase --nxcompat --no-insert-timestamp -s -o "$d/runtime.bin" "$d/runtime.o" "$imports"
        # Confirm relinking did not change the preceding section layout.
        [ "$(pe_user_address "$d/runtime-unstripped.bin" final)" = "$user_address" ] || die "PE runtime layout changed on relink"
        rm -f -- "$d/runtime-probe.bin"
    fi
    fmt=elf
    if [ "$target" = "$WINDOWS" ]; then fmt=pe; fi
    "$ROOT/tools/runtime-link-meta.sh" "$fmt" "$d" "$d/runtime-meta.inc"
done
# Both target templates are embedded in each host compiler. Compiler build uses
# GNU tools once. The produced standalone compiler uses only OS calls afterwards.
for target in "$LINUX" "$WINDOWS"; do
    d="$ROOT/build/native/$target"
    {
        printf '.equ NATIVE_DRIVER,1\n'
        emit_core "$target"
        printf '\n.text\n'
        cat src/native_backend.s src/native_image.s src/native_cli.s
    } > "$d/driver.s"
    "$(tool_as "$target")" -I "$ROOT" --64 -o "$d/driver.o" "$d/driver.s"
    if [ "$target" = "$LINUX" ]; then
        "$(tool_ld "$target")" -m elf_x86_64 -z noexecstack -o "$d/compiler" "$d/driver.o"
        mv -fT "$d/compiler" "$ROOT/bin/bitjs"
    else
        imports=$(windows_imports "$d" "$ROOT/runtime/native_kernel32.def")
        "$(tool_ld "$target")" -m i386pep --subsystem console --entry _start --dynamicbase --nxcompat --no-insert-timestamp -o "$d/compiler.exe" "$d/driver.o" "$imports"
        mv -fT "$d/compiler.exe" "$ROOT/bin/bitjs.exe"
    fi
    printf 'Built native compiler for %s\n' "$target"
done
