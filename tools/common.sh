# POSIX shell code, sourced by build.sh and driver.sh.
VERSION=0.0.31-overloads-legacy
LINUX=linux-x86_64
WINDOWS=windows-x86_64
die() { printf 'bitjs: error: %s\n' "$*" >&2; exit 1; }
valid_target() { [ "$1" = "$LINUX" ] || [ "$1" = "$WINDOWS" ]; }
core_path() {
    case "$1" in
      "$LINUX") printf '%s/bin/bitjs-core-linux\n' "$ROOT";;
      "$WINDOWS") printf '%s/bin/bitjs-core-windows.exe\n' "$ROOT";;
      *) die "unknown target: $1";;
    esac
}
tool_as() {
    if [ "$1" = "$LINUX" ]; then printf '%s\n' "${BITJS_ELF_AS:-as}"; else printf '%s\n' "${BITJS_AS:-as}"; fi
}
tool_ld() {
    if [ "$1" = "$LINUX" ]; then printf '%s\n' "${BITJS_ELF_LD:-ld}"; else printf '%s\n' "${BITJS_LD:-ld}"; fi
}
# Assemble text from reviewed source files (never execute source as a shell).
emit_core() {
    if [ "$1" = "$WINDOWS" ]; then printf '.equ WINDOWS,1\n'; else printf '.equ WINDOWS,0\n'; fi
    for f in src/core.s src/lexer.s src/symbols.s src/statements.s src/expressions.s src/string_methods.s src/binary.s src/arrays.s src/records.s src/generics.s src/modules.s runtime/input_float.s runtime/os.s runtime/heap.s src/memory.s src/storage.s; do
        cat -- "$ROOT/$f" || return 1
        printf '\n'
    done
    if [ "$1" = "$LINUX" ]; then printf '.section .note.GNU-stack,"",@progbits\n'; fi
}
emit_program() {
    if [ "$1" = "$WINDOWS" ]; then printf '.equ WINDOWS,1\n'; else printf '.equ WINDOWS,0\n'; fi
    for f in runtime/program.s runtime/int128.s runtime/input.s runtime/input_float.s runtime/os.s runtime/heap.s runtime/string.s runtime/array.s runtime/record.s runtime/path.s runtime/unicode15-data.s; do
        if [ "$f" = runtime/unicode15-data.s ]; then printf '.ifdef RUNTIME_LINK_PARTS\nRT_PART unicode_data\n.endif\n'; fi
        cat -- "$ROOT/$f" || return 1
        printf '\n'
    done
    cat -- "$2" || return 1
    printf '\n'
    cat -- "$ROOT/runtime/data.s" || return 1
    printf '\n'
    if [ "$1" = "$LINUX" ]; then printf '.section .note.GNU-stack,"",@progbits\n'; fi
}
# Link with the actual system API import names, not an executing stub.
windows_imports() {
    d=$1
    definition=${2:-"$ROOT/runtime/kernel32.def"}
    if [ -n "${BITJS_WINDOWS_IMPORT_LIB:-}" ]; then
        [ -f "$BITJS_WINDOWS_IMPORT_LIB" ] || die "BITJS_WINDOWS_IMPORT_LIB not found"
        printf '%s\n' "$BITJS_WINDOWS_IMPORT_LIB"
        return
    fi
    dt=${BITJS_DLLTOOL:-}
    if [ -z "$dt" ] && command -v dlltool >/dev/null 2>&1; then dt=dlltool; fi
    if [ -n "$dt" ]; then
        "$dt" -d "$definition" -l "$d/kernel32-import.a" >&2 || die "dlltool failed"
    else
        # GNU ld i386pep fallback on Linux; temporary export-name DLL never loaded/distributed.
        {
            printf '.intel_syntax noprefix\n.text\n'
            while IFS= read -r line; do
                case "$line" in
                    "  "*) n=${line#  }; printf '.global %s\n%s: ret\n' "$n" "$n";;
                esac
            done < "$definition"
        } > "$d/exports.s"
        "$(tool_as "$WINDOWS")" --64 -o "$d/exports.o" "$d/exports.s" >&2 || die "import metadata assembly failed"
        "$(tool_ld "$WINDOWS")" -m i386pep --shared --entry 0 --out-implib "$d/kernel32-import.a" -o "$d/import-stub.dll" "$d/exports.o" "$definition" >&2 || die "import archive failed; install x64 GNU binutils with i386pep or dlltool"
    fi
    printf '%s\n' "$d/kernel32-import.a"
}
assemble_image() {
    target=$1
    input=$2
    result=$3
    work=$4
    mode=$5
    as_tool=$(tool_as "$target")
    ld_tool=$(tool_ld "$target")
    "$as_tool" --64 -o "$work/program.o" "$input" || die "assembler failed"
    if [ "$mode" = object ]; then
        [ "$target" = "$LINUX" ] || die "Windows COFF object emission is not implemented"
        # Verify object is ELF instead of quietly returning a wrong format.
        magic=$(od -An -tx1 -N4 "$work/program.o" | tr -d ' \n')
        [ "$magic" = 7f454c46 ] || die "ELF64 assembler required; set BITJS_ELF_AS"
        mv -- "$work/program.o" "$result" || die "could not stage object"
    elif [ "$target" = "$LINUX" ]; then
        "$ld_tool" -m elf_x86_64 -z noexecstack -o "$result" "$work/program.o" || die "ELF linker failed"
        chmod +x -- "$result"
    else
        imports=$(windows_imports "$work") || die "import library unavailable"
        "$ld_tool" -m i386pep --subsystem console --entry _start --dynamicbase --nxcompat --no-insert-timestamp -o "$work/result.exe" "$work/program.o" "$imports" || die "PE linker failed"
        mv -- "$work/result.exe" "$result" || die "could not stage PE image"
    fi
}
# SHA-256 signature over the actual assembled compiler source and import
# definition, plus toolchain scripts/version. Not a security attestation.
ensure_core() (
    set -eu
    t=$1
    force=$2
    path=$(core_path "$t")
    mkdir -p -- "$ROOT/bin"
    work=$(mktemp -d "$ROOT/bin/bitjs-core.XXXXXXXX") || die "cannot create build directory"
    trap 'rm -rf -- "$work"' EXIT
    trap 'exit 1' HUP INT TERM
    emit_core "$t" > "$work/core.s" || die "could not collect compiler sources"
    cat -- "$work/core.s" "$ROOT/src/hash.s" "$ROOT/src/declarations.s" "$ROOT/src/typed_ir.s" "$ROOT/src/ir_optimizer.s" "$ROOT/src/compare_branch.s" "$ROOT/runtime/kernel32.def" "$ROOT/tools/common.sh" "$ROOT/tools/build.sh" > "$work/signature-input" || die "cannot read cache inputs"
    hashline=$(sha256sum "$work/signature-input") || die "cannot hash compiler source"
    signature=${hashline%% *}
    if [ "$force" = 0 ] && [ -f "$path" ] && [ -f "$path.stamp" ] &&
        [ "$(cat "$path.stamp")" = "$signature" ]; then
        exit 0
    fi
    assemble_image "$t" "$work/core.s" "$work/result" "$work" executable
    # Stage in the same directory/filesystem; preserve prior output on failure.
    mv -fT -- "$work/result" "$path" || die "cannot replace compiler; close running copy and check security log"
    printf '%s\n' "$signature" > "$work/stamp"
    mv -fT -- "$work/stamp" "$path.stamp" || die "cannot replace cache marker"
)
