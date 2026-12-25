@echo off
setlocal EnableExtensions EnableDelayedExpansion
title WinSheng BT Offline Inject - QcomBt7850 v2.1.10.0

rem ============================================================================
rem  Minimal NON-DESTRUCTIVE offline driver injection, per
rem  zyc9512/sheng-windows docs/08-driver-update.md section B.
rem
rem  HARD RULES learned from that repo (docs/07 + installer/README.md):
rem   * WinPE has NO findstr.exe  -> NEVER call findstr (9009 -> reboot loop).
rem   * Chinese WinPE localizes diskpart output -> NEVER parse diskpart text.
rem   * DISM ScratchDir/LogPath must live OUTSIDE the WinPE RAM disk.
rem   * Do not call wpeinit.
rem
rem  This script ONLY adds one driver to the existing Windows install.
rem  It NEVER formats, repartitions, erases, touches ESP/BCD/boot, or runs bcdboot.
rem ============================================================================

set "SRC=%~d0"
set "LOG=%SRC%\bt_inject.log"
set "RES=%SRC%\bt_inject.result"
set "PAYLOAD=%SRC%\WinSheng\drivers\QcomBt7850"
set "TARGET="
set "RESULT=FAILED"
set "PHASE=locate"

> "%LOG%" echo === WinSheng BT Offline Inject v2.1.10.0 ===
>>"%LOG%" echo SRC=%SRC%
echo === WinSheng BT Offline Inject (v2.1.10.0) ===
echo Media=%SRC%

if not exist "%PAYLOAD%\QcomBt7850.inf" (
    echo [ERROR] Payload INF missing.
    >>"%LOG%" echo [ERROR] payload INF missing
    goto :finish
)

rem --- Locate the installed Windows volume by file identity (no text parsing) ---
set "PHASE=locate"
for %%D in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do call :check_target %%D:

if not defined TARGET (
    echo [ERROR] No installed Windows volume found.
    >>"%LOG%" echo [ERROR] windows volume not found
    goto :finish
)
if "%TARGET%"=="AMBIGUOUS" (
    echo [ERROR] Multiple Windows volumes - refusing to guess.
    >>"%LOG%" echo [ERROR] ambiguous windows volumes
    goto :finish
)
echo [OK] Windows volume = %TARGET%
>>"%LOG%" echo windows_volume=%TARGET%

rem --- Scratch MUST be on real disk, not the WinPE RAM drive (docs/07 hotfix3) ---
set "SCRATCH=%TARGET%\WinSheng\PeScratch"
if not exist "%SCRATCH%\" mkdir "%SCRATCH%"

set "PHASE=before"
echo [1/3] Recording current driver list...
dism /English /Image:%TARGET%\ /ScratchDir:"%SCRATCH%" /LogPath:"%SRC%\bt_dism.log" /Get-Drivers /Format:Table > "%SRC%\bt_before.txt" 2>&1
>>"%LOG%" echo before_list_rc=%ERRORLEVEL%

set "PHASE=inject"
echo [2/3] Injecting QcomBt7850 v2.1.10.0 (no format, no boot changes)...
dism /English /Image:%TARGET%\ /ScratchDir:"%SCRATCH%" /LogPath:"%SRC%\bt_dism.log" /Add-Driver /Driver:"%PAYLOAD%\QcomBt7850.inf" /ForceUnsigned >>"%LOG%" 2>&1
set "IRC=%ERRORLEVEL%"
>>"%LOG%" echo add_driver_rc=%IRC%
if not "%IRC%"=="0" (
    echo [ERROR] DISM /Add-Driver failed rc=%IRC% - see bt_dism.log
    goto :finish
)
echo [OK] Driver injected.

set "PHASE=verify"
echo [3/3] Verifying offline DriverStore...
dism /English /Image:%TARGET%\ /ScratchDir:"%SCRATCH%" /LogPath:"%SRC%\bt_dism.log" /Get-Drivers /Format:Table > "%SRC%\bt_after.txt" 2>&1
>>"%LOG%" echo after_list_rc=%ERRORLEVEL%

rem --- Pure-cmd scan for the driver row; NO findstr (absent in WinPE) ---
set "FOUND=0"
for /f "usebackq tokens=* delims=" %%L in ("%SRC%\bt_after.txt") do (
    set "LINE=%%L"
    if /i not "!LINE:qcombt7850=!"=="!LINE!" (
        set "FOUND=1"
        >>"%LOG%" echo MATCH: !LINE!
        echo   !LINE!
    )
)
>>"%LOG%" echo driver_row_found=%FOUND%
if "%FOUND%"=="0" (
    echo [WARN] Driver row not located in the listing; check bt_after.txt.
)

set "RESULT=OK"
set "PHASE=complete"

:finish
>>"%LOG%" echo RESULT=%RESULT% PHASE=%PHASE%
echo.
echo ========================================================================
echo RESULT=%RESULT% PHASE=%PHASE%
> "%RES%" echo RESULT=%RESULT% PHASE=%PHASE%
if "%RESULT%"=="OK" (
    echo  Bluetooth driver updated. Nothing was formatted.
) else (
    echo  FAILED at %PHASE%. Logs kept on the media. Nothing was formatted.
)
echo  Rebooting in 10s...
echo ========================================================================
ping -n 11 127.0.0.1 >nul
wpeutil reboot
exit /b

:check_target
if /i "%~1"=="%SRC%" exit /b
if not exist "%~1\Windows\System32\config\SYSTEM" exit /b
if not exist "%~1\Windows\System32\config\SOFTWARE" exit /b
if not exist "%~1\Windows\System32\winload.efi" exit /b
if defined TARGET (
    set "TARGET=AMBIGUOUS"
) else (
    set "TARGET=%~1"
)
exit /b
