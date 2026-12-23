@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem Build the Windows standalone compiler with GNU x64 COFF binutils.
rem Runtime templates for both targets are the reproducible textual snapshot.
set "ROOT=%~dp0.."
pushd "%ROOT%" || exit /b 1
set "as_tool=as"
set "ld_tool=ld"
set "dlltool=dlltool"
if defined BITJS_AS set "as_tool=%BITJS_AS%"
if defined BITJS_LD set "ld_tool=%BITJS_LD%"
if defined BITJS_DLLTOOL set "dlltool=%BITJS_DLLTOOL%"
if not exist bin\ md bin
set "tmp=bin\native-build-%RANDOM%-%RANDOM%-%RANDOM%"
md "%tmp%" 2>nul
if errorlevel 1 goto failed_no_temp
set "asm=%tmp%\native.s"
> "%asm%" echo .equ WINDOWS,1
>> "%asm%" echo .equ NATIVE_DRIVER,1
>> "%asm%" echo .equ COFF_BOOTSTRAP,1
for %%F in (src\core.s src\lexer.s src\symbols.s src\statements.s src\expressions.s src\string_methods.s src\binary.s src\arrays.s src\records.s src\generics.s src\modules.s runtime\input_float.s runtime\os.s runtime\heap.s src\memory.s src\storage.s) do (
    type "%%F" >> "%asm%" || goto failed
    >> "%asm%" echo.
)
>> "%asm%" echo .text
for %%F in (src\native_backend.s src\native_image.s src\native_cli.s) do (
    type "%%F" >> "%asm%" || goto failed
    >> "%asm%" echo.
)
"%as_tool%" -I . --64 -o "%tmp%\compiler.o" "%asm%"
if errorlevel 1 goto failed
"%dlltool%" -d runtime\native_kernel32.def -l "%tmp%\kernel32.a"
if errorlevel 1 goto failed
"%ld_tool%" -m i386pep --subsystem console --entry _start --dynamicbase --nxcompat --no-insert-timestamp -o "%tmp%\bitjs.exe" "%tmp%\compiler.o" "%tmp%\kernel32.a"
if errorlevel 1 goto failed
move /Y "%tmp%\bitjs.exe" bin\bitjs.exe >nul
if errorlevel 1 goto failed
rd /s /q "%tmp%"
echo Built native compiler: bin\bitjs.exe
popd
exit /b 0
:failed
rd /s /q "%tmp%"
:failed_no_temp
>&2 echo bitjs: error: native compiler bootstrap failed
popd
exit /b 1
