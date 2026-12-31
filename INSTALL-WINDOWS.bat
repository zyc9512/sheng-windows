@echo off
chcp 936 >nul
setlocal EnableExtensions
title WinSheng 官方 Windows 安装/更新器（汉化）
cd /d "%~dp0"

set "PATH=%~dp0tools;%~dp0tools\python;%PATH%"

net session >nul 2>&1
if errorlevel 1 (
    echo [提示] 安装器需要管理员权限，正在请求 UAC 授权...
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b 0
)

set "PACK=%~dp0installer-pack"
if not exist "%PACK%\installer\install.bat" (
    echo [错误] 找不到 installer-pack\installer\install.bat
    echo        请确认整个压缩包已完整解压。
    pause
    exit /b 1
)

echo ==========================================================
echo   WinSheng 官方 Windows 安装/更新器（汉化）
echo   上游基线：v1.0.3
echo ==========================================================
echo.

set "ACTIONARGS="
set "MODEARGS="
set "RAMARGS="
set "FLASHARGS="

echo 选择操作：
echo   1^) 全新安装 Windows 11
echo   2^) 更新全部驱动 + UEFI（保留 Windows 与个人数据）
set /p "OP=请输入 [1/2]（默认 1）: "
if "%OP%"=="2" set "ACTIONARGS=--action update-drivers"
if not "%OP%"=="2" set "ACTIONARGS=--action install"

echo.
if "%OP%"=="2" (echo 选择现有 Windows 分区布局：) else (echo 选择安装模式：)
echo   1^) 双系统  ^(保留安卓，缩小 userdata 给 Windows^)
echo   2^) 单系统 ^(整盘 Windows 11 装在 userdata^)
set /p "MODE=请输入 [1/2]（默认 1）: "
if "%MODE%"=="2" set "MODEARGS=--mode single"
if not "%MODE%"=="2" set "MODEARGS=--mode dual"

echo.
echo 选择平板内存版本：
echo   1^) 8GB    2^) 12GB    3^) 16GB
set /p "RAMC=请输入 [1/2/3]（默认 3）: "
set "RAMDIR=16gb"
set "RAMARGS=--ram 16"
if "%RAMC%"=="1" set "RAMDIR=8gb"
if "%RAMC%"=="1" set "RAMARGS=--ram 8"
if "%RAMC%"=="2" set "RAMDIR=12gb"
if "%RAMC%"=="2" set "RAMARGS=--ram 12"

echo.
echo 选择引导菜单方案：
echo   1^) 官方 Sharky 原生菜单（Windows / HyperOS / FASTBOOT）
echo   2^) 多系统 kShimC 菜单（Android / Windows，Windows 项直接进系统）
set /p "BOOT=请输入 [1/2]（默认 1）: "
if not "%BOOT%"=="2" goto :official
goto :flash_kshimc

:official
set "FLASHARGS=--flash-uefi dualboot"
goto :run_install

:flash_kshimc
set "IMG=%~dp0payloads\%RAMDIR%\boot_kshimc_v1.7.4_%RAMDIR%.img"
if not exist "%IMG%" (
    echo [错误] 缺少 kShimC 镜像：%IMG%
    pause
    exit /b 1
)
echo.
echo 即将把 kShimC 菜单刷入 boot_a：
echo    %IMG%
set /p "OK=输入 YES 继续: "
if /i not "%OK%"=="YES" (
    echo 已取消。
    pause
    exit /b 1
)
fastboot devices 2>&1 | findstr /i /c:"fastboot" >nul
if errorlevel 1 (
    echo [错误] 未检测到 fastboot 设备，请让平板进入 fastboot（关机 - 音量减 + 电源）后重试。
    pause
    exit /b 1
)
fastboot flash boot_a "%IMG%"
if errorlevel 1 (
    echo [错误] kShimC 镜像刷入失败。
    pause
    exit /b 1
)
echo [OK] kShimC 已刷入 boot_a；安装器将使用 --flash-uefi no，不覆盖引导。
set "FLASHARGS=--flash-uefi no"

:run_install
call "%PACK%\installer\install.bat" --release-dir "%PACK%" %ACTIONARGS% %MODEARGS% %RAMARGS% %FLASHARGS% %*
set "RC=%ERRORLEVEL%"
echo.
if "%RC%"=="0" (echo [完成] 安装/更新流程结束) else (echo [失败] 退出码 %RC%)
pause
exit /b %RC%
