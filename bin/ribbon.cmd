@echo off
set "cmd_status=0"
if defined STARSHIP_CMD_STATUS set "cmd_status=%STARSHIP_CMD_STATUS%"

if "%1"=="git_ok" goto :check_git_ok
if "%1"=="git_err" goto :check_git_err
if "%1"=="dir_ok" goto :check_dir_ok
if "%1"=="dir_err" goto :check_dir_err
if "%1"=="status" goto :check_status
exit /b 2

:check_git_ok
if not "%cmd_status%"=="0" exit /b 1
git rev-parse --is-inside-work-tree >nul 2>nul
if errorlevel 1 exit /b 1
exit /b 0

:check_git_err
if "%cmd_status%"=="0" exit /b 1
git rev-parse --is-inside-work-tree >nul 2>nul
if errorlevel 1 exit /b 1
exit /b 0

:check_dir_ok
if not "%cmd_status%"=="0" exit /b 1
git rev-parse --is-inside-work-tree >nul 2>nul
if errorlevel 1 exit /b 0
exit /b 1

:check_dir_err
if "%cmd_status%"=="0" exit /b 1
git rev-parse --is-inside-work-tree >nul 2>nul
if errorlevel 1 exit /b 0
exit /b 1

:check_status
<nul set /p "=%cmd_status%"
exit /b 0
