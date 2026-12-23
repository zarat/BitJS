@echo off
rem The root driver owns the native build path.
"%~dp0..\bitjs-legacy.cmd" --build-core %*
