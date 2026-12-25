# verify-bt-cpu-fix.ps1 — 校验 QcomBt7850 v2.1.10.0 蓝牙 CPU 占用修复是否生效
# 背景：v2.1.9.0 修好了 BLE 鼠标卡顿，但让 RX 内核线程在「只要连着 BLE 鼠标」时
#       长期吃掉约半个核（实测 45.6–56.9% 单核、约 130 次唤醒/秒）。
#       根因：2000 ms 活跃窗口被每 7.5–15 ms 的 HID 上报续约约 267 次永不过期，
#       每轮无条件自旋 2 ms + 等待 2 ms；且 hires ON/OFF 抖动时每次同步刷 64 KB 日志。
# 正常：v2.1.10.0 起，连着鼠标空闲时 System 进程应 < 2% 单核。
#
# 用法（平板上，管理员 PowerShell，连上 BLE 鼠标并静置）：
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\verify-bt-cpu-fix.ps1
param(
    [int]$Samples = 12,
    [int]$IntervalSec = 5
)

$ErrorActionPreference = 'Continue'

$cores = (Get-CimInstance Win32_ComputerSystem).NumberOfLogicalProcessors
if (-not $cores -or $cores -lt 1) { $cores = 8 }

Write-Host '=== QcomBt7850 蓝牙 CPU 修复校验 ==='
Write-Host ("逻辑处理器 : {0}" -f $cores)
Write-Host ("采样       : {0} 次 × {1} 秒" -f $Samples, $IntervalSec)
Write-Host '请保持 BLE 鼠标已连接并静置，不要移动鼠标。'
Write-Host ''

# --- 1. 已安装的驱动版本 ---
$drv = Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue |
    Where-Object { ($_.InfName -like '*qcombt*') -or ($_.DeviceName -like '*WCN7850*Bluetooth*') } |
    Select-Object -First 1
if ($drv) {
    $verOk = ($drv.DriverVersion -eq '2.1.10.0')
    $tag = if ($verOk) { '[ OK ]' } else { '[FAIL]' }
    Write-Host ("{0} 驱动版本 {1}（期望 2.1.10.0）  {2}" -f $tag, $drv.DriverVersion, $drv.InfName)
    if (-not $verOk) {
        Write-Host '       判断：仍是旧版；请先用 pnputil 安装 v2.1.10.0 并重启。' -ForegroundColor Yellow
    }
} else {
    Write-Host '[FAIL] 未找到 QcomBt7850 / WCN7850 蓝牙驱动条目' -ForegroundColor Red
}

# --- 2. 磁盘上的驱动文件 ---
$sys = Join-Path $env:SystemRoot 'System32\drivers\QcomBt7850.sys'
if (Test-Path -LiteralPath $sys) {
    $item = Get-Item -LiteralPath $sys
    Write-Host ("[INFO] QcomBt7850.sys {0:N0} B  修改于 {1}" -f $item.Length, $item.LastWriteTime)
} else {
    Write-Host '[FAIL] C:\Windows\System32\drivers\QcomBt7850.sys 不存在' -ForegroundColor Red
}
Write-Host ''

# --- 3. System 进程 CPU（换算成单核占比，与排查报告同口径）---
$vals = @()
for ($i = 1; $i -le $Samples; $i++) {
    $s = (Get-Counter '\Process(System)\% Processor Time' -ErrorAction SilentlyContinue).CounterSamples |
        Select-Object -First 1
    if ($s) {
        $perCore = [math]::Round($s.CookedValue / $cores, 2)
        $vals += $perCore
        Write-Host ("  采样 {0,2}/{1}：原始={2,7:N2}%  单核={3,6:N2}%" -f $i, $Samples, $s.CookedValue, $perCore)
    }
    if ($i -lt $Samples) { Start-Sleep -Seconds $IntervalSec }
}

Write-Host ''
$cpuFail = $true
if ($vals.Count -gt 0) {
    $avg = [math]::Round(($vals | Measure-Object -Average).Average, 2)
    $max = [math]::Round(($vals | Measure-Object -Maximum).Maximum, 2)
    Write-Host ("单核占比：平均={0}%  最大={1}%（目标 < 2%）" -f $avg, $max)
    if ($max -lt 2) {
        Write-Host '[ OK ] CPU 占用达标' -ForegroundColor Green
        $cpuFail = $false
    } elseif ($max -lt 10) {
        Write-Host '[警告] 低于 10% 但未达 2%；请回传驱动日志复核' -ForegroundColor Yellow
    } else {
        Write-Host '[FAIL] 仍然偏高，修复可能未生效' -ForegroundColor Red
    }
} else {
    Write-Host '[FAIL] 未采集到计数器样本' -ForegroundColor Red
}

# --- 4. 驱动日志佐证 ---
Write-Host ''
Write-Host '--- C:\Users\Public\winsheng_bt.log ---'
$log = 'C:\Users\Public\winsheng_bt.log'
if (Test-Path -LiteralPath $log) {
    $txt  = Get-Content -LiteralPath $log -ErrorAction SilentlyContinue
    $tune = @($txt | Select-String -SimpleMatch '[TUNE]')
    $on   = @($txt | Select-String -SimpleMatch 'hires ON')
    $off  = @($txt | Select-String -SimpleMatch 'hires OFF')
    $ban  = @($txt | Select-String -SimpleMatch 'v2.1.10.0')
    Write-Host ("[INFO] [TUNE] 行数 = {0}（期望 ≥ 1）" -f $tune.Count)
    if ($tune.Count -gt 0) { Write-Host ("       末行：{0}" -f $tune[-1].Line.Trim()) }
    Write-Host ("[INFO] hires ON = {0} 行，hires OFF = {1} 行" -f $on.Count, $off.Count)
    Write-Host '       少量正常；成对反复刷屏是旧版缺陷'
    if ($ban.Count -gt 0) {
        Write-Host '[ OK ] 日志含 v2.1.10.0 版本横幅'
    } else {
        Write-Host '[警告] 日志未见 v2.1.10.0 横幅' -ForegroundColor Yellow
    }
} else {
    Write-Host '[INFO] 日志尚未生成'
}

Write-Host ''
Write-Host '另请确认鼠标移动依旧顺滑（v2.1.9.0 消除的卡顿不应回退）。'
if ($cpuFail) { exit 1 } else { exit 0 }
