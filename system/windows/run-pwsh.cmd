@echo off
setlocal
rem The WinGet MSI can update Path after the current mise process started.
set "pwsh=pwsh.exe"
if exist "%ProgramFiles%\PowerShell\7\pwsh.exe" set "pwsh=%ProgramFiles%\PowerShell\7\pwsh.exe"
if exist "%ProgramW6432%\PowerShell\7\pwsh.exe" set "pwsh=%ProgramW6432%\PowerShell\7\pwsh.exe"
"%pwsh%" -NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "%~dp0%~1"
exit /b %errorlevel%
