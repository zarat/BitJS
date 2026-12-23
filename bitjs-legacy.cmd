@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "ROOT=%~dp0"
set "VERSION=0.0.31-overloads-legacy"
set "LINUX=linux-x86_64"
set "WINDOWS=windows-x86_64"
set "target=%WINDOWS%"
set "mode=executable"
set "source="
set "out="
set "tmp="
set "ctmp="
if "%~1"=="--build-core" goto build_args
:parse
if "%~1"=="" goto parsed
if "%~1"=="--version" goto version
if "%~1"=="--help" goto help
if "%~1"=="-h" goto help
if "%~1"=="--target" goto opt_target
if "%~1"=="-o" goto opt_output
if "%~1"=="-S" goto opt_asm
if "%~1"=="-c" goto opt_obj
if "%~1"=="-O0" goto next
if "%~1"=="-O" goto opt_optimize
set "arg=%~1"
if "%arg:~0,9%"=="--target=" (
    set "target=%arg:~9%"
    goto next
)
if "%arg:~0,1%"=="-" goto bad_args
if defined source goto bad_args
set "source=%~f1"
set "base=%~dpn1"
set "ext=%~x1"
goto next
:opt_target
if "%~2"=="" goto bad_args
set "target=%~2"
shift
goto next
:opt_output
if "%~2"=="" goto bad_args
set "out=%~f2"
shift
goto next
:opt_asm
if not "%mode%"=="executable" goto bad_args
set "mode=assembly"
goto next
:opt_obj
if not "%mode%"=="executable" goto bad_args
set "mode=object"
goto next
:opt_optimize
if not "%~2"=="0" goto bad_args
shift
:next
shift
goto parse
:parsed
if not "%target%"=="%WINDOWS%" if not "%target%"=="%LINUX%" goto bad_args
if not defined source goto bad_args
if /i not "%ext%"==".bjs" goto bad_args
if not exist "%source%" goto bad_args
if "%mode%"=="object" if not "%target%"=="%LINUX%" (
    >&2 echo bitjs: error: -c currently supports Linux ELF objects only
    exit /b 1
)
if defined out goto output_ready
if "%mode%"=="assembly" set "out=%base%.s"
if "%mode%"=="object" set "out=%base%.o"
if "%mode%"=="executable" if "%target%"=="%WINDOWS%" set "out=%base%.exe"
if "%mode%"=="executable" if "%target%"=="%LINUX%" set "out=%base%"
:output_ready
if /i "%source%"=="%out%" (
    >&2 echo bitjs: error: output must not overwrite source
    exit /b 1
)
if exist "%out%\" goto bad_args
for %%F in ("%out%") do set "outdir=%%~dpF"
if not exist "%outdir%" md "%outdir%"
if not exist "%outdir%" goto fail
set "temp_parent=%outdir%"
call :make_temp
if errorlevel 1 goto fail
set "tmp=%made_temp%"
set "ctarget=%WINDOWS%"
set "force=0"
call :ensure_core
if errorlevel 1 goto fail
"%ROOT%bin\bitjs-core-windows.exe" < "%source%" > "%tmp%\body.s" 2> "%tmp%\diagnostic"
if errorlevel 1 goto core_error
set "assembled=%tmp%\source.s"
set "emit_target=%target%"
call :emit_header
if errorlevel 1 goto fail
for %%F in (runtime\program.s runtime\int128.s runtime\input.s runtime\input_float.s runtime\os.s runtime\heap.s runtime\string.s runtime\array.s runtime\record.s runtime\path.s runtime\unicode15-data.s) do (
    type "%ROOT%%%F" >> "%assembled%" || goto fail
    >> "%assembled%" echo.
)
type "%tmp%\body.s" >> "%assembled%" || goto fail
>> "%assembled%" echo.
type "%ROOT%runtime\data.s" >> "%assembled%" || goto fail
call :emit_footer
if errorlevel 1 goto fail
set "aresult=%assembled%"
if "%mode%"=="assembly" goto publish
set "atarget=%target%"
set "ainput=%assembled%"
set "awork=%tmp%"
set "amode=%mode%"
set "aresult=%tmp%\result"
if "%target%"=="%WINDOWS%" set "aresult=%tmp%\result.exe"
call :assemble
if errorlevel 1 goto fail
:publish
move /Y "%aresult%" "%out%" >nul
if errorlevel 1 goto fail
rd /s /q "%tmp%"
exit /b 0
:core_error
setlocal EnableDelayedExpansion
for /f "usebackq delims=" %%L in ("!tmp!\diagnostic") do >&2 echo(!source!:%%L
endlocal
goto fail
:build_args
shift
set "ctarget=%WINDOWS%"
set "force=1"
if "%~1"=="" goto build_one
if "%~1"=="--help" goto build_help
if not "%~1"=="--target" goto bad_args
if "%~2"=="" goto bad_args
if not "%~3"=="" goto bad_args
set "ctarget=%~2"
if "%ctarget%"=="all" goto build_all
:build_one
call :ensure_core
if errorlevel 1 goto fail
echo Built %ctarget%: "%cpath%"
exit /b 0
:build_all
set "ctarget=%WINDOWS%"
call :ensure_core
if errorlevel 1 goto fail
echo Built %ctarget%: "%cpath%"
set "ctarget=%LINUX%"
goto build_one
:version
echo BitJS %VERSION%
exit /b 0
:help
echo Usage: bitjs-legacy.cmd [--target linux-x86_64^|windows-x86_64] [-S^|-c] [-O0] [-o OUTPUT] source.bjs
echo Native assembly compiler; GNU as/ld; no Python required.
exit /b 0
:build_help
echo Usage: tools\build.cmd [--target windows-x86_64^|linux-x86_64^|all]
exit /b 0
:bad_args
>&2 echo bitjs: error: invalid arguments; use --help
exit /b 1
:fail
if defined tmp if exist "%tmp%\" rd /s /q "%tmp%"
if defined ctmp if exist "%ctmp%\" rd /s /q "%ctmp%"
>&2 echo bitjs: error: compilation or build failed. Check tool paths, diagnostics and file locks.
exit /b 1

:make_temp
set "attempt=0"
:temp_again
set /a attempt+=1 >nul
if %attempt% gtr 20 exit /b 1
set "made_temp=%temp_parent%bitjs-%RANDOM%-%RANDOM%-%RANDOM%"
md "%made_temp%" 2>nul
if errorlevel 1 goto temp_again
exit /b 0

:ensure_core
if not "%ctarget%"=="%WINDOWS%" if not "%ctarget%"=="%LINUX%" exit /b 1
set "cpath=%ROOT%bin\bitjs-core-windows.exe"
if "%ctarget%"=="%LINUX%" set "cpath=%ROOT%bin\bitjs-core-linux"
if not exist "%ROOT%bin\" md "%ROOT%bin"
if not exist "%ROOT%bin\" exit /b 1
set "temp_parent=%ROOT%bin\"
call :make_temp
if errorlevel 1 exit /b 1
set "ctmp=%made_temp%"
set "assembled=%ctmp%\core.s"
set "emit_target=%ctarget%"
call :emit_header
if errorlevel 1 goto core_failed
for %%F in (src\core.s src\lexer.s src\symbols.s src\statements.s src\expressions.s src\string_methods.s src\binary.s src\arrays.s src\records.s src\generics.s src\modules.s runtime\input_float.s runtime\os.s runtime\heap.s src\memory.s src\storage.s) do (
    type "%ROOT%%%F" >> "%assembled%" || goto core_failed
    >> "%assembled%" echo.
)
call :emit_footer
if errorlevel 1 goto core_failed
rem Include driver and import definition in exact-byte cache comparison.
copy /b "%assembled%"+"%ROOT%runtime\kernel32.def"+"%ROOT%bitjs-legacy.cmd" "%ctmp%\cache.source" >nul
if errorlevel 1 goto core_failed
if "%force%"=="1" goto rebuild_core
if not exist "%cpath%" goto rebuild_core
if not exist "%cpath%.source" goto rebuild_core
fc /b "%ctmp%\cache.source" "%cpath%.source" >nul 2>nul
if not errorlevel 1 goto core_ok
:rebuild_core
set "atarget=%ctarget%"
set "ainput=%assembled%"
set "awork=%ctmp%"
set "amode=executable"
set "aresult=%ctmp%\result"
if "%ctarget%"=="%WINDOWS%" set "aresult=%ctmp%\result.exe"
call :assemble
if errorlevel 1 goto core_failed
move /Y "%aresult%" "%cpath%" >nul
if errorlevel 1 goto core_failed
move /Y "%ctmp%\cache.source" "%cpath%.source" >nul
if errorlevel 1 goto core_failed
:core_ok
rd /s /q "%ctmp%"
set "ctmp="
exit /b 0
:core_failed
rd /s /q "%ctmp%"
set "ctmp="
exit /b 1

:emit_header
if "%emit_target%"=="%WINDOWS%" (
    > "%assembled%" echo .equ WINDOWS,1
) else (
    > "%assembled%" echo .equ WINDOWS,0
)
exit /b %errorlevel%
:emit_footer
>> "%assembled%" echo.
if "%emit_target%"=="%LINUX%" >> "%assembled%" echo .section .note.GNU-stack,"",@progbits
exit /b %errorlevel%

:assemble
set "as_tool=as"
set "ld_tool=ld"
if "%atarget%"=="%LINUX%" goto elf_tools
if defined BITJS_AS set "as_tool=%BITJS_AS%"
if defined BITJS_LD set "ld_tool=%BITJS_LD%"
goto invoke_as
:elf_tools
if defined BITJS_ELF_AS set "as_tool=%BITJS_ELF_AS%"
if defined BITJS_ELF_LD set "ld_tool=%BITJS_ELF_LD%"
:invoke_as
"%as_tool%" --64 -o "%awork%\program.o" "%ainput%"
if errorlevel 1 exit /b 1
if "%atarget%"=="%WINDOWS%" goto link_pe
if "%amode%"=="object" goto object_elf
"%ld_tool%" -m elf_x86_64 -z noexecstack -o "%aresult%" "%awork%\program.o"
exit /b %errorlevel%
:object_elf
set "objdump_tool=objdump"
if defined BITJS_ELF_OBJDUMP set "objdump_tool=%BITJS_ELF_OBJDUMP%"
"%objdump_tool%" -f "%awork%\program.o" > "%awork%\format.txt"
if errorlevel 1 exit /b 1
findstr /c:"file format elf64-x86-64" "%awork%\format.txt" >nul
if errorlevel 1 exit /b 1
move /Y "%awork%\program.o" "%aresult%" >nul
exit /b %errorlevel%
:link_pe
set "imports=%awork%\kernel32-import.a"
if defined BITJS_WINDOWS_IMPORT_LIB goto custom_imports
set "dlltool=dlltool"
if defined BITJS_DLLTOOL set "dlltool=%BITJS_DLLTOOL%"
"%dlltool%" -d "%ROOT%runtime\kernel32.def" -l "%imports%"
if errorlevel 1 exit /b 1
goto invoke_pe
:custom_imports
set "imports=%BITJS_WINDOWS_IMPORT_LIB%"
if not exist "%imports%" exit /b 1
:invoke_pe
"%ld_tool%" -m i386pep --subsystem console --entry _start --dynamicbase --nxcompat --no-insert-timestamp -o "%aresult%" "%awork%\program.o" "%imports%"
exit /b %errorlevel%
