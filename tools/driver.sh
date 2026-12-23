#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
. "$ROOT/tools/common.sh"
[ "$(uname -s)" = Linux ] && [ "$(uname -m)" = x86_64 ] || die "Linux x86-64 required"
target=$LINUX
source=
output=
mode=executable
mode_seen=0
while [ "$#" -gt 0 ]; do
    case "$1" in
        --version) printf 'BitJS %s\n' "$VERSION"; exit 0;;
        --help|-h)
            printf '%s\n' 'Usage: bitjs [--target linux-x86_64|windows-x86_64] [-S|-c] [-O0] [-o OUTPUT] source.bjs'
            printf '%s\n' 'Native assembly compiler; GNU as/ld; no Python required.'
            exit 0;;
        --target) [ "$#" -ge 2 ] || die "missing --target value"; target=$2; shift;;
        --target=*) target=${1#--target=};;
        -o) [ "$#" -ge 2 ] || die "missing -o value"; output=$2; shift;;
        -S|-c)
            [ "$mode_seen" = 0 ] || die "-S and -c are mutually exclusive"
            mode_seen=1
            if [ "$1" = -S ]; then mode=assembly; else mode=object; fi;;
        -O0) ;;
        -O) [ "$#" -ge 2 ] && [ "$2" = 0 ] || die "only -O0 is supported"; shift;;
        -*) die "unknown option: $1";;
        *) [ -z "$source" ] || die "one source file expected"; source=$1;;
    esac
    shift
done
valid_target "$target" || die "unsupported target: $target"
[ -n "$source" ] || die "a .bjs source file is required"
case "$source" in *.bjs) ;; *) die "source file must end in .bjs";; esac
[ -f "$source" ] && [ -r "$source" ] || die "source file not readable: $source"
[ "$mode" != object ] || [ "$target" = "$LINUX" ] || die "-c currently supports Linux ELF objects only"
if [ -z "$output" ]; then
    case "$mode" in
        assembly) output=${source%.bjs}.s;;
        object) output=${source%.bjs}.o;;
        *) if [ "$target" = "$WINDOWS" ]; then output=${source%.bjs}.exe; else output=${source%.bjs}; fi;;
    esac
fi
# Check existing aliases (including hardlinks) as well as lexical/full path equivalence.
if [ "$(realpath -m -- "$source")" = "$(realpath -m -- "$output")" ] ||
   { [ -e "$output" ] && [ "$source" -ef "$output" ]; }; then
    die "output must not overwrite the source file"
fi
[ ! -d "$output" ] || die "output is a directory"
outdir=$(dirname -- "$output")
mkdir -p -- "$outdir" || die "cannot create output directory"
outdir=$(realpath -- "$outdir")
tmp=$(mktemp -d "$outdir/bitjs.XXXXXXXX") || die "cannot create temporary build directory"
trap 'rm -rf -- "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
ensure_core "$LINUX" 0
core=$(core_path "$LINUX")
if ! "$core" < "$source" > "$tmp/body.s" 2> "$tmp/diagnostic"; then
    if [ -s "$tmp/diagnostic" ]; then
        while IFS= read -r line || [ -n "$line" ]; do
            printf '%s:%s\n' "$source" "$line" >&2
        done < "$tmp/diagnostic"
    else
        printf '%s:1:1: error: native compiler failed\n' "$source" >&2
    fi
    exit 1
fi
emit_program "$target" "$tmp/body.s" > "$tmp/source.s" || die "could not assemble runtime source"
if [ "$mode" = assembly ]; then
    result=$tmp/source.s
else
    result=$tmp/result
    assemble_image "$target" "$tmp/source.s" "$result" "$tmp" "$mode"
fi
mv -fT -- "$result" "$output" || die "cannot replace output; close running copy and check security log"
