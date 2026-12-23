@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "ROOT=%~dp0..\"
set "tmp=%TEMP%\bitjs-smoke-%RANDOM%-%RANDOM%-%RANDOM%"
md "%tmp%" 2>nul
if errorlevel 1 exit /b 1
call "%ROOT%tools\build.cmd" --target windows-x86_64
if errorlevel 1 goto failed
call "%ROOT%bitjs-legacy.cmd" "%ROOT%tests\smoke.bjs" -o "%tmp%\smoke.exe"
if errorlevel 1 goto failed
"%tmp%\smoke.exe" < "%ROOT%tests\smoke-input.txt" > "%tmp%\output.txt"
if errorlevel 1 goto failed
fc /b "%ROOT%tests\smoke-expected.txt" "%tmp%\output.txt" >nul
if errorlevel 1 goto failed
rd /s /q "%tmp%"
echo PASS: native Windows smoke test (no Python)
exit /b 0
:failed
rd /s /q "%tmp%"
>&2 echo FAIL: native Windows smoke test
exit /b 1
