@echo off
setlocal
title PowerShell 7

rem Start in the user's home folder so the real prompt reads PS C:\Users\<name>>
cd /d "%USERPROFILE%" 2>nul
if errorlevel 1 cd /d "%~dp0"

set "SCRIPT=%~dp0HorrorPing.ps1"
if not exist "%SCRIPT%" (
    echo.
    echo HorrorPing.ps1 was not found next to this .bat file.
    echo Keep HorrorPing.ps1 and Start-HorrorPing.bat in the same folder.
    echo.
    pause
    exit /b 1
)

set "PWSH="
for /f "delims=" %%I in ('where pwsh.exe 2^>nul') do if not defined PWSH set "PWSH=%%I"
if not defined PWSH if exist "%ProgramFiles%\PowerShell\7\pwsh.exe" set "PWSH=%ProgramFiles%\PowerShell\7\pwsh.exe"
if not defined PWSH (
    echo.
    echo PowerShell 7 was not found. Please install PowerShell 7 first.
    echo https://aka.ms/powershell
    echo.
    pause
    exit /b 1
)

echo.
echo Starting PowerShell 7...
echo When the clean prompt appears, type: ping 203.0.113.7
echo.
"%PWSH%" -NoLogo -NoExit -ExecutionPolicy Bypass -File "%SCRIPT%" -Arm %*

endlocal
