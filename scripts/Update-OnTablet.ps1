# Update-OnTablet.ps1 - Direct On-Tablet In-Windows Updater for Xiaomi Pad 6S Pro (sheng, SM8550)
# Updates all signed ARM64 drivers, 64/32-bit UMDs, firmware, WinShengGptGuard, WinSheng tools
# (including ShengSurfaceMode tray helper), WinShengInit settings (USB3/Wi-Fi/SanPolicy=1),
# and optionally UEFI / Dualboot directly on the tablet without a PC, USB cable, or Fastboot.
param(
    [string]$PackageRoot = '',
    [switch]$UpdateUefi,
    [switch]$SkipUefi,
    [switch]$SingleBoot,
    [ValidateSet('', '8', '12', '16')]
    [string]$Ram = '',
    [switch]$NoReboot,
    [switch]$NonInteractive,
    [Alias('Lang')]
    [ValidateSet('zh', 'en')]
    [string]$Language,
    [switch]$ShowHelp
)

$ErrorActionPreference = 'Stop'

# Keep redirected Chinese output readable on Windows PowerShell 5.1.
if ([Console]::IsOutputRedirected) {
    [Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
}

function Get-UiText([string]$English, [string]$Chinese) {
    if ($Language -eq 'zh') { return $Chinese }
    return $English
}

if (-not $Language -and $NonInteractive) { $Language = 'en' }
while (-not $Language) {
    Write-Host "选择语言 / Select language"
    Write-Host "  1. 简体中文"
    Write-Host "  2. English"
    Write-Host "  Q. 退出 / Quit"
    $selection = Read-Host '[1/2/Q]'
    if ($null -eq $selection) { exit 1 }
    switch ($selection.Trim()) {
        '1' { $Language = 'zh' }
        '2' { $Language = 'en' }
        'Q' { exit 0 }
    }
}

if ($ShowHelp) {
    Write-Host 'Update-OnTablet.bat [-Language zh|en] [-SkipUefi | -UpdateUefi] [-Ram 8|12|16] [-NoReboot] [-NonInteractive]'
    Write-Host (Get-UiText 'Update on the tablet only. Firmware is optional. A successful update restarts Windows unless you use -NoReboot.' '仅在平板本机运行。默认不更新 UEFI。成功后自动重启，如需手动重启请加 -NoReboot。')
    Write-Host (Get-UiText 'Use -NonInteractive to skip questions. Specify -UpdateUefi to include UEFI.' '使用 -NonInteractive 跳过询问。需要更新 UEFI 时请明确指定 -UpdateUefi。')
    exit 0
}

if ([string]::IsNullOrWhiteSpace($PackageRoot)) {
    $PackageRoot = Split-Path -Parent $PSScriptRoot
}
$PackageRoot = $PackageRoot.TrimEnd('\')

function Write-Step([string]$Msg) {
    Write-Host ""
    Write-Host "==> $Msg" -ForegroundColor Cyan
}

function Pause-IfInteractive {
    if (-not $NonInteractive) {
        Write-Host ""
        Read-Host (Get-UiText "Press Enter to exit" "按回车键退出") | Out-Null
    }
}

function Get-ShengRamProfile([long]$Bytes) {
    # Windows excludes reserved memory. Reject unavailable and implausible readings.
    if ($Bytes -ge 6GB -and $Bytes -lt 9GB) { return '8' }
    if ($Bytes -ge 10GB -and $Bytes -le 13.5GB) { return '12' }
    if ($Bytes -gt 13.5GB -and $Bytes -le 16GB) { return '16' }
    return ''
}

function Assert-ShengUpdateSource([string]$Dist, [string]$Scripts) {
    if (-not (Test-Path -LiteralPath (Join-Path $Scripts 'WinShengInit.ps1') -PathType Leaf)) {
        throw (Get-UiText 'Missing WinShengInit.ps1 in the current package.' "当前安装包缺少 WinShengInit.ps1。")
    }
    $drivers = Join-Path $Dist 'drivers'
    if (-not (Get-ChildItem -LiteralPath $drivers -Recurse -File -Filter '*.inf' -ErrorAction Stop | Select-Object -First 1)) {
        throw (Get-UiText 'No driver INFs in the current package. Refusing to mirror an empty driver tree.' "当前安装包中没有驱动 INF，已停止以免覆盖现有驱动目录。")
    }
    # Check for incomplete extractions and files left over from an older release.
    # Compare only files in trees used by the updater and top-level boot images.
    $sums = Join-Path $Dist 'SHA256SUMS.txt'
    if (-not (Test-Path -LiteralPath $sums -PathType Leaf)) {
        Write-Warning (Get-UiText 'No dist/SHA256SUMS.txt in this custom build. Cannot check release file integrity.' "自定义构建缺少 dist/SHA256SUMS.txt，无法检查发布文件完整性。")
        return
    }
    $scope = '^(drivers|firmware|umd|umd_x86|tools|compat)/|^(UEFI-sheng[^/]*\.img|SILICIUM_UEFI[^/]*\.fd|BootShim\.Dualboot\.bin)$'
    Write-Host (Get-UiText '[CHECK] Verifying extracted drivers, firmware and tools against SHA256SUMS.txt...' "[检查] 正在按 SHA256SUMS.txt 校验驱动、固件和工具…")
    $expected = @{}
    foreach ($line in [IO.File]::ReadAllLines($sums, [Text.Encoding]::UTF8)) {
        if (-not $line.Trim()) { continue }
        if ($line -notmatch '^([0-9a-f]{64})  (.+)$') { throw (Get-UiText 'Malformed dist/SHA256SUMS.txt' "dist/SHA256SUMS.txt 格式错误") }
        $name = $Matches[2]
        $hash = $Matches[1]
        if ($name -notmatch $scope) { continue }
        if ($expected.ContainsKey($name)) { throw (Get-UiText "Duplicate checksum for $name" "校验项重复：$name") }
        $expected[$name] = $hash
    }
    $prefix = (Get-Item -LiteralPath $Dist).FullName.TrimEnd('\') + '\'
    $total = $expected.Count
    foreach ($file in Get-ChildItem -LiteralPath $Dist -File -Recurse -Force -ErrorAction Stop) {
        $name = $file.FullName.Substring($prefix.Length).Replace('\','/')
        if ($name -notmatch $scope) { continue }
        if (-not $expected.ContainsKey($name)) { throw (Get-UiText "Unexpected release file $name. Extract to a new folder." "发现额外文件 $name。请解压到新目录。") }
        if ((Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256 -ErrorAction Stop).Hash -ne $expected[$name]) {
            throw (Get-UiText "Release checksum mismatch for $name" "发布文件校验失败：$name")
        }
        $expected.Remove($name)
        if ($expected.Count % 200 -eq 0) { Write-Host (Get-UiText "[CHECK] Verified $($total - $expected.Count)/$total files" "[检查] 已验证 $($total - $expected.Count)/$total 个文件") }
    }
    if ($expected.Count) { throw (Get-UiText "Incomplete release. Missing $($expected.Count) files including $($expected.Keys | Select-Object -First 1)" "安装包不完整，缺少 $($expected.Count) 个文件，包括 $($expected.Keys | Select-Object -First 1)") }
}

# Ensure Administrator privileges (use Write-Host instead of terminating Write-Error so Pause-IfInteractive runs)
$curPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $curPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host (Get-UiText "[ERROR] Update-OnTablet.ps1 must be run as Administrator (right-click Update-OnTablet.bat -> Run as administrator)." "[错误] 请右键点击 Update-OnTablet.bat，选择以管理员身份运行。") -ForegroundColor Red
    Pause-IfInteractive
    exit 1
}

# Pre-flight architecture & package verification BEFORE creating C:\WinSheng\logs
if ($env:PROCESSOR_ARCHITECTURE -ne 'ARM64') {
    Write-Host (Get-UiText "[ERROR] Detected architecture '$env:PROCESSOR_ARCHITECTURE'. Update-OnTablet is ONLY for running directly on the ARM64 Xiaomi Pad 6S Pro tablet! On a PC, use installer\install.bat instead." "[错误] 当前架构为 $env:PROCESSOR_ARCHITECTURE。此更新器仅适用于 ARM64 小米平板 6S Pro。在电脑上请运行 installer\install.bat。") -ForegroundColor Red
    Pause-IfInteractive
    exit 1
}

$distDir    = Join-Path $PackageRoot 'dist'
$srcDrivers = Join-Path $distDir 'drivers'
$srcFw      = Join-Path $distDir 'firmware'
$srcUmd     = Join-Path $distDir 'umd'
$srcUmd32   = Join-Path $distDir 'umd_x86'
$srcTools   = Join-Path $distDir 'tools'
$srcCompat  = Join-Path $distDir 'compat'
$srcScripts = Join-Path $PackageRoot 'scripts'

if (-not (Test-Path -LiteralPath $srcDrivers)) {
    Write-Host (Get-UiText "[ERROR] Missing '$srcDrivers'. Please extract the full Xiaomi Pad 6S Pro release ZIP before running." "[错误] 找不到 $srcDrivers。请先完整解压发布包。") -ForegroundColor Red
    Pause-IfInteractive
    exit 1
}

# Verify tablet hardware strictly via PRESENT ACPI/SMBIOS identity (no historical devices, no loose fallback)
$hasPresentGpu = $false
$hasPresentShngAcpi = $false
$hasExactSmbios = $false
try {
    $gpuDev = Get-PnpDevice -PresentOnly -InstanceId 'ACPI\QCOM0740\0' -ErrorAction SilentlyContinue
    if ($gpuDev) { $hasPresentGpu = $true }
} catch {}
try {
    $shngDev = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like 'ACPI\SHNG*' } | Select-Object -First 1
    if ($shngDev) { $hasPresentShngAcpi = $true }
} catch {}
try {
    $csModel = ([string](Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).Model).Trim()
    $bbProd  = ([string](Get-CimInstance Win32_BaseBoard -ErrorAction SilentlyContinue).Product).Trim()
    if (($csModel -match '^(sheng|Xiaomi Pad 6S Pro( 12\.4)?|Pad 6S Pro( 12\.4)?|24018RPACC)$') -or
        ($bbProd  -match '^(sheng|24018RPACC)$')) {
        $hasExactSmbios = $true
    }
} catch {}
$isShengHardware = $hasPresentGpu -and $hasPresentShngAcpi -and $hasExactSmbios
if (-not $isShengHardware) {
    Write-Host ((Get-UiText "[ERROR] Xiaomi Pad 6S Pro (sheng) hardware verification failed (PresentQCOM0740={0}, PresentSHNG={1}, ExactSMBIOS={2})." "[错误] 小米平板 6S Pro 硬件验证失败（PresentQCOM0740={0}, PresentSHNG={1}, ExactSMBIOS={2}）。") -f $hasPresentGpu, $hasPresentShngAcpi, $hasExactSmbios) -ForegroundColor Red
    Write-Host (Get-UiText "[ERROR] Refusing to install Xiaomi Pad 6S Pro drivers/UEFI on an unrecognized or mismatched device." "[错误] 机型无法识别或不匹配，已停止安装驱动和 UEFI。") -ForegroundColor Red
    Pause-IfInteractive
    exit 1
}

try {
    if ($SkipUefi -and $UpdateUefi) { throw (Get-UiText 'Cannot combine -SkipUefi and -UpdateUefi.' "不能同时指定 -SkipUefi 和 -UpdateUefi。") }
    Assert-ShengUpdateSource $distDir $srcScripts
} catch {
    Write-Host "[ERROR] $($_.Exception.Message)" -ForegroundColor Red
    Pause-IfInteractive
    exit 1
}

# Machine-wide serialization lock coordinated with WinShengInit.ps1 (fail-closed on mutex errors)
$updateMutex = $null
$updateMutexOwned = $false
$initStageMutex = $null
$initStageMutexOwned = $false
try {
    $createdNew = $false
    $updateMutex = New-Object System.Threading.Mutex($true, 'Global\WinShengUpdateMutex', [ref]$createdNew)
    $updateMutexOwned = $createdNew
    if (-not $createdNew) {
        try {
            if (-not $updateMutex.WaitOne(0)) {
                Write-Host (Get-UiText "[ERROR] Another Xiaomi Pad 6S Pro updater instance is already running. Wait for it to finish before retrying." "[错误] 另一个更新器正在运行，请等待完成后重试。") -ForegroundColor Red
                Pause-IfInteractive
                exit 1618
            }
            $updateMutexOwned = $true
        } catch [System.Threading.AbandonedMutexException] {
            $updateMutexOwned = $true
        }
    }
    $createdInit = $false
    $initStageMutex = New-Object System.Threading.Mutex($true, 'Global\WinShengInitMutex', [ref]$createdInit)
    $initStageMutexOwned = $createdInit
    if (-not $createdInit) {
        try {
            if (-not $initStageMutex.WaitOne(0)) {
                Write-Host (Get-UiText "[ERROR] WinShengInit.ps1 is currently running. Wait for finalization to finish before starting an update." "[错误] WinShengInit.ps1 正在运行，请等待初始化完成后再更新。") -ForegroundColor Red
                if ($updateMutexOwned -and $updateMutex) { try { $updateMutex.ReleaseMutex() } catch {} }
                if ($updateMutex) { try { $updateMutex.Dispose() } catch {} }
                Pause-IfInteractive
                exit 1618
            }
            $initStageMutexOwned = $true
        } catch [System.Threading.AbandonedMutexException] {
            $initStageMutexOwned = $true
        }
    }
} catch {
    Write-Host (Get-UiText "[ERROR] Failed acquiring update synchronization lock (fail-closed): $($_.Exception.Message)" "[错误] 无法获取更新锁，已停止：$($_.Exception.Message)") -ForegroundColor Red
    if ($initStageMutexOwned -and $initStageMutex) { try { $initStageMutex.ReleaseMutex() } catch {} }
    if ($initStageMutex) { try { $initStageMutex.Dispose() } catch {} }
    if ($updateMutexOwned -and $updateMutex) { try { $updateMutex.ReleaseMutex() } catch {} }
    if ($updateMutex) { try { $updateMutex.Dispose() } catch {} }
    Pause-IfInteractive
    exit 1618
}

$LogDir = 'C:\WinSheng\logs'
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
# Fail closed if a previously timed-out SYSTEM WinShengInit worker is still alive holding system_worker.lock
$sysWorkerLockPath = Join-Path $LogDir 'system_worker.lock'
try {
    $lockProbe = New-Object System.IO.FileStream($sysWorkerLockPath, [System.IO.FileMode]::OpenOrCreate, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
    $lockProbe.Dispose()
} catch {
    Write-Host (Get-UiText "[ERROR] A previous SYSTEM WinShengInit worker is still running (system_worker.lock held); wait for it to finish or reboot before updating." "[错误] 之前的系统初始化任务仍在运行，请等待完成或重启后再更新。") -ForegroundColor Red
    if ($initStageMutexOwned -and $initStageMutex) { try { $initStageMutex.ReleaseMutex() } catch {} }
    if ($initStageMutex) { try { $initStageMutex.Dispose() } catch {} }
    if ($updateMutexOwned -and $updateMutex) { try { $updateMutex.ReleaseMutex() } catch {} }
    if ($updateMutex) { try { $updateMutex.Dispose() } catch {} }
    Pause-IfInteractive
    exit 1618
}
$UpdateLog = Join-Path $LogDir 'update_on_tablet.log'

try { Start-Transcript -Path $UpdateLog -Force | Out-Null } catch {}

$exitCode = 0
$needsReboot = $false
$drvInstalled = 0
$drvUpToDate = 0
$drvReboot = 0
$drvFailed = @()
$initRc = 0

try {
    Write-Host "========================================================================"
    Write-Host (Get-UiText "  Direct On-Tablet Updater (Xiaomi Pad 6S Pro / SM8550)" "  小米平板 6S Pro / SM8550 本机更新器")
    Write-Host "========================================================================"
    Write-Host (Get-UiText "Package root : $PackageRoot" "安装包目录：$PackageRoot")
    Write-Host (Get-UiText "Log file     : $UpdateLog" "日志文件：$UpdateLog")
    if (-not $NoReboot) {
        Write-Warning (Get-UiText "Save your work. Windows will restart automatically after a successful update." "请保存工作。更新成功后 Windows 将自动重启。")
    }

    # 1. Detect RAM variant for optional UEFI update
    $detectedRam = ''
    try {
        $memBytes = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).TotalPhysicalMemory
        $memGiB = [math]::Round($memBytes / 1GB, 2)
        $detectedRam = Get-ShengRamProfile $memBytes
        if (-not $detectedRam) { throw 'Unknown memory profile' }
        Write-Host (Get-UiText "Detected RAM : ${memGiB} GiB -> ${detectedRam}GB profile" "检测到内存 ${memGiB} GiB，匹配 ${detectedRam}GB 配置")
    } catch {
        Write-Host (Get-UiText "Detected RAM : unavailable (must pass -Ram 8|12|16 if updating UEFI)" "无法检测内存。如需更新 UEFI，请指定 -Ram 8、12 或 16。")
    }
    $ramVariant = if (-not [string]::IsNullOrWhiteSpace($Ram)) { $Ram } else { $detectedRam }

    $flashExe = Join-Path $srcTools 'WinShengUefiFlash.exe'
    $hasFlashExe = Test-Path -LiteralPath $flashExe -PathType Leaf -ErrorAction Stop
    if (($UpdateUefi -or $SingleBoot) -and -not $hasFlashExe) {
        throw (Get-UiText "Missing mandatory UEFI flash tool in the current package: $flashExe" "安装包缺少必需的 UEFI 刷写工具：$flashExe")
    }
    $doUefi = $false
    if ($UpdateUefi) {
        $doUefi = $true
    } elseif ($SkipUefi -or $NonInteractive) {
        $doUefi = $false
    } else {
        if ($hasFlashExe) {
            Write-Host ""
            $uefiAns = Read-Host (Get-UiText "Also update UEFI / Dual-Boot menu for ${ramVariant}GB RAM? [y/N] (default N: drivers & tools only)" "同时更新 ${ramVariant}GB 版 UEFI 和双系统启动菜单吗？[y/N] 默认 N，仅更新驱动和工具")
            if ($uefiAns -match '^(y|yes)$') { $doUefi = $true }
        }
    }

    if ($doUefi -and [string]::IsNullOrWhiteSpace($ramVariant)) {
        throw (Get-UiText 'Unknown RAM profile. Specify -Ram 8, -Ram 12, or -Ram 16 for a firmware update.' "无法确定内存容量，请指定 -Ram 8、-Ram 12 或 -Ram 16 再更新固件。")
    }

    # 2. Trust signing certificates & ensure test signing is enabled BEFORE pnputil
    Write-Step (Get-UiText "[1/6] Ensuring Test Signing and trusting ZnCl2-Juenfy test certificates..." "[1/6] 正在检查测试签名并信任 ZnCl2-Juenfy 测试证书…")
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & bcdedit /set testsigning on 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Warning (Get-UiText "[WARN] bcdedit /set testsigning on returned rc=$LASTEXITCODE" "[警告] 开启测试签名的返回码为 $LASTEXITCODE")
        }
    } finally { $ErrorActionPreference = $prevEap }
    $CanonicalCertSha256 = '630efacdf2d96979c2c1cf6444e56a051f6e55f030808beae80154a011fffcfd'
    $certsTrusted = 0
    $trustedThumbs = @{}
    function Add-TrustedCert([string]$CerPath, [string]$Label) {
        $fileHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $CerPath -ErrorAction Stop).Hash.ToLowerInvariant()
        if ($fileHash -ne $CanonicalCertSha256) {
            throw (Get-UiText "Rejected untrusted certificate ${Label} (sha256=$fileHash != canonical $CanonicalCertSha256)" "拒绝不可信的 ${Label}，文件 SHA256 为 $fileHash，预期为 $CanonicalCertSha256。")
        }
        $CertObj = [Security.Cryptography.X509Certificates.X509Certificate2]::new($CerPath)
        $tp = $CertObj.Thumbprint
        if ($trustedThumbs.ContainsKey($tp)) { return $false }
        $pEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            & certutil -addstore -f ROOT $CerPath 2>&1 | Out-Null
            & certutil -addstore -f TrustedPublisher $CerPath 2>&1 | Out-Null
        } finally {
            $ErrorActionPreference = $pEap
        }
        $okRoot = Test-Path -LiteralPath "Cert:\LocalMachine\Root\$tp"
        $okPub  = Test-Path -LiteralPath "Cert:\LocalMachine\TrustedPublisher\$tp"
        if (-not ($okRoot -and $okPub)) {
            throw (Get-UiText "Failed verifying ${Label} in machine stores (ROOT=$okRoot, TrustedPublisher=$okPub)" "无法在计算机证书存储中验证 ${Label}（ROOT=$okRoot, TrustedPublisher=$okPub）")
        }
        $trustedThumbs[$tp] = $true
        Write-Host (Get-UiText "[OK] Verified & trusted canonical ${Label}: $($CertObj.Subject) ($tp)" "[完成] 已验证并信任 ${Label}：$($CertObj.Subject) ($tp)")
        return $true
    }
    $cerFiles = @(Get-ChildItem -LiteralPath $srcDrivers -Recurse -Filter '*.cer' -ErrorAction SilentlyContinue)
    foreach ($cf in $cerFiles) {
        if (Add-TrustedCert -CerPath $cf.FullName -Label "certificate file $($cf.Name)") { $certsTrusted++ }
    }
    if ($certsTrusted -eq 0 -and $trustedThumbs.Count -eq 0) {
        throw (Get-UiText "No canonical winsheng_test.cer found under $srcDrivers" "$srcDrivers 中缺少指定的 winsheng_test.cer")
    }
    $keysDir = Join-Path $srcDrivers 'ShengKeys'
    if (Test-Path -LiteralPath (Join-Path $keysDir 'ShengKeys.inf')) {
        $keysCert = Join-Path $keysDir 'winsheng_test.cer'
        $keysCat  = Join-Path $keysDir 'ShengKeys.cat'
        try {
            $keysHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $keysCert -ErrorAction Stop).Hash.ToLowerInvariant()
            if ($keysHash -ne $CanonicalCertSha256) { throw (Get-UiText "ShengKeys cert SHA-256 mismatch ($keysHash)" "ShengKeys 证书 SHA-256 不匹配 ($keysHash)") }
            $keysSigner = [Security.Cryptography.X509Certificates.X509Certificate2]::new($keysCert)
            if (-not $trustedThumbs.ContainsKey($keysSigner.Thumbprint)) {
                throw (Get-UiText "Missing trust in LocalMachine Root or TrustedPublisher ($($keysSigner.Thumbprint))" "本机根证书或受信任的发布者存储中缺少证书 ($($keysSigner.Thumbprint))")
            }
            if (-not (Test-Path -LiteralPath $keysCat)) { throw (Get-UiText "Missing ShengKeys.cat" "缺少 ShengKeys.cat") }
            $catSig = Get-AuthenticodeSignature -LiteralPath $keysCat -ErrorAction Stop
            if ($catSig.Status -ne 'Valid' -or -not $catSig.SignerCertificate -or $catSig.SignerCertificate.Thumbprint -ne $keysSigner.Thumbprint) {
                throw (Get-UiText "ShengKeys.cat signature invalid or signer does not match canonical certificate ($($keysSigner.Thumbprint))" "ShengKeys.cat 签名无效或签名证书不匹配 ($($keysSigner.Thumbprint))")
            }
        } catch {
            throw (Get-UiText "ShengKeys certificate/catalog check failed before driver staging: $($_.Exception.Message)" "驱动暂存前的 ShengKeys 证书或目录文件校验失败：$($_.Exception.Message)")
        }
    }

    # 3. Stop running WinSheng helper apps so tool binaries can be replaced cleanly
    Write-Step (Get-UiText "[2/6] Staging drivers, firmware, UMDs, tools, and init scripts to C:\WinSheng..." "[2/6] 正在将驱动、固件、用户态驱动、工具和初始化脚本复制到 C:\WinSheng…")
    foreach ($tName in @('Sheng M80p Surface Mode', 'Sheng M80p Pressure Bridge', 'Sheng M80p Pen Buttons', 'Sheng M80p Pen Dock Notifications')) {
        $tsk = Get-ScheduledTask -TaskName $tName -ErrorAction SilentlyContinue
        if ($tsk -and $tsk.State -eq 'Running') {
            Stop-ScheduledTask -TaskName $tName -ErrorAction SilentlyContinue
        }
    }
    # Stop parent UI supervisors first so they cannot respawn PresentMon during staging
    foreach ($pName in @('ShengControlCenter', 'ShengSurfaceMode', 'M80pPressureBridge', 'M80pPenButtons', 'M80pPenDock', 'FindFocusPen', 'ReadPenBattery')) {
        Get-Process -Name $pName -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    }
    # Scope PresentMon termination strictly to WinSheng's installed copy (do not kill unrelated user installs)
    Get-CimInstance Win32_Process -Filter "Name='PresentMon.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.ExecutablePath -like 'C:\WinSheng\*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Get-CimInstance Win32_Process -ErrorAction SilentlyContinue |
        Where-Object {
            ($_.Name -eq 'powershell.exe' -or $_.Name -eq 'wscript.exe') -and
            ($_.CommandLine -match 'Watch-PenDock\.ps1|Start-PenBridge\.ps1|Start-PenButtons\.ps1|Run-PenTask\.vbs')
        } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    # Wait up to 3s for helper processes to exit cleanly before robocopy overwrites their directory
    for ($w = 0; $w -lt 15; $w++) {
        $alive = @(Get-Process -Name 'ShengControlCenter','ShengSurfaceMode','M80pPressureBridge','M80pPenButtons','M80pPenDock' -ErrorAction SilentlyContinue)
        if ($alive.Count -eq 0) { break }
        Start-Sleep -Milliseconds 200
    }
    if (Test-Path -LiteralPath (Join-Path $srcDrivers 'FpcFingerprint\WinShengFpc.inf')) {
        try {
            $wbio = Get-Service -Name 'WbioSrvc' -ErrorAction SilentlyContinue
            if ($wbio -and $wbio.Status -ne 'Stopped') {
                Stop-Service -Name 'WbioSrvc' -Force -ErrorAction SilentlyContinue
                for ($sw = 0; $sw -lt 10; $sw++) {
                    Start-Sleep -Milliseconds 200
                    $wbio = Get-Service -Name 'WbioSrvc' -ErrorAction SilentlyContinue
                    if (-not $wbio -or $wbio.Status -eq 'Stopped') { break }
                }
            }
        } catch {}
    }

    New-Item -ItemType Directory -Force -Path 'C:\WinSheng' | Out-Null
    $stageMap = @(
        @{ Src = $srcDrivers; Dst = 'C:\WinSheng\drivers';  Label = 'drivers';                    Mirror = $true  },
        @{ Src = $srcFw;      Dst = 'C:\WinSheng\firmware'; Label = 'firmware';                   Mirror = $false },
        @{ Src = $srcUmd;     Dst = 'C:\WinSheng\umd';      Label = 'umd (ARM64)';                Mirror = $true  },
        @{ Src = $srcUmd32;   Dst = 'C:\WinSheng\umd_x86';  Label = 'umd_x86 (WOW64)';            Mirror = $true  },
        @{ Src = $srcTools;   Dst = 'C:\WinSheng\tools';    Label = 'tools';                      Mirror = $false },
        @{ Src = $srcCompat;  Dst = 'C:\WinSheng\compat';   Label = 'compat (per-game DX packs)'; Mirror = $true  }
    )
    # Reject reparse points (junctions / symlinks) anywhere along a staging path so robocopy
    # and hash reconciliation can never be redirected outside C:\WinSheng.
    function Assert-NoReparsePath {
        param([Parameter(Mandatory = $true)][string]$Path)
        $full = [System.IO.Path]::GetFullPath($Path)
        $root = [System.IO.Path]::GetPathRoot($full)
        $rel = $full.Substring($root.Length).Trim('\')
        $cur = $root.TrimEnd('\')
        if ([string]::IsNullOrEmpty($rel)) { return }
        foreach ($part in ($rel -split '\\')) {
            if ([string]::IsNullOrEmpty($part)) { continue }
            $cur = if ($cur.EndsWith(':')) { "$cur\$part" } else { Join-Path $cur $part }
            if (Test-Path -LiteralPath $cur) {
                $attr = (Get-Item -LiteralPath $cur -Force).Attributes
                if ($attr -band [System.IO.FileAttributes]::ReparsePoint) {
                    throw (Get-UiText "Refusing to stage through reparse point / junction: $cur" "拒绝经过重解析点或目录联接复制文件：$cur")
                }
            }
        }
    }

    # Reconcile every staged file by SHA-256 after robocopy so same-size files with equal/sentinel
    # timestamps (e.g. 1980-01-01 from reproducible CI zips) are never silently skipped across upgrades.
    function Sync-StagedFilesByHash {
        param(
            [Parameter(Mandatory = $true)][string]$SourceDir,
            [Parameter(Mandatory = $true)][string]$DestDir
        )
        $srcRoot = (Resolve-Path -LiteralPath $SourceDir).ProviderPath.TrimEnd('\')
        $dstRoot = [System.IO.Path]::GetFullPath($DestDir).TrimEnd('\')
        Assert-NoReparsePath -Path $srcRoot
        Assert-NoReparsePath -Path $dstRoot
        $repaired = 0
        foreach ($sf in (Get-ChildItem -LiteralPath $srcRoot -Recurse -File -Force)) {
            Assert-NoReparsePath -Path $sf.FullName
            $rel = $sf.FullName.Substring($srcRoot.Length).TrimStart('\')
            $dstPath = Join-Path $dstRoot $rel
            Assert-NoReparsePath -Path $dstPath
            if (Test-Path -LiteralPath $dstPath -PathType Container) {
                throw (Get-UiText "File/directory collision at staging destination (expected file, found directory): $dstPath" "目标路径应为文件，实际为目录：$dstPath")
            }
            $needCopy = $false
            $srcHash = $null
            if (-not (Test-Path -LiteralPath $dstPath -PathType Leaf)) {
                $needCopy = $true
            } else {
                $df = Get-Item -LiteralPath $dstPath -Force
                if ($df.Length -ne $sf.Length) {
                    $needCopy = $true
                } else {
                    $srcHash = (Get-FileHash -LiteralPath $sf.FullName -Algorithm SHA256).Hash
                    $dstHash = (Get-FileHash -LiteralPath $dstPath -Algorithm SHA256).Hash
                    if ($srcHash -ne $dstHash) {
                        $needCopy = $true
                    }
                }
            }
            if ($needCopy) {
                $dstParent = Split-Path -Parent $dstPath
                if ($dstParent -and -not (Test-Path -LiteralPath $dstParent -PathType Container)) {
                    if (Test-Path -LiteralPath $dstParent -PathType Leaf) {
                        throw (Get-UiText "File/directory collision at staging parent (expected directory, found file): $dstParent" "上级路径应为目录，实际为文件：$dstParent")
                    }
                    New-Item -ItemType Directory -Force -Path $dstParent | Out-Null
                    Assert-NoReparsePath -Path $dstParent
                }
                if (Test-Path -LiteralPath $dstPath -PathType Leaf) {
                    try {
                        $item = Get-Item -LiteralPath $dstPath -Force
                        if ($item.Attributes -band [System.IO.FileAttributes]::ReadOnly) {
                            $item.Attributes = $item.Attributes -band (-bnot [System.IO.FileAttributes]::ReadOnly)
                        }
                    } catch {}
                }
                if (-not $srcHash) {
                    $srcHash = (Get-FileHash -LiteralPath $sf.FullName -Algorithm SHA256).Hash
                }
                Copy-Item -LiteralPath $sf.FullName -Destination $dstPath -Force -ErrorAction Stop
                $verifyHash = (Get-FileHash -LiteralPath $dstPath -Algorithm SHA256).Hash
                if ($verifyHash -ne $srcHash) {
                    throw (Get-UiText "Staged file hash mismatch after copy: $dstPath (expected=$srcHash got=$verifyHash)" "复制后文件哈希不符：$dstPath，预期 $srcHash，实际 $verifyHash")
                }
                $repaired++
            }
        }
        return $repaired
    }

    Assert-NoReparsePath -Path 'C:\WinSheng'
    foreach ($m in $stageMap) {
        if (Test-Path -LiteralPath $m.Src) {
            Assert-NoReparsePath -Path $m.Src
            Assert-NoReparsePath -Path $m.Dst
            New-Item -ItemType Directory -Force -Path $m.Dst | Out-Null
            Assert-NoReparsePath -Path $m.Dst
            $modeFlag = if ($m.Mirror) { '/MIR' } else { '/E' }
            & robocopy $m.Src $m.Dst $modeFlag /XJ /R:3 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
            $rc = $LASTEXITCODE
            if ($rc -lt 0 -or $rc -ge 8) {
                throw (Get-UiText "robocopy ($modeFlag) failed for $($m.Label) (rc=$rc)" "robocopy ($modeFlag) 复制 $($m.Label) 失败，返回码 $rc")
            }
            $repaired = Sync-StagedFilesByHash -SourceDir $m.Src -DestDir $m.Dst
            $suffix = if ($repaired -gt 0) { " (hash-synced $repaired)" } else { "" }
            Write-Host (Get-UiText "[OK] Staged $($m.Label) -> $($m.Dst)$suffix" "[完成] 已复制 $($m.Label) -> $($m.Dst)$suffix")
        }
    }
    # Mirror ShengControlCenter publish dir cleanly so removed legacy x64 WebView2 files do not linger across upgrades
    $srcScc = Join-Path $srcTools 'surface-mode-winui3'
    if (Test-Path -LiteralPath $srcScc) {
        Assert-NoReparsePath -Path $srcScc
        Assert-NoReparsePath -Path 'C:\WinSheng\tools\surface-mode-winui3'
        & robocopy $srcScc 'C:\WinSheng\tools\surface-mode-winui3' /MIR /XJ /R:3 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
        $sccRc = $LASTEXITCODE
        if ($sccRc -lt 0 -or $sccRc -ge 8) {
            throw (Get-UiText "robocopy /MIR failed for surface-mode-winui3 (rc=$sccRc)" "robocopy /MIR 复制控制中心失败，返回码 $sccRc")
        }
        [void](Sync-StagedFilesByHash -SourceDir $srcScc -DestDir 'C:\WinSheng\tools\surface-mode-winui3')
    }
    foreach ($sf in @('WinShengInit.ps1', 'FixWcn7850PciePm.ps1', 'Configure-GptGuard.ps1', 'WinShengStress.ps1')) {
        $sp = Join-Path $srcScripts $sf
        if (Test-Path -LiteralPath $sp) {
            Copy-Item -LiteralPath $sp -Destination (Join-Path 'C:\WinSheng' $sf) -Force
            Write-Host (Get-UiText "[OK] Staged scripts\$sf -> C:\WinSheng\$sf" "[完成] 已复制 scripts\$sf -> C:\WinSheng\$sf")
        }
    }

    # 4. Install/upgrade all signed drivers via pnputil.
    #    IMPORTANT: Stage Adreno740.inf WITHOUT /install during step [3/6] because restarting the
    #    live display driver mid-session triggers DXGI_ERROR_DEVICE_REMOVED, crashing Explorer and
    #    Windows Terminal (aborting this script before WinShengInit.ps1 / UEFI update run).
    #    The deferred /install runs in a detached Win32_Process right after all steps & logs finish.
    Write-Step (Get-UiText "[3/6] Installing/upgrading all signed ARM64 drivers via pnputil..." "[3/6] 正在使用 pnputil 安装或升级签名的 ARM64 驱动…")
    $allInfs = @(Get-ChildItem -LiteralPath 'C:\WinSheng\drivers' -Recurse -Filter '*.inf' -File | Sort-Object FullName)
    if (-not $allInfs.Count) { throw (Get-UiText 'No staged driver INFs found after copying the package.' "复制后没有找到驱动 INF。") }
    $gpuInfs = @($allInfs | Where-Object { $_.Name -ieq 'Adreno740.inf' })
    $otherInfs = @($allInfs | Where-Object { $_.Name -ine 'Adreno740.inf' })
    if ($gpuInfs.Count -gt 1) { throw (Get-UiText "Ambiguous Adreno740 driver package" "检测到多个 Adreno740 驱动包，无法确定目标。") }
    $deferredGpuInf = $null

    foreach ($inf in $otherInfs) {
        $rel = $inf.FullName.Substring('C:\WinSheng\drivers\'.Length)
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            $out = & pnputil /add-driver $inf.FullName /install 2>&1
            $rc = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $prevEap
        }
        switch ($rc) {
            0    { $drvInstalled++; Write-Host ((Get-UiText "[OK]     {0} (installed/updated)" "[完成] {0} 已安装或更新") -f $rel) }
            259  { $drvUpToDate++;  Write-Host ((Get-UiText "[OK]     {0} (already up to date)" "[完成] {0} 已是最新版本") -f $rel) }
            3010 { $drvReboot++; $needsReboot = $true; Write-Host ((Get-UiText "[REBOOT] {0} (staged; takes effect after reboot)" "[重启] {0} 已暂存，重启后生效") -f $rel) -ForegroundColor Yellow }
            default {
                $drvFailed += "$rel (rc=$rc)"
                Write-Warning ((Get-UiText "[WARN]   {0} failed rc={1}: {2}" "[警告] {0} 安装失败，返回码 {1}，{2}") -f $rel, $rc, (($out | Select-Object -First 4) -join ' | '))
            }
        }
    }
    foreach ($inf in $gpuInfs) {
        $rel = $inf.FullName.Substring('C:\WinSheng\drivers\'.Length)
        $infVer = $null
        try {
            $dvLine = Select-String -LiteralPath $inf.FullName -Pattern '^\s*DriverVer\s*=\s*[^,]+,\s*([0-9]+(?:\.[0-9]+){1,3})' | Select-Object -First 1
            if ($dvLine) { $infVer = $dvLine.Matches[0].Groups[1].Value.Trim() }
        } catch {}
        $boundVer = $null
        try {
            $gpuDev = Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue | Where-Object { $_.DeviceID -match '^ACPI\\(?:QCOM|SHENG)0740\\' } | Select-Object -First 1
            if ($gpuDev -and $gpuDev.DriverVersion) { $boundVer = ([string]$gpuDev.DriverVersion).Trim() }
        } catch {}
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            $out = & pnputil /add-driver $inf.FullName 2>&1
            $rc = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $prevEap
        }
        if ($rc -eq 0 -or $rc -eq 259 -or $rc -eq 3010) {
            if ($rc -eq 3010) { $needsReboot = $true }
            if ($infVer -and $boundVer -and ($infVer -eq $boundVer)) {
                $drvUpToDate++
                Write-Host ((Get-UiText "[OK]     {0} (already up to date: {1})" "[完成] {0} 已是最新版本 {1}") -f $rel, $boundVer)
            } else {
                $drvReboot++
                $needsReboot = $true
                $deferredGpuInf = $inf.FullName
                Write-Host ((Get-UiText "[DEFER]  {0} (staged {1}; binding after all steps finish to prevent Terminal/Explorer crash)" "[稍后安装] {0} 已暂存 {1}，将在所有步骤结束后切换，避免终端或资源管理器崩溃") -f $rel, $(if ($infVer) { $infVer } else { 'new' })) -ForegroundColor Yellow
            }
        } else {
            $drvFailed += "$rel (rc=$rc)"
            Write-Warning ((Get-UiText "[WARN]   {0} stage failed rc={1}: {2}" "[警告] {0} 暂存失败，返回码 {1}，{2}") -f $rel, $rc, (($out | Select-Object -First 4) -join ' | '))
        }
    }
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        & pnputil /scan-devices 2>&1 | Out-Null
        $scanRc = $LASTEXITCODE
        if ($scanRc -eq 3010) { $needsReboot = $true }
        elseif ($scanRc -ne 0) { $drvFailed += "pnputil /scan-devices (rc=$scanRc)" }
    } finally { $ErrorActionPreference = $prevEap }
    Write-Host ((Get-UiText "[DRV] Summary: installed={0}, upToDate={1}, pendingReboot={2}, failed={3}" "[驱动] 已安装 {0}，已是最新 {1}，等待重启 {2}，失败 {3}") -f $drvInstalled, $drvUpToDate, $drvReboot, $drvFailed.Count)

    # 5. Hand off Global\WinShengInitMutex and run WinShengInit.ps1 -NoReboot synchronously
    if ($initStageMutexOwned -and $initStageMutex) {
        try { $initStageMutex.ReleaseMutex() } catch {}
        $initStageMutexOwned = $false
    }
    if ($initStageMutex) {
        try { $initStageMutex.Dispose() } catch {}
        $initStageMutex = $null
    }
    Write-Step (Get-UiText "[4/6] Running WinShengInit.ps1 (GptGuard, UMDs, Firmware, Wi-Fi/USB3 PM, SanPolicy=1, Tray Helper)..." "[4/6] 正在运行 WinShengInit.ps1，配置分区保护、用户态驱动、固件、无线网络、USB 和托盘工具…")
    $initPs1 = 'C:\WinSheng\WinShengInit.ps1'
    $initRunId = [Guid]::NewGuid().ToString('N')
    if (Test-Path -LiteralPath $initPs1) {
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            & powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File $initPs1 -NoReboot -CallerHoldsUpdateMutex -RunId $initRunId
            $initRc = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $prevEap
        }
        # Re-acquire Global\WinShengInitMutex immediately after child exits so UEFI flashing stays serialized
        try {
            $reCreated = $false
            $initStageMutex = New-Object System.Threading.Mutex($true, 'Global\WinShengInitMutex', [ref]$reCreated)
            $initStageMutexOwned = $reCreated
            if (-not $reCreated) {
                try {
                    if (-not $initStageMutex.WaitOne(5000)) {
                        throw (Get-UiText "Timed out re-acquiring Global\WinShengInitMutex after WinShengInit.ps1" "初始化完成后重新获取 Global\WinShengInitMutex 超时")
                    }
                    $initStageMutexOwned = $true
                } catch [System.Threading.AbandonedMutexException] {
                    $initStageMutexOwned = $true
                }
            }
        } catch {
            Write-Warning (Get-UiText "[WARN] Could not re-acquire Global\WinShengInitMutex: $($_.Exception.Message)" "[警告] 无法重新获取 Global\WinShengInitMutex：$($_.Exception.Message)")
            if ($initRc -eq 0) { $initRc = 1 }
        }
        if ($initRc -eq 0) {
            Write-Host (Get-UiText "[OK] WinShengInit.ps1 finished cleanly (rc=0)" "[完成] WinShengInit.ps1 执行成功")
        } else {
            Write-Warning (Get-UiText "[WARN] WinShengInit.ps1 exited with rc=$initRc (check C:\WinSheng\logs\init_*.log)" "[警告] WinShengInit.ps1 返回 $initRc，请检查 C:\WinSheng\logs\init_*.log")
        }
    } else {
        $initRc = 1
        Write-Warning (Get-UiText "C:\WinSheng\WinShengInit.ps1 not found; cannot finalize update." "找不到 C:\WinSheng\WinShengInit.ps1，无法完成更新。")
    }

    # Read structured result from WinShengInit strictly matching $initRunId and strict integer ExitCode
    $resJsonFile = Join-Path $LogDir 'init_last_result.json'
    $matchedInitResult = $false
    if (Test-Path -LiteralPath $resJsonFile) {
        try {
            $initRes = Get-Content -LiteralPath $resJsonFile -Raw -ErrorAction Stop | ConvertFrom-Json
            $runIdProp = $null
            if ($initRes -is [psobject]) { $runIdProp = $initRes.PSObject.Properties['RunId'] }
            $runIdVal = $null
            if ($null -ne $runIdProp) { $runIdVal = $runIdProp.Value }
            if (($runIdVal -is [string]) -and ($runIdVal -ceq $initRunId)) {
                $matchedInitResult = $true
                $pendProp = $initRes.PSObject.Properties['PendingReboot']
                $pendVal = $null
                if ($null -ne $pendProp) { $pendVal = $pendProp.Value }
                if (($pendVal -is [bool]) -and $pendVal) { $needsReboot = $true }
                $exitProp = $initRes.PSObject.Properties['ExitCode']
                $exitVal = $null
                if ($null -ne $exitProp) { $exitVal = $exitProp.Value }
                $validExit = ($null -ne $exitVal) -and (-not ($exitVal -is [System.Array])) -and (-not ($exitVal -is [bool])) -and
                             ($exitVal -is [int] -or $exitVal -is [long] -or $exitVal -is [int16] -or $exitVal -is [byte]) -and
                             ([long]$exitVal -ge [int]::MinValue -and [long]$exitVal -le [int]::MaxValue)
                if (-not $validExit) {
                    Write-Warning (Get-UiText "[WARN] init_last_result.json missing or non-integer ExitCode for RunId=$initRunId; treating as failure." "[警告] 运行 $initRunId 的 init_last_result.json 缺失或退出码无效，按失败处理。")
                    if ($initRc -eq 0) { $initRc = 1 }
                } elseif ($initRc -eq 0 -and [int]$exitVal -ne 0) {
                    $initRc = [int]$exitVal
                }
            } else {
                Write-Warning (Get-UiText "[WARN] init_last_result.json RunId mismatch (expected=$initRunId, got=$($initRes.RunId)); WinShengInit may not have written a fresh result." "[警告] 初始化结果的运行编号不符，预期 $initRunId，实际 $($initRes.RunId)。")
                if ($initRc -eq 0) { $initRc = 1 }
            }
        } catch {
            Write-Warning (Get-UiText "[WARN] Failed parsing init_last_result.json: $($_.Exception.Message)" "[警告] 无法解析 init_last_result.json：$($_.Exception.Message)")
            if ($initRc -eq 0) { $initRc = 1 }
        }
    } else {
        Write-Warning (Get-UiText "[WARN] init_last_result.json missing after WinShengInit.ps1 execution." "[警告] 初始化后没有生成 init_last_result.json。")
        if ($initRc -eq 0) { $initRc = 1 }
    }
    if (-not $matchedInitResult) {
        $ckptFile = Join-Path $LogDir 'init_ckpt.log'
        if (Test-Path -LiteralPath $ckptFile) {
            $lastDone = Get-Content -LiteralPath $ckptFile -ErrorAction SilentlyContinue | Select-String -Pattern 'STEP9_DONE' | Select-Object -Last 1
            if ($lastDone -and ($lastDone.Line -match 'pendingReboot=True')) {
                $needsReboot = $true
            }
        }
    }

    # 6. Optional safe UEFI / Dual-Boot update on tablet (refuse if mandatory driver/init stages failed or RAM unknown)
    if ($doUefi) {
        if ($drvFailed.Count -gt 0 -or $initRc -ne 0) {
            Write-Warning (Get-UiText "[UEFI] Skipping UEFI update because driver/init stages reported errors (drvFailed=$($drvFailed.Count), initRc=$initRc)." "[UEFI] 驱动或初始化阶段出错，已跳过 UEFI 更新。驱动失败 $($drvFailed.Count)，初始化返回 $initRc。")
        } elseif ([string]::IsNullOrWhiteSpace($ramVariant)) {
            throw (Get-UiText "Cannot safely update UEFI: RAM size could not be detected. Re-run with -Ram 8, -Ram 12, or -Ram 16." "无法检测内存容量，不能安全更新 UEFI。请指定 -Ram 8、-Ram 12 或 -Ram 16。")
        } else {
        Write-Step (Get-UiText "[5/6] Updating UEFI / Dual-Boot in-place (${ramVariant}GB profile)..." "[5/6] 正在原地更新 ${ramVariant}GB 版 UEFI 和双系统启动菜单…")
        $shimBin  = Join-Path $distDir 'BootShim.Dualboot.bin'
        if ($ramVariant -eq '16') {
            $uefiImg = Join-Path $distDir 'UEFI-sheng-16gb.img'
            $uefiFd  = Join-Path $distDir 'SILICIUM_UEFI_16GB.fd'
        } elseif ($ramVariant -eq '12') {
            $uefiImg = Join-Path $distDir 'UEFI-sheng-12gb.img'
            $uefiFd  = Join-Path $distDir 'SILICIUM_UEFI_12GB.fd'
        } else {
            $uefiImg = Join-Path $distDir 'UEFI-sheng.img'
            $uefiFd  = Join-Path $distDir 'SILICIUM_UEFI.fd'
        }
        foreach ($req in @($flashExe, $shimBin, $uefiImg, $uefiFd)) {
            if (-not (Test-Path -LiteralPath $req -PathType Leaf -ErrorAction Stop)) {
                throw (Get-UiText "Missing UEFI file required for ${ramVariant}GB update: $req" "缺少 ${ramVariant}GB 版 UEFI 文件：$req")
            }
        }
        Write-Host (Get-UiText "[UEFI] Running lossless dry-run verification first..." "[UEFI] 正在进行只读模拟验证…")
        if ($SingleBoot) {
            # Atomically verify Single-Boot Windows LUN 0 partition layout from ONE validated GPT snapshot
            # BEFORE passing --single, using the current package verifier AND strict stdout tokens
            # (so an older WinShengGptFix.exe that ignores unknown flags can NEVER spoof verification).
            $gptFixExe = Join-Path $srcTools 'WinShengGptFix.exe'
            if (-not (Test-Path -LiteralPath $gptFixExe)) {
                throw (Get-UiText "-SingleBoot refused: mandatory layout verifier '$gptFixExe' is missing from release package." "无法执行 -SingleBoot，安装包缺少分区布局校验工具 $gptFixExe。")
            }
            $verifiedSingleLayout = $false
            $prevEapSb = $ErrorActionPreference
            $ErrorActionPreference = 'Continue'
            try {
                for ($d = 0; $d -le 15; $d++) {
                    $sbLines = @(& $gptFixExe --verify-single-boot "$d" 2>$null | ForEach-Object { ([string]$_).TrimEnd("`r") })
                    $rcSingle = $LASTEXITCODE
                    $sbNonEmpty = @($sbLines | Where-Object { $_ -ne '' })
                    if ($rcSingle -eq 0 -and $sbLines.Count -eq 1 -and $sbNonEmpty.Count -eq 1 -and ($sbNonEmpty[0] -ceq "SINGLE_BOOT_OK=$d")) {
                        $volLines = @(& $gptFixExe --verify-vol "C:${d}:29" 2>$null | ForEach-Object { ([string]$_).TrimEnd("`r") })
                        $rcVol = $LASTEXITCODE
                        $volNonEmpty = @($volLines | Where-Object { $_ -ne '' })
                        if ($rcVol -eq 0 -and $volLines.Count -eq 1 -and $volNonEmpty.Count -eq 1 -and ($volNonEmpty[0] -ceq "VERIFY_VOL_OK=C:${d}:29")) {
                            $verifiedSingleLayout = $true
                            break
                        }
                    }
                }
            } finally {
                $ErrorActionPreference = $prevEapSb
            }
            if (-not $verifiedSingleLayout) {
                throw (Get-UiText "-SingleBoot refused: could not conclusively verify Single-Boot Windows LUN 0 layout (single validated GPT snapshot + SINGLE_BOOT_OK + VERIFY_VOL_OK for C: on part29 userdata, zero Dual-Boot partitions). Aborted to protect HyperOS." "无法确认 LUN 0 为 Windows 单系统布局，已停止以保护 HyperOS。要求同一份 GPT 通过验证，C 盘位于第 29 分区 userdata，且没有双系统分区。")
            }
            Write-Host (Get-UiText "[UEFI] Verified Single-Boot Windows partition layout (C: on part29 userdata; zero Dual-Boot partitions); proceeding with WinShengUefiFlash --auto --single." "[UEFI] 已确认 Windows 单系统布局，C 盘位于第 29 分区，未发现双系统分区。将执行 WinShengUefiFlash --auto --single。")
        }
        $singleArgs = if ($SingleBoot) { @('--single') } else { @() }
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            if (-not (Test-Path -LiteralPath $flashExe -PathType Leaf -ErrorAction Stop)) {
                throw (Get-UiText "Package flash tool is no longer available: $flashExe" "安装包中的刷写工具已不可用：$flashExe")
            }
            $global:LASTEXITCODE = $null
            $dryOut = & $flashExe --auto $uefiImg $shimBin $uefiFd @singleArgs --dry-run 2>&1
            $dryRc = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = $prevEap
        }
        $dryOut | ForEach-Object { Write-Host "  $_" }
        if ($dryRc -eq 2) {
            Write-Warning (Get-UiText "[UEFI] Safely skipped by WinShengUefiFlash (rc=2, no existing UEFI/Dualboot slot found)." "[UEFI] 未找到已有的 UEFI 或双系统槽，已安全跳过更新（返回码 2）。")
        } elseif ($dryRc -ne 0) {
            throw (Get-UiText "UEFI dry-run verification failed (rc=$dryRc); aborted without touching boot partition." "UEFI 模拟验证失败（返回码 $dryRc），未写入启动分区。")
        } else {
            # Parse target PhysicalDriveN from dry-run output so we only unlock IsReadOnly on LUN 4
            $bootDiskNum = $null
            foreach ($line in $dryOut) {
                if ([string]$line -match 'PhysicalDrive(\d+)') {
                    $bootDiskNum = [int]$Matches[1]
                    break
                }
            }
            if ($null -eq $bootDiskNum) {
                throw (Get-UiText "UEFI dry-run did not report a target PhysicalDrive number; aborted for safety." "UEFI 模拟验证没有返回目标物理磁盘编号，已停止。")
            }
            $wasReadOnly = $false
            $wasOffline = $false
            try {
                $bd = Get-Disk -Number $bootDiskNum -ErrorAction Stop
                $wasReadOnly = [bool]$bd.IsReadOnly
                $wasOffline  = [bool]$bd.IsOffline
                if ($wasReadOnly) {
                    Write-Host (Get-UiText "[UEFI] Temporarily clearing IsReadOnly on Disk $bootDiskNum (keeping IsOffline=$wasOffline)..." "[UEFI] 正在临时解除磁盘 $bootDiskNum 的只读保护，保持 IsOffline=$wasOffline…")
                    Set-Disk -Number $bootDiskNum -IsReadOnly $false -ErrorAction Stop
                }
                $prevEap = $ErrorActionPreference
                $ErrorActionPreference = 'Continue'
                try {
                    if (-not (Test-Path -LiteralPath $flashExe -PathType Leaf -ErrorAction Stop)) {
                        throw (Get-UiText "Package flash tool is no longer available: $flashExe" "安装包中的刷写工具已不可用：$flashExe")
                    }
                    $global:LASTEXITCODE = $null
                    $flashOut = & $flashExe --auto $uefiImg $shimBin $uefiFd @singleArgs 2>&1
                    $flashRc = $LASTEXITCODE
                } finally {
                    $ErrorActionPreference = $prevEap
                }
                $flashOut | ForEach-Object { Write-Host "  $_" }
                if ($flashRc -ne 0) {
                    throw (Get-UiText "WinShengUefiFlash failed (rc=$flashRc)" "WinShengUefiFlash 执行失败，返回码 $flashRc")
                }
                Write-Host (Get-UiText "[OK] UEFI updated and 100% readback-verified!" "[完成] UEFI 更新和完整回读校验已通过。") -ForegroundColor Green
                $needsReboot = $true
            } finally {
                if ($wasReadOnly) {
                    Write-Host (Get-UiText "[UEFI] Re-locking Disk $bootDiskNum (IsOffline=$wasOffline, IsReadOnly=True)..." "[UEFI] 正在重新锁定磁盘 $bootDiskNum（IsOffline=$wasOffline, IsReadOnly=True）…")
                    try {
                        Set-Disk -Number $bootDiskNum -IsReadOnly $true -ErrorAction Stop
                        if ($wasOffline) {
                            Set-Disk -Number $bootDiskNum -IsOffline $true -ErrorAction Stop
                        }
                        $bdAfter = Get-Disk -Number $bootDiskNum -ErrorAction Stop
                        if ((-not $bdAfter.IsReadOnly) -or ($wasOffline -and (-not $bdAfter.IsOffline))) {
                            throw (Get-UiText "Disk $bootDiskNum protection read-back mismatch (IsReadOnly=$($bdAfter.IsReadOnly), IsOffline=$($bdAfter.IsOffline))" "磁盘 $bootDiskNum 保护状态回读不符（IsReadOnly=$($bdAfter.IsReadOnly), IsOffline=$($bdAfter.IsOffline)）")
                        }
                    } catch {
                        Write-Host (Get-UiText "[ERROR] Failed restoring UFS Disk $bootDiskNum write protection: $($_.Exception.Message)" "[错误] 恢复 UFS 磁盘 $bootDiskNum 写保护失败：$($_.Exception.Message)") -ForegroundColor Red
                        throw
                    }
                }
            }
        }
        }
    } else {
        Write-Step (Get-UiText "[5/6] Skipping UEFI update (drivers, UMDs, firmware, and tools updated)." "[5/6] 已跳过 UEFI 更新。")
    }

    # 7. Post-update live verification summary
    Write-Step (Get-UiText "[6/6] Post-Update Verification Summary..." "[6/6] 正在汇总更新后的验证结果…")
    $gpuInfo = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($gpuInfo) {
        Write-Host ((Get-UiText "  GPU Driver     : {0} v{1}" "  显卡驱动：{0} v{1}") -f $gpuInfo.Name, $gpuInfo.DriverVersion)
    }
    $probNow = @(Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object {
        ($_.Status -eq 'Error') -or ($null -ne $_.Problem -and ([string]$_.Problem -ne 'CM_PROB_NONE') -and ([string]$_.Problem -ne '0'))
    })
    Write-Host ((Get-UiText "  PnP Problems   : {0}" "  即插即用设备异常：{0}") -f $probNow.Count)
    $sanVal = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\partmgr\Parameters' -Name SanPolicy -ErrorAction SilentlyContinue).SanPolicy
    $noAutoVal = (Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\mountmgr' -Name NoAutoMount -ErrorAction SilentlyContinue).NoAutoMount
    Write-Host ((Get-UiText "  USB SanPolicy  : {0} (1 = OnlineAll for Fixed USB3 drives; NoAutoMount={1})" "  USB SanPolicy：{0}（1 表示固定 USB3 磁盘自动联机，NoAutoMount={1}）") -f $sanVal, $(if ($null -eq $noAutoVal) { '0 (default)' } else { $noAutoVal }))
    $trayProc = Get-Process -Name ShengControlCenter,ShengSurfaceMode -ErrorAction SilentlyContinue | Select-Object -First 1
    $trayTask = Get-ScheduledTask -TaskName 'Sheng M80p Surface Mode' -ErrorAction SilentlyContinue
    Write-Host ((Get-UiText "  Control Center : {0}" "  控制中心：{0}") -f $(if ($trayProc) { (Get-UiText "$($trayProc.ProcessName) Running (PID $($trayProc.Id))" "$($trayProc.ProcessName) 正在运行（PID $($trayProc.Id)）") } elseif ($trayTask) { (Get-UiText "Registered (starts at next logon)" "已注册，下次登录时启动") } else { (Get-UiText "NOT REGISTERED (check init log)" "未注册，请检查初始化日志") }))
    $penTaskCnt = @(Get-ScheduledTask -TaskName 'Sheng M80p Pressure Bridge','Sheng M80p Pen Buttons','Sheng M80p Pen Dock Notifications' -ErrorAction SilentlyContinue).Count
    $m80pSvc = Get-Service -Name 'M80pKeys' -ErrorAction SilentlyContinue
    $m80pFailed = ($drvFailed | Where-Object { $_ -like '*M80pKeys*' }).Count -gt 0
    $m80pRepoDirs = @(Get-ChildItem -LiteralPath "$env:windir\System32\DriverStore\FileRepository" -Directory -Filter 'm80pkeys.inf_*' -ErrorAction SilentlyContinue)
    $m80pInStore = $m80pRepoDirs.Count -gt 0
    $m80pSvcImg = ''
    if ($m80pSvc) {
        try {
            $m80pSvcImg = [string](Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services\M80pKeys' -Name ImagePath -ErrorAction SilentlyContinue).ImagePath
        } catch {}
    }
    $m80pSvcStoreBacked = $m80pSvc -and ($m80pSvcImg -match '(?i)DriverStore\\FileRepository\\m80pkeys\.inf_')
    $m80pStatus = if ($m80pSvcStoreBacked -and $m80pInStore -and -not $m80pFailed) {
        (Get-UiText 'Installed (DriverStore-backed)' "已安装，使用 DriverStore")
    } elseif ($m80pInStore -and -not $m80pFailed) {
        (Get-UiText 'Staged in DriverStore (binds on pen pair)' "已暂存到 DriverStore，配对触控笔后绑定")
    } else {
        (Get-UiText 'NOT STAGED (check logs)' "未暂存，请检查日志")
    }
    Write-Host ((Get-UiText "  Focus Pen Tools: {0}/3 logon tasks registered; M80pKeys={1}" "  触控笔工具：已注册 {0}/3 个登录任务，M80pKeys={1}") -f $penTaskCnt, $m80pStatus)
    $fpcDev = Get-PnpDevice -Class Biometric -ErrorAction SilentlyContinue | Where-Object { $_.HardwareID -contains 'ROOT\SHENG_FPC' } | Select-Object -First 1
    if ($fpcDev) {
        Write-Host ((Get-UiText "  Fingerprint    : {0} ({1})" "  指纹：{0} ({1})") -f $fpcDev.FriendlyName, $fpcDev.Status)
    }
    Write-Host ((Get-UiText "  Driver Errors  : {0}" "  驱动错误：{0}") -f $drvFailed.Count)
    Write-Host ((Get-UiText "  Init Status    : {0}" "  初始化状态：{0}") -f $(if ($initRc -eq 0) { 'OK (rc=0)' } else { (Get-UiText "FAILED (rc=$initRc)" "失败，返回码 $initRc") }))
    Write-Host ((Get-UiText "  Reboot Needed  : {0}" "  需要重启：{0}") -f $(if ($needsReboot) { (Get-UiText 'Yes (recommended so updated UMDs/drivers reload cleanly)' "是，建议重启以重新加载驱动") } else { (Get-UiText 'Optional' "可选") }))

    if ($drvFailed.Count -gt 0 -or $initRc -ne 0) {
        if ($drvFailed.Count -gt 0) {
            Write-Warning ((Get-UiText "Some drivers returned non-zero status: " "部分驱动返回错误：") + ($drvFailed -join ', '))
        }
        if ($initRc -ne 0) {
            Write-Warning ((Get-UiText "WinShengInit.ps1 reported rc=$initRc; automatic reboot suppressed so you can inspect C:\WinSheng\logs." "WinShengInit.ps1 返回 $initRc，已取消自动重启。请检查 C:\WinSheng\logs。"))
        }
        $exitCode = 2
    } elseif ($deferredGpuInf) {
        Write-Host (Get-UiText "[GPU] Staging complete. Display driver installation is still pending." "[GPU] 暂存完成，显卡驱动尚未安装。")
    } else {
        Write-Host ""
        Write-Host (Get-UiText "[SUCCESS] Xiaomi Pad 6S Pro on-tablet update completed cleanly!" "[完成] 小米平板 6S Pro 本机更新成功。") -ForegroundColor Green
    }
} catch {
    Write-Host (Get-UiText "[ERROR] Update failed: $($_.Exception.Message)" "[错误] 更新失败：$($_.Exception.Message)") -ForegroundColor Red
    $exitCode = 1
} finally {
    try { Stop-Transcript | Out-Null } catch {}
    if ($initStageMutexOwned -and $initStageMutex) {
        try { $initStageMutex.ReleaseMutex() } catch {}
    }
    if ($initStageMutex) {
        try { $initStageMutex.Dispose() } catch {}
    }
    if ($updateMutexOwned -and $updateMutex) {
        try { $updateMutex.ReleaseMutex() } catch {}
    }
    if ($updateMutex) {
        try { $updateMutex.Dispose() } catch {}
    }
}

if ($exitCode -eq 0 -and $deferredGpuInf) {
    $gpuLog = Join-Path $LogDir 'gpu_final_install.log'
    $doAutoReboot = (-not $NoReboot)
    $gpuVersion = $null
    try {
        $gpuVerLine = Select-String -LiteralPath $deferredGpuInf -Pattern '^\s*DriverVer\s*=\s*[^,]+,\s*([0-9]+(?:\.[0-9]+){1,3})' | Select-Object -First 1
        if ($gpuVerLine) { $gpuVersion = $gpuVerLine.Matches[0].Groups[1].Value.Trim() }
    } catch {}
    if ([string]::IsNullOrWhiteSpace($gpuVersion)) {
        Write-Warning (Get-UiText '[GPU] Could not read target DriverVer. Automatic reboot suppressed.' "[GPU] 无法读取目标 DriverVer，已取消自动重启。")
        $exitCode = 2
    } else {
        # Do not reboot when the worker merely starts. The worker must finish pnputil and
        # verify that the target package is present in DriverStore or active on the device.
        $worker = Join-Path $LogDir 'gpu_final_install.ps1'
        $infQ = $deferredGpuInf.Replace("'", "''")
        $logQ = $gpuLog.Replace("'", "''")
        $verQ = $gpuVersion.Replace("'", "''")
        $workerText = @"
`$ErrorActionPreference = 'Continue'
`$inf = '$infQ'
`$log = '$logQ'
`$expected = '$verQ'
function W([string]`$m) { Add-Content -LiteralPath `$log -Value ("[{0}] {1}" -f (Get-Date -Format o), `$m) -Encoding utf8 }
W "GPU worker started, target DriverVer=`$expected"
& `$env:SystemRoot\System32\pnputil.exe /add-driver `$inf /install *>&1 | Tee-Object -FilePath `$log -Append
`$rc = [int]`$LASTEXITCODE
W "pnputil rc=`$rc"
if (`$rc -notin @(0,259,3010)) { W 'pnputil failed; reboot suppressed'; exit `$rc }
`$deadline = (Get-Date).AddSeconds(30)
`$active = `$false
`$staged = `$false
while ((Get-Date) -lt `$deadline) {
  try {
    `$dev = Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue | Where-Object { `$_.DeviceID -match '^ACPI\\(?:QCOM|SHENG)0740\\' } | Select-Object -First 1
    if (`$dev -and ([string]`$dev.DriverVersion).Trim() -eq `$expected) { `$active = `$true }
  } catch {}
  try {
    `$store = Get-ChildItem -LiteralPath "`$env:SystemRoot\System32\DriverStore\FileRepository" -Directory -Filter 'adreno740.inf_*' -ErrorAction SilentlyContinue
    foreach (`$d in `$store) {
      `$f = Join-Path `$d.FullName 'Adreno740.inf'
      if (Test-Path -LiteralPath `$f) {
        `$m = Select-String -LiteralPath `$f -Pattern '^\s*DriverVer\s*=\s*[^,]+,\s*([0-9]+(?:\.[0-9]+){1,3})' | Select-Object -First 1
        if (`$m -and `$m.Matches[0].Groups[1].Value.Trim() -eq `$expected) { `$staged = `$true; break }
      }
    }
  } catch {}
  if (`$active -or `$staged) { break }
  Start-Sleep -Seconds 1
}
W "active=`$active staged=`$staged"
if (-not (`$active -or `$staged)) { W 'Target driver not verified; reboot suppressed'; exit 2 }
if ('$NoReboot' -eq 'True') { W 'NoReboot requested; leaving driver staged/active'; exit 0 }
W 'Target driver verified; requesting reboot'
& `$env:SystemRoot\System32\shutdown.exe /r /t 2 /f /c 'Xiaomi Pad 6S Pro on-tablet update complete' | Out-Null
"@
        Set-Content -LiteralPath $worker -Value $workerText -Encoding utf8
        $cmdLine = 'powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "{0}"' -f $worker
        Write-Host ''
        Write-Host (Get-UiText '[GPU] Applying Adreno740 in a detached worker. Reboot is gated on verified target-driver state...' "[GPU] 正在后台安装 Adreno740，确认目标驱动状态后才允许自动重启…") -ForegroundColor Cyan
        try {
            $si = New-CimInstance -ClassName Win32_ProcessStartup -ClientOnly -Property @{ ShowWindow = [uint16]0 } -ErrorAction SilentlyContinue
            $createArgs = @{ CommandLine = $cmdLine }
            if ($si) { $createArgs.ProcessStartupInformation = $si }
            $procRes = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments $createArgs -ErrorAction Stop
            if ($procRes.ReturnValue -ne 0) { throw "Win32_Process.Create returned $($procRes.ReturnValue)" }
            Write-Host ((Get-UiText "[OK] Detached GPU worker started (PID {0}; log: {1})" "[完成] 显卡驱动安装进程已启动，进程号 {0}，日志 {1}") -f $procRes.ProcessId, $gpuLog) -ForegroundColor Green
            exit 0
        } catch {
            Write-Warning ((Get-UiText "[WARN] Could not launch detached GPU worker ({0}); automatic reboot suppressed." "[警告] 无法启动显卡驱动安装进程（{0}），已取消自动重启。") -f $_.Exception.Message)
            $exitCode = 2
        }
    }
} elseif ($exitCode -eq 0 -and -not $NoReboot) {
    Write-Host ""
    Write-Host (Get-UiText "[REBOOT] Update complete! Rebooting automatically in 5 seconds (Ctrl+C to cancel)..." "[重启] 更新完成，5 秒后自动重启。按 Ctrl+C 取消。") -ForegroundColor Cyan
    for ($s = 5; $s -ge 1; $s--) {
        Write-Host ((Get-UiText "  Rebooting in {0}s..." "  将在 {0} 秒后重启…") -f $s)
        Start-Sleep -Seconds 1
    }
    & shutdown.exe /r /t 0 /f /c "Xiaomi Pad 6S Pro on-tablet update complete" | Out-Null
    exit 0
}

Pause-IfInteractive
exit $exitCode

