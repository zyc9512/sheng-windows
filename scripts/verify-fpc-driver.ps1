# verify-fpc-driver.ps1 — 校验 WinShengFpc 驱动包是否损坏
# 背景：上游 1.0.49 的 WinShengFpcEngine.dll 仅 8,664 字节，加载报 0x800700C1。
# 正常：约 191 KB（v1.0.46.0，sha256 01addc6c...），前两字节为 MZ。
param(
    [string]$Engine = 'C:\Windows\System32\WinBioPlugins\WinShengFpcEngine.dll',
    [string]$DriverPackageDir = ''
)

$ErrorActionPreference = 'Continue'
$fail = 0

function Check([string]$path, [string]$label) {
    if (-not (Test-Path -LiteralPath $path)) {
        Write-Host "[FAIL] $label 不存在：$path" -ForegroundColor Red
        $script:fail++
        return
    }
    $len = (Get-Item -LiteralPath $path).Length
    $bytes = [IO.File]::ReadAllBytes($path)
    $mz = ($bytes.Length -ge 2 -and $bytes[0] -eq 0x4D -and $bytes[1] -eq 0x5A)
    $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLower()
    $ok = ($len -ge 100KB) -and $mz
    if ($ok) {
        Write-Host ("[ OK ] {0}  {1:N0} B  MZ=yes  {2}" -f $label, $len, $hash)
    } else {
        Write-Host ("[FAIL] {0}  {1:N0} B  MZ={2}  {3}" -f $label, $len, ($(if($mz){'yes'}else{'no'})), $hash) -ForegroundColor Red
        Write-Host "       判断：文件损坏（正常约 191 KB 且带 MZ 头）；请改用 v1.0.46.0 的 WinShengFpcEngine.dll" -ForegroundColor Yellow
        $script:fail++
    }
}

Write-Host '=== WinShengFpc 驱动校验 ==='
Check $Engine 'Engine DLL'

if ($DriverPackageDir) {
    Check (Join-Path $DriverPackageDir 'WinShengFpcEngine.dll') '包内 Engine DLL'
    $sys = Join-Path $DriverPackageDir 'WinShengFpc.sys'
    if (Test-Path -LiteralPath $sys) {
        Write-Host ("[INFO] WinShengFpc.sys {0:N0} B" -f (Get-Item -LiteralPath $sys).Length)
    }
}

$svc = Get-Service WbioSrvc -ErrorAction SilentlyContinue
if ($svc) { Write-Host ("[INFO] WbioSrvc = {0}" -f $svc.Status) }

if ($fail -eq 0) {
    Write-Host '[完成] 驱动文件检查通过' -ForegroundColor Green
    exit 0
} else {
    Write-Host "[失败] $fail 项异常" -ForegroundColor Red
    exit 1
}
