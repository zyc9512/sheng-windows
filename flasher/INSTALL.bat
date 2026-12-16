@echo off
chcp 936 >nul
setlocal EnableExtensions
title sheng 开机菜单一键刷入
cd /d "%~dp0"

where fastboot >nul 2>&1
if errorlevel 1 (
    if exist "%~dp0tools\fastboot.exe" (
        set "PATH=%~dp0tools;%PATH%"
    ) else (
        echo [警告] 未找到 fastboot，且 tools\fastboot.exe 不存在。
        echo.
    )
)

powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-boot.ps1"
set "RC=%ERRORLEVEL%"
echo.
pause
exit /b %RC%
