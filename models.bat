@echo off
pwsh -NoProfile -File "%~dp0models.ps1" %*
exit /b %errorlevel%
