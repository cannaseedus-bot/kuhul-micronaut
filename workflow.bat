@echo off
pwsh -NoProfile -File "%~dp0workflow.ps1" %*
exit /b %errorlevel%
