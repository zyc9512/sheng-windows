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
    $c = Get-Command fastboot.exe -CommandType Application -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    foreach ($p in @("$Root\tools\fastboot.exe", "$Root\..\tools\platform-tools\fastboot.exe")) {
        if (Test-Path -LiteralPath $p) { return (Resolve-Path $p).Path }
    }
    return $null
}

function Invoke-Fb([string[]]$Arguments) {
    # Windows PowerShell 5.1 wraps native stderr (including OKAY) as ErrorRecord.
    $ErrorActionPreference = 'Continue'
    $lines = @(& $script:Fb @Arguments 2>&1)
    $ok = $?
    $code = $LASTEXITCODE
    $text = ($lines | ForEach-Object { $_.ToString() }) -join "`n"
    $failed = $text -match '(?im)^\s*(FAILED\b|fastboot(?:\.exe)?:\s*error:)'
    return [pscustomobject]@{ Ok = ($ok -and $code -eq 0 -and -not $failed); Code = $code; Text = $text }
}

function Get-Device {
    $result = Invoke-Fb @('devices')
    if (-not $result.Ok) { Err $result.Text; return $null }
    $devices = @($result.Text -split "`n" | Where-Object { $_ -match '^\S+\s+fastboot\s*$' })
    if ($devices.Count -gt 1) { Err '请只连接一台 fastboot 设备。'; return $null }
    if ($devices.Count -eq 1) { return ($devices[0] -split '\s+')[0] }
    return $null
}

function Get-Slot($dev) {
    $result = Invoke-Fb @('-s', $dev, 'getvar', 'current-slot')
    if ($result.Ok -and $result.Text -match 'current-slot:\s*([ab])\b') { return $Matches[1] }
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

function Backup($slot, $dev) {
    $dst = Join-Path $Root ("boot_{0}.backup.img" -f $slot)
    if (Test-Path -LiteralPath $dst) {
        $dst = Join-Path $Root ("boot_{0}_{1}.backup.img" -f $slot, (Get-Date -Format 'yyyyMMdd-HHmmss-fff'))
    }
    Say "尝试备份 boot_$slot -> $dst"
    $tmp = "$dst.$([guid]::NewGuid()).part"
    try {
        $result = Invoke-Fb @('-s', $dev, 'fetch', "boot_$slot", $tmp)
        if (-not $result.Ok) {
            if ($result.Text -match 'Device does not support fetch command') {
                Warn "此设备不支持 fastboot fetch，未备份 boot_$slot。"
                return 'unsupported'
            }
            Err "备份失败（exit $($result.Code)）：$($result.Text)"
            return 'failed'
        }
        $size = Invoke-Fb @('-s', $dev, 'getvar', "partition-size:boot_$slot")
        if (-not $size.Ok -or $size.Text -notmatch "partition-size:boot_${slot}:\s*0x([0-9a-f]+)\b") {
            Err '无法核实分区大小，备份未通过验证。'; return 'failed'
        }
        $expected = [Convert]::ToInt64($Matches[1], 16)
        if ($expected -le 0 -or -not (Test-Path -LiteralPath $tmp -PathType Leaf) -or (Get-Item -LiteralPath $tmp).Length -ne $expected) {
            Err '备份不完整，未保存。'; return 'failed'
        }
        $digest = Sha $tmp
        Move-Item -LiteralPath $tmp -Destination $dst
        Say ("[OK] 已备份 {0:N0} B  sha256 {1}" -f $expected, $digest)
        return 'saved'
    } finally {
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue }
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
    $restore = [IO.Path]::IsPathRooted($relPath)
    $path = if ($restore) { $relPath } else { Join-Path $PayloadRoot $relPath }
    if (-not (Test-Path -LiteralPath $path)) { Err "payload 不存在：$relPath"; return }
    $name = Split-Path -Leaf $path
    $hash = Sha $path
    $expect = $null
    if (-not $restore) { $expect = Get-Expected $relPath }
    Say ''
    Say "文件   : $relPath"
    Say ("大小   : {0:N0} B" -f (Get-Item -LiteralPath $path).Length)
    Say "sha256 : $hash"
    if ($expect) {
        if ($hash -eq $expect) { Say '[OK] 校验与 SHA256SUMS 一致' }
        else { Err "校验失败（期望 $expect），已中止"; return }
    } elseif ($restore) {
        Warn '本地备份不在发布清单中，请自行核对来源和 SHA-256。'
    } else {
        Err '缺少镜像校验记录，已中止'; return
    }
    $dev = Get-Device
    if (-not $dev) { Err '未找到唯一的 fastboot 设备'; return }
    $product = Invoke-Fb @('-s', $dev, 'getvar', 'product')
    if (-not $product.Ok -or $product.Text -notmatch '(?im)^\s*(?:\(bootloader\)\s*)?product:\s*sheng\s*$') {
        Err '未能确认目标设备为 sheng，已中止'; return
    }
    if (-not (Confirm "把 $name 刷入设备 $dev 的 boot_$slot（覆盖当前引导）")) { Say '已取消'; return }
    $state = Backup $slot $dev
    if ($state -eq 'unsupported') {
        Warn "没有生成本次备份。只有已另存可恢复的原 boot_$slot 镜像，才可继续覆盖。"
        Warn '确认已有独立备份并继续刷入，请输入 SKIP；直接回车取消。'
        if ((Read-Host '请选择') -cne 'SKIP') {
            Say '已取消，未刷入'; return
        }
    } elseif ($state -ne 'saved') { Err '备份失败，未刷入'; return }
    if ((Get-Device) -ne $dev) { Err '设备连接已变化，未刷入'; return }
    if ((Sha $path) -ne $hash) { Err '待刷文件已变化，未刷入'; return }
    $result = Invoke-Fb @('-s', $dev, 'flash', "boot_$slot", $path)
    Say $result.Text
    if (-not $result.Ok) { Err "刷入失败（exit $($result.Code)）"; return }
    Say '[OK] 刷入完成'
    if ((Read-Host '现在重启平板？[y/N]') -match '^(y|yes)$') {
        $result = Invoke-Fb @('-s', $dev, 'reboot')
        if (-not $result.Ok) { Err "重启失败：$($result.Text)" }
    }
}

function Show-Status {
    Say ''
    Say '=== 设备状态 ==='
    $dev = Get-Device
    if (-not $dev) { Err '未检测到 fastboot 设备'; return }
    Say "序列号 : $dev"
    Say ("当前槽 : " + (Get-Slot $dev))
    foreach ($s in 'a', 'b') {
        $o = Invoke-Fb @('-s', $dev, 'getvar', "partition-size:boot_$s")
        Say ("boot_$s : " + $o.Text)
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
    $choice = Read-Host '请选择'
    if ($null -eq $choice) { return }
    switch ($choice) {
        '1' { $ram = Pick-Ram; FlashFile "$ram\boot_sharky_dualboot_$ram.img" 'a' }
        '2' { $ram = Pick-Ram; FlashFile "$ram\boot_kshimc_v1.7.4_$ram.img" 'a' }
        '3' { Say ''; Say 'kShimC-3OS 三系统菜单（Android / macOS / Windows）：仅支持 16GB 机型。'; FlashFile '16gb\boot_kshimc_3os_16gb.img' 'a' }
        '4' { Show-Status }
        '5' {
            $dev = Get-Device
            if (-not $dev) { Err '未找到唯一的 fastboot 设备'; break }
            if ((Backup 'a' $dev) -eq 'saved') { [void](Backup 'b' $dev) }
        }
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
