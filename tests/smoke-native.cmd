@echo off
setlocal EnableExtensions DisableDelayedExpansion
pushd "%~dp0.." || exit /b 1
if not exist bin\bitjs.exe (
    >&2 echo Missing bin\bitjs.exe. First run tools\build-native.cmd.
    popd
    exit /b 1
)
set "tmp=bin\native-smoke-%RANDOM%-%RANDOM%-%RANDOM%"
md "%tmp%" 2>nul || goto failed_no_temp
set "stage=compiler version"
bin\bitjs.exe --version || goto failed
set "stage=tests\smoke.bjs"
bin\bitjs.exe tests\smoke.bjs -o "%tmp%\smoke.exe" || goto failed
"%tmp%\smoke.exe" < tests\smoke-input.txt > "%tmp%\output.txt" || goto failed
fc /b tests\smoke-expected.txt "%tmp%\output.txt" >nul || goto failed
set "stage=examples\arrays.bjs"
bin\bitjs.exe examples\arrays.bjs -o "%tmp%\arrays.exe" || goto failed
"%tmp%\arrays.exe" > "%tmp%\arrays.txt" || goto failed
fc /b examples\EXPECTED-ARRAYS.txt "%tmp%\arrays.txt" >nul || goto failed
set "stage=examples\dynamic-arrays.bjs"
bin\bitjs.exe examples\dynamic-arrays.bjs -o "%tmp%\dynamic-arrays.exe" || goto failed
"%tmp%\dynamic-arrays.exe" > "%tmp%\dynamic-arrays.txt" || goto failed
fc /b examples\EXPECTED-DYNAMIC-ARRAYS.txt "%tmp%\dynamic-arrays.txt" >nul || goto failed
set "stage=examples\records.bjs"
bin\bitjs.exe examples\records.bjs -o "%tmp%\records.exe" || goto failed
"%tmp%\records.exe" > "%tmp%\records.txt" || goto failed
fc /b examples\EXPECTED-RECORDS.txt "%tmp%\records.txt" >nul || goto failed
set "stage=examples\aggregates.bjs"
bin\bitjs.exe examples\aggregates.bjs -o "%tmp%\aggregates.exe" || goto failed
"%tmp%\aggregates.exe" > "%tmp%\aggregates.txt" || goto failed
fc /b examples\EXPECTED-AGGREGATES.txt "%tmp%\aggregates.txt" >nul || goto failed
set "stage=examples\classes.bjs"
bin\bitjs.exe examples\classes.bjs -o "%tmp%\classes.exe" || goto failed
"%tmp%\classes.exe" > "%tmp%\classes.txt" || goto failed
fc /b examples\EXPECTED-CLASSES.txt "%tmp%\classes.txt" >nul || goto failed
set "stage=examples\scaling.bjs"
bin\bitjs.exe examples\scaling.bjs -o "%tmp%\scaling.exe" || goto failed
"%tmp%\scaling.exe" > "%tmp%\scaling.txt" || goto failed
fc /b examples\EXPECTED-SCALING.txt "%tmp%\scaling.txt" >nul || goto failed
set "stage=examples\oop-access-static.bjs"
bin\bitjs.exe examples\oop-access-static.bjs -o "%tmp%\oop.exe" || goto failed
"%tmp%\oop.exe" > "%tmp%\oop.txt" || goto failed
fc /b examples\EXPECTED-OOP-ACCESS-STATIC.txt "%tmp%\oop.txt" >nul || goto failed
set "stage=examples\oop-inheritance.bjs"
bin\bitjs.exe examples\oop-inheritance.bjs -o "%tmp%\inheritance.exe" || goto failed
"%tmp%\inheritance.exe" > "%tmp%\inheritance.txt" || goto failed
fc /b examples\EXPECTED-OOP-INHERITANCE.txt "%tmp%\inheritance.txt" >nul || goto failed
set "stage=examples\global-bindings.bjs"
bin\bitjs.exe examples\global-bindings.bjs -o "%tmp%\globals.exe" || goto failed
"%tmp%\globals.exe" > "%tmp%\globals.txt" || goto failed
fc /b examples\EXPECTED-GLOBAL-BINDINGS.txt "%tmp%\globals.txt" >nul || goto failed
set "stage=examples\oop-interfaces.bjs"
bin\bitjs.exe examples\oop-interfaces.bjs -o "%tmp%\interfaces.exe" || goto failed
"%tmp%\interfaces.exe" > "%tmp%\interfaces.txt" || goto failed
fc /b examples\EXPECTED-OOP-INTERFACES.txt "%tmp%\interfaces.txt" >nul || goto failed
set "stage=examples\generics.bjs"
bin\bitjs.exe examples\generics.bjs -o "%tmp%\generics.exe" || goto failed
"%tmp%\generics.exe" > "%tmp%\generics.txt" || goto failed
fc /b examples\EXPECTED-GENERICS.txt "%tmp%\generics.txt" >nul || goto failed
set "stage=examples\modules\main.bjs"
bin\bitjs.exe examples\modules\main.bjs -o "%tmp%\modules.exe" || goto failed
"%tmp%\modules.exe" > "%tmp%\modules.txt" || goto failed
fc /b examples\modules\EXPECTED.txt "%tmp%\modules.txt" >nul || goto failed
set "stage=examples\quality.bjs"
bin\bitjs.exe examples\quality.bjs -o "%tmp%\quality.exe" || goto failed
"%tmp%\quality.exe" > "%tmp%\quality.txt" || goto failed
fc /b examples\EXPECTED-QUALITY.txt "%tmp%\quality.txt" >nul || goto failed
for %%O in (-O0 -O1) do (
    set "stage=examples\array-fastpath.bjs %%O"
    bin\bitjs.exe examples\array-fastpath.bjs %%O -o "%tmp%\fastpath%%O.exe" || goto failed
    "%tmp%\fastpath%%O.exe" > "%tmp%\fastpath%%O.txt" || goto failed
    fc /b examples\EXPECTED-ARRAY-FASTPATH.txt "%tmp%\fastpath%%O.txt" >nul || goto failed
)
set "stage=examples\declarations.bjs"
bin\bitjs.exe examples\declarations.bjs -o "%tmp%\declarations.exe" || goto failed
"%tmp%\declarations.exe" > "%tmp%\declarations.txt" || goto failed
fc /b examples\EXPECTED-DECLARATIONS.txt "%tmp%\declarations.txt" >nul || goto failed
set "stage=examples\typed-ir.bjs"
bin\bitjs.exe examples\typed-ir.bjs -o "%tmp%\typed.exe" || goto failed
"%tmp%\typed.exe" > "%tmp%\typed.txt" || goto failed
fc /b examples\EXPECTED-TYPED-IR.txt "%tmp%\typed.txt" >nul || goto failed
set "stage=typed IR dump"
bin\bitjs.exe --emit-typed-ir examples\typed-ir.bjs -o "%tmp%\typed.tir" || goto failed
findstr /c:"binary mul lhs=i32 rhs=i32 common=i32" "%tmp%\typed.tir" >nul || goto failed
for %%O in (-O0 -O1) do (
    set "stage=examples\constant-folding.bjs %%O"
    bin\bitjs.exe examples\constant-folding.bjs %%O -o "%tmp%\fold%%O.exe" || goto failed
    "%tmp%\fold%%O.exe" > "%tmp%\fold%%O.txt" || goto failed
    fc /b examples\EXPECTED-CONSTANT-FOLDING.txt "%tmp%\fold%%O.txt" >nul || goto failed
)
set "stage=constant folding ASM dump"
bin\bitjs.exe examples\constant-folding.bjs -O1 --emit-ir -o "%tmp%\fold.ir" || goto failed
findstr /c:"mov eax,7" "%tmp%\fold.ir" >nul || goto failed
findstr /c:"314159" "%tmp%\fold.ir" >nul
if not errorlevel 1 goto failed
for %%O in (-O0 -O1) do (
    set "stage=examples\register-allocation.bjs %%O"
    bin\bitjs.exe examples\register-allocation.bjs %%O -o "%tmp%\reg%%O.exe" || goto failed
    "%tmp%\reg%%O.exe" > "%tmp%\reg%%O.txt" || goto failed
    fc /b examples\EXPECTED-REGISTER-ALLOCATION.txt "%tmp%\reg%%O.txt" >nul || goto failed
)
for %%O in (-O0 -O1) do (
    set "stage=examples\scalar-codegen.bjs %%O"
    bin\bitjs.exe examples\scalar-codegen.bjs %%O -o "%tmp%\scalar%%O.exe" || goto failed
    "%tmp%\scalar%%O.exe" > "%tmp%\scalar%%O.txt" || goto failed
    fc /b examples\EXPECTED-SCALAR-CODEGEN.txt "%tmp%\scalar%%O.txt" >nul || goto failed
)
for %%O in (-O0 -O1) do (
    set "stage=examples\xmm-codegen.bjs %%O"
    bin\bitjs.exe examples\xmm-codegen.bjs %%O -o "%tmp%\xmm%%O.exe" || goto failed
    "%tmp%\xmm%%O.exe" > "%tmp%\xmm%%O.txt" || goto failed
    fc /b examples\EXPECTED-XMM-CODEGEN.txt "%tmp%\xmm%%O.txt" >nul || goto failed
)
for %%O in (-O0 -O1) do (
    set "stage=examples\call-codegen.bjs %%O"
    bin\bitjs.exe examples\call-codegen.bjs %%O -o "%tmp%\call%%O.exe" || goto failed
    "%tmp%\call%%O.exe" > "%tmp%\call%%O.txt" || goto failed
    fc /b examples\EXPECTED-CALL-CODEGEN.txt "%tmp%\call%%O.txt" >nul || goto failed
)
for %%O in (-O0 -O1) do (
    set "stage=examples\runtime-linking.bjs %%O"
    bin\bitjs.exe examples\runtime-linking.bjs %%O -o "%tmp%\runtime-linking%%O.exe" || goto failed
    "%tmp%\runtime-linking%%O.exe" > "%tmp%\runtime-linking%%O.txt" || goto failed
    fc /b examples\EXPECTED-RUNTIME-LINKING.txt "%tmp%\runtime-linking%%O.txt" >nul || goto failed
)
for %%O in (-O0 -O1) do (
    set "stage=examples\runtime-linking-text.bjs %%O"
    bin\bitjs.exe examples\runtime-linking-text.bjs %%O -o "%tmp%\runtime-linking-text%%O.exe" || goto failed
    "%tmp%\runtime-linking-text%%O.exe" > "%tmp%\runtime-linking-text%%O.txt" || goto failed
    fc /b examples\EXPECTED-RUNTIME-LINKING-TEXT.txt "%tmp%\runtime-linking-text%%O.txt" >nul || goto failed
)
for %%O in (-O0 -O1) do (
    set "stage=examples\runtime-linking-aggregate.bjs %%O"
    bin\bitjs.exe examples\runtime-linking-aggregate.bjs %%O -o "%tmp%\runtime-linking-aggregate%%O.exe" || goto failed
    "%tmp%\runtime-linking-aggregate%%O.exe" > "%tmp%\runtime-linking-aggregate%%O.txt" || goto failed
    fc /b examples\EXPECTED-RUNTIME-LINKING-AGGREGATE.txt "%tmp%\runtime-linking-aggregate%%O.txt" >nul || goto failed
)
for %%O in (-O0 -O1) do (
    set "stage=examples\runtime-linking-unicode.bjs %%O"
    bin\bitjs.exe examples\runtime-linking-unicode.bjs %%O -o "%tmp%\runtime-linking-unicode%%O.exe" || goto failed
    "%tmp%\runtime-linking-unicode%%O.exe" > "%tmp%\runtime-linking-unicode%%O.txt" || goto failed
    fc /b examples\EXPECTED-RUNTIME-LINKING-UNICODE.txt "%tmp%\runtime-linking-unicode%%O.txt" >nul || goto failed
)
set "stage=runtime linker size check"
for %%A in ("%tmp%\runtime-linking-O1.exe") do for %%B in ("%tmp%\runtime-linking-O0.exe") do if %%~zA GEQ %%~zB goto failed
for %%O in (-O0 -O1) do (
    set "stage=examples\overloads.bjs %%O"
    bin\bitjs.exe examples\overloads.bjs %%O -o "%tmp%\overloads%%O.exe" || goto failed
    "%tmp%\overloads%%O.exe" > "%tmp%\overloads%%O.txt" || goto failed
    fc /b examples\EXPECTED-OVERLOADS.txt "%tmp%\overloads%%O.txt" >nul || goto failed
)
rem Cleanup ONLY after every compile, execution and byte comparison succeeded.
set "cleanup_tries=0"
:cleanup_retry
rd /s /q "%tmp%"
if not exist "%tmp%" goto cleanup_done
set /a cleanup_tries+=1 >nul
if %cleanup_tries% GEQ 3 goto cleanup_warning
timeout /t 1 /nobreak >nul 2>&1
goto cleanup_retry
:cleanup_warning
>&2 echo WARN: all tests passed, but cleanup failed for "%tmp%".
:cleanup_done
echo PASS: real native Windows compile and execution; byte-exact redirected input/output, fixed/dynamic arrays, split, structs/enums, nested aggregates, classes, inheritance and virtual dispatch, globals and defaults, interfaces and checked casts, generics and multi-file modules; array fastpath -O0/-O1 forward declarations, typed IR, constant folding, local DCE, register allocation slot reuse, scalar, XMM and call codegen and function-level runtime linking and overloads.
popd
exit /b 0
:failed
>&2 echo FAIL: native Windows smoke test at "%stage%". Diagnostic files retained in "%tmp%".
popd
exit /b 1
:failed_no_temp
>&2 echo FAIL: could not create test directory.
popd
exit /b 1
