#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
[ -x "$ROOT/bin/bitjs" ] || { echo "First run tools/build-native.sh" >&2; exit 1; }
d=$(mktemp -d "$ROOT/bin/native-smoke.XXXXXXXX")
trap 'rm -rf -- "$d"' EXIT
trap 'exit 1' HUP INT TERM
PATH= "$ROOT/bin/bitjs" --version
PATH= "$ROOT/bin/bitjs" "$ROOT/tests/smoke.bjs" -o "$d/smoke"
"$d/smoke" < "$ROOT/tests/smoke-input.txt" > "$d/output"
cmp "$ROOT/tests/smoke-expected.txt" "$d/output"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/arrays.bjs" -o "$d/arrays"
"$d/arrays" > "$d/arrays.txt"
cmp "$ROOT/examples/EXPECTED-ARRAYS.txt" "$d/arrays.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/dynamic-arrays.bjs" -o "$d/dynamic-arrays"
"$d/dynamic-arrays" > "$d/dynamic-arrays.txt"
cmp "$ROOT/examples/EXPECTED-DYNAMIC-ARRAYS.txt" "$d/dynamic-arrays.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/records.bjs" -o "$d/records"
"$d/records" > "$d/records.txt"
cmp "$ROOT/examples/EXPECTED-RECORDS.txt" "$d/records.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/aggregates.bjs" -o "$d/aggregates"
"$d/aggregates" > "$d/aggregates.txt"
cmp "$ROOT/examples/EXPECTED-AGGREGATES.txt" "$d/aggregates.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/classes.bjs" -o "$d/classes"
"$d/classes" > "$d/classes.txt"
cmp "$ROOT/examples/EXPECTED-CLASSES.txt" "$d/classes.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/scaling.bjs" -o "$d/scaling"
"$d/scaling" > "$d/scaling.txt"
cmp "$ROOT/examples/EXPECTED-SCALING.txt" "$d/scaling.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/oop-access-static.bjs" -o "$d/oop"
"$d/oop" > "$d/oop.txt"
cmp "$ROOT/examples/EXPECTED-OOP-ACCESS-STATIC.txt" "$d/oop.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/oop-inheritance.bjs" -o "$d/inheritance"
"$d/inheritance" > "$d/inheritance.txt"
cmp "$ROOT/examples/EXPECTED-OOP-INHERITANCE.txt" "$d/inheritance.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/global-bindings.bjs" -o "$d/globals"
"$d/globals" > "$d/globals.txt"
cmp "$ROOT/examples/EXPECTED-GLOBAL-BINDINGS.txt" "$d/globals.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/oop-interfaces.bjs" -o "$d/interfaces"
"$d/interfaces" > "$d/interfaces.txt"
cmp "$ROOT/examples/EXPECTED-OOP-INTERFACES.txt" "$d/interfaces.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/generics.bjs" -o "$d/generics"
"$d/generics" > "$d/generics.txt"
cmp "$ROOT/examples/EXPECTED-GENERICS.txt" "$d/generics.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/modules/main.bjs" -o "$d/modules"
"$d/modules" > "$d/modules.txt"
cmp "$ROOT/examples/modules/EXPECTED.txt" "$d/modules.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/quality.bjs" -o "$d/quality"
"$d/quality" > "$d/quality.txt"
cmp "$ROOT/examples/EXPECTED-QUALITY.txt" "$d/quality.txt"
for level in -O0 -O1; do
    PATH= "$ROOT/bin/bitjs" "$ROOT/examples/array-fastpath.bjs" "$level" -o "$d/fastpath$level"
    "$d/fastpath$level" > "$d/fastpath$level.txt"
    cmp "$ROOT/examples/EXPECTED-ARRAY-FASTPATH.txt" "$d/fastpath$level.txt"
done
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/declarations.bjs" -o "$d/declarations"
"$d/declarations" > "$d/declarations.txt"
cmp "$ROOT/examples/EXPECTED-DECLARATIONS.txt" "$d/declarations.txt"
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/typed-ir.bjs" -o "$d/typed"
"$d/typed" > "$d/typed.txt"
cmp "$ROOT/examples/EXPECTED-TYPED-IR.txt" "$d/typed.txt"
PATH= "$ROOT/bin/bitjs" --emit-typed-ir "$ROOT/examples/typed-ir.bjs" -o "$d/typed.tir"
grep -F 'binary mul lhs=i32 rhs=i32 common=i32' "$d/typed.tir" >/dev/null
for level in -O0 -O1; do
    PATH= "$ROOT/bin/bitjs" "$ROOT/examples/constant-folding.bjs" "$level" -o "$d/fold$level"
    "$d/fold$level" > "$d/fold$level.txt"
    cmp "$ROOT/examples/EXPECTED-CONSTANT-FOLDING.txt" "$d/fold$level.txt"
