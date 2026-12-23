@echo off
rem Optional development benchmark only.
python "%~dp0run.py" %*
exit /b %errorlevel%
