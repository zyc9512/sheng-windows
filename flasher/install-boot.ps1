# install-boot.ps1 - 一键刷入开机菜单（仅引导刷写，不含 Windows 安装）
#   1) 官方 Sharky 原生菜单（单槽 dualboot）
#   2) 多系统 kShimC 菜单（Android/Windows，Windows 项直接进系统）
#   3) kShimC-3OS 三系统菜单（Android/macOS/Windows，仅 16GB；默认=上次启动）
param([string]$Root = '')

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($Root)) { $Root = $PSScriptRoot }
$Root = $Root.TrimEnd('\')
$PayloadRoot = Join-Path $Root 'payloads'

function Say($m) { Write-Host $m }
function Warn($m) { Write-Host $m -ForegroundColor Yellow }
function Err($m) { Write-Host $m -ForegroundColor Red }

function Get-Fastboot {
    $c = Get-Command fastboot -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    foreach ($p in @("$Root\tools\fastboot.exe", "$Root\..\tools\platform-tools\fastboot.exe")) {
        if (Test-Path -LiteralPath $p) { return (Resolve-Path $p).Path }
    }
    return $null
}

function Get-Device {
    $out = & $script:Fb devices 2>&1
    $line = $out | Where-Object { $_ -match '\s+fastboot\s*$' } | Select-Object -First 1
    if ($line) { return ($line -split '\s+')[0] }
    return $null
}

function Get-Slot {
    $out = & $script:Fb getvar current-slot 2>&1
    if (($out | Out-String) -match 'current-slot:\s*(\w)') { return $Matches[1] }
    return '?'
}

function Sha($p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLower() }

function Get-Expected($relPath) {
    $sums = Join-Path $PayloadRoot 'SHA256SUMS.txt'
    if (-not (Test-Path -LiteralPath $sums)) { return $null }
    $key = $relPath -replace '\\', '/'
    foreach ($l in Get-Content -LiteralPath $sums -Encoding UTF8) {
        if ($l -match '^\s*([0-9a-fA-F]{64})\s+\*?(.+?)\s*$') {
            if (($Matches[2].Trim() -replace '\\', '/') -eq $key) { return $Matches[1].ToLower() }
        }
    }
    return $null
}

function Confirm($what) {
    Say ''
    Warn "即将执行：$what"
    return ((Read-Host '输入 YES 继续') -eq 'YES')
}

function Backup($slot) {
    if (-not (Get-Device)) { return }
    $dst = Join-Path $Root ("boot_{0}.backup.img" -f $slot)
    Say "尝试备份 boot_$slot -> $dst"
    $tmp = "$dst.part"
    & $script:Fb fetch "boot_$slot" "$tmp" 2>&1 | ForEach-Object { Say "  $_" }
    if ((Test-Path -LiteralPath $tmp) -and ((Get-Item $tmp).Length -gt 1024)) {
        Move-Item -LiteralPath $tmp -Destination $dst -Force
        Say ("[OK] 已备份 {0:N0} B  sha256 {1}" -f (Get-Item $dst).Length, (Sha $dst))
    } else {
        Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
        Warn '当前 fastboot 不支持 fetch；请自行保留原 boot 镜像作为备份。'
    }
}

function Pick-Ram {
    Say ''
    Say '请选择平板内存版本：'
    Say '  1) 8GB'
    Say '  2) 12GB'
    Say '  3) 16GB'
    $c = Read-Host '请输入 [1/2/3]（默认 3）'
    switch ($c) {
        '1' { return '8gb' }
        '2' { return '12gb' }
        default { return '16gb' }
    }
}

function FlashFile($relPath, $slot) {
    $path = $relPath
    if (-not (Test-Path -LiteralPath $path)) { $path = Join-Path $PayloadRoot $relPath }
    if (-not (Test-Path -LiteralPath $path)) { Err "payload 不存在：$relPath"; return }
    $name = Split-Path -Leaf $path
    $hash = Sha $path
    $expect = $null
    if ($path.StartsWith($PayloadRoot, [System.StringComparison]::OrdinalIgnoreCase)) {
        $expect = Get-Expected $path.Substring($PayloadRoot.Length + 1)
    }
    Say ''
    Say "文件   : $relPath"
    Say ("大小   : {0:N0} B" -f (Get-Item -LiteralPath $path).Length)
    Say "sha256 : $hash"
    if ($expect) {
        if ($hash -eq $expect) { Say '[OK] 校验与 SHA256SUMS 一致' }
        else { Err "校验失败（期望 $expect），已中止"; return }
    } else {
        Warn 'SHA256SUMS 中无此文件记录，跳过校验'
    }
    if (-not (Get-Device)) { Err '未检测到 fastboot 设备（平板进 fastboot 后重试）'; return }
    if (-not (Confirm "把 $name 刷入 boot_$slot（覆盖当前引导）")) { Say '已取消'; return }
    Backup $slot
    & $script:Fb flash "boot_$slot" "$path" 2>&1 | ForEach-Object { Say "  $_" }
    if ($LASTEXITCODE -ne 0) { Err "刷入失败（exit $LASTEXITCODE）"; return }
    Say '[OK] 刷入完成'
    if ((Read-Host '现在重启平板？[y/N]') -match '^(y|yes)$') { & $script:Fb reboot 2>&1 | Out-Null }
}

function Show-Status {
    Say ''
    Say '=== 设备状态 ==='
    $dev = Get-Device
    if (-not $dev) { Err '未检测到 fastboot 设备'; return }
    Say "序列号 : $dev"
    Say ("当前槽 : " + (Get-Slot))
    foreach ($s in 'a', 'b') {
        $o = & $script:Fb getvar "partition-size:boot_$s" 2>&1
        Say ("boot_$s : " + (($o | Out-String).Trim()))
    }
    Say ''
    Say '=== payload ==='
    Get-ChildItem $PayloadRoot -Recurse -Filter '*.img' |
        Where-Object { $_.Length -gt 1MB } |
        ForEach-Object {
            $rel = $_.FullName.Substring($PayloadRoot.Length + 1)
            Say ("{0,-44} {1,12:N0} B  {2}" -f $rel, $_.Length, (Sha $_.FullName))
        }
    Say ''
    Say '=== 本地备份 ==='
    Get-ChildItem $Root -Filter 'boot_*.backup.img' -ErrorAction SilentlyContinue |
        ForEach-Object { Say ("{0,-34} {1,12:N0} B" -f $_.Name, $_.Length) }
}

function Show-Menu {
    Say ''
    Say '=========================================================='
    Say '  sheng 开机菜单一键刷入'
    Say '=========================================================='
    Say '  1) 官方 Sharky 原生菜单（Windows / HyperOS / FASTBOOT）'
    Say '  2) 多系统 kShimC 菜单（Android / Windows）'
    Say '  3) kShimC-3OS 三系统菜单（Android / macOS / Windows，仅 16GB）'
    Say '  4) 查看设备与 payload 状态'
    Say '  5) 备份 boot_a / boot_b'
    Say '  6) 恢复本地备份'
    Say '  0) 退出'
    Say ''
}

# --- main ---
$script:Fb = Get-Fastboot
if (-not $script:Fb) {
    Err '未找到 fastboot。请把 fastboot.exe 放到本目录 tools\ 下，或安装 Android platform-tools。'
    exit 1
}

while ($true) {
    Show-Menu
    switch (Read-Host '请选择') {
        '1' { $ram = Pick-Ram; FlashFile "$ram\boot_sharky_dualboot_$ram.img" 'a' }
        '2' { $ram = Pick-Ram; FlashFile "$ram\boot_kshimc_v1.7.4_$ram.img" 'a' }
        '3' { Say ''; Say 'kShimC-3OS 三系统菜单（Android / macOS / Windows）：仅支持 16GB 机型。'; FlashFile '16gb\boot_kshimc_3os_16gb.img' 'a' }
        '4' { Show-Status }
        '5' { Backup 'a'; Backup 'b' }
        '6' {
            $files = @(Get-ChildItem $Root -Filter 'boot_*.backup.img' -ErrorAction SilentlyContinue)
            if (-not $files) { Warn '没有本地备份'; break }
            for ($i = 0; $i -lt $files.Count; $i++) { Say ("  {0}) {1}  {2:N0} B" -f ($i + 1), $files[$i].Name, $files[$i].Length) }
            $idx = 0
            if (-not [int]::TryParse((Read-Host '选择编号'), [ref]$idx) -or $idx -lt 1 -or $idx -gt $files.Count) { Warn '无效选择'; break }
            $slot = Read-Host '刷到哪个槽？[a/b]（默认 a）'
            if ($slot -notmatch '^[ab]$') { $slot = 'a' }
            FlashFile $files[$idx - 1].FullName $slot
        }
        '0' { return }
        default { Warn '无效选择' }
    }
}