done
PATH= "$ROOT/bin/bitjs" "$ROOT/examples/constant-folding.bjs" -O1 --emit-ir -o "$d/fold.ir"
grep -F 'mov eax,7' "$d/fold.ir" >/dev/null
if grep -F '314159' "$d/fold.ir" >/dev/null; then exit 1; fi
for level in -O0 -O1; do
    PATH= "$ROOT/bin/bitjs" "$ROOT/examples/register-allocation.bjs" "$level" -o "$d/reg$level"
    "$d/reg$level" > "$d/reg$level.txt"
    cmp "$ROOT/examples/EXPECTED-REGISTER-ALLOCATION.txt" "$d/reg$level.txt"
done
for level in -O0 -O1; do
    PATH= "$ROOT/bin/bitjs" "$ROOT/examples/scalar-codegen.bjs" "$level" -o "$d/scalar$level"
    "$d/scalar$level" > "$d/scalar$level.txt"
    cmp "$ROOT/examples/EXPECTED-SCALAR-CODEGEN.txt" "$d/scalar$level.txt"
done
for level in -O0 -O1; do
    PATH= "$ROOT/bin/bitjs" "$ROOT/examples/xmm-codegen.bjs" "$level" -o "$d/xmm$level"
    "$d/xmm$level" > "$d/xmm$level.txt"
    cmp "$ROOT/examples/EXPECTED-XMM-CODEGEN.txt" "$d/xmm$level.txt"
done
for level in -O0 -O1; do
    PATH= "$ROOT/bin/bitjs" "$ROOT/examples/call-codegen.bjs" "$level" -o "$d/call$level"
    "$d/call$level" > "$d/call$level.txt"
    cmp "$ROOT/examples/EXPECTED-CALL-CODEGEN.txt" "$d/call$level.txt"
done
for level in -O0 -O1; do
    PATH= "$ROOT/bin/bitjs" "$ROOT/examples/runtime-linking.bjs" "$level" -o "$d/runtime-linking$level"
    "$d/runtime-linking$level" > "$d/runtime-linking$level.txt"
    cmp "$ROOT/examples/EXPECTED-RUNTIME-LINKING.txt" "$d/runtime-linking$level.txt"
done
for level in -O0 -O1; do
    PATH= "$ROOT/bin/bitjs" "$ROOT/examples/runtime-linking-text.bjs" "$level" -o "$d/runtime-linking-text$level"
    "$d/runtime-linking-text$level" > "$d/runtime-linking-text$level.txt"
    cmp "$ROOT/examples/EXPECTED-RUNTIME-LINKING-TEXT.txt" "$d/runtime-linking-text$level.txt"
done
for level in -O0 -O1; do
    PATH= "$ROOT/bin/bitjs" "$ROOT/examples/runtime-linking-aggregate.bjs" "$level" -o "$d/runtime-linking-aggregate$level"
    "$d/runtime-linking-aggregate$level" > "$d/runtime-linking-aggregate$level.txt"
    cmp "$ROOT/examples/EXPECTED-RUNTIME-LINKING-AGGREGATE.txt" "$d/runtime-linking-aggregate$level.txt"
done
for level in -O0 -O1; do
    PATH= "$ROOT/bin/bitjs" "$ROOT/examples/runtime-linking-unicode.bjs" "$level" -o "$d/runtime-linking-unicode$level"
    "$d/runtime-linking-unicode$level" > "$d/runtime-linking-unicode$level.txt"
    cmp "$ROOT/examples/EXPECTED-RUNTIME-LINKING-UNICODE.txt" "$d/runtime-linking-unicode$level.txt"
done
[ "$(wc -c < "$d/runtime-linking-O1")" -lt "$(wc -c < "$d/runtime-linking-O0")" ]
for level in -O0 -O1; do
    PATH= "$ROOT/bin/bitjs" "$ROOT/examples/overloads.bjs" "$level" -o "$d/overloads$level"
    "$d/overloads$level" > "$d/overloads$level.txt"
    cmp "$ROOT/examples/EXPECTED-OVERLOADS.txt" "$d/overloads$level.txt"
done
printf 'PASS: standalone Linux input/output, fixed/dynamic arrays, split, structs/enums, nested aggregates, classes, scaling and access/static OOP, inheritance and virtual dispatch, global bindings and defaults, interfaces and checked casts, generics and multi-file modules and optimized/reference array fastpaths forward declarations and typed IR, constant folding, local DCE, register allocation and slot reuse, scalar, XMM and call codegen and function-level runtime linking and overloads with empty compiler PATH\n' 
