# 19 · 上游驱动同步：WinPE 离线注入（kShimC 三系统扩展·16GB）

> **历史方案，非 v1.0.3 操作指南。请勿照抄本页擦除 ESP 的命令。** 本次实机使用保留 ESP 的独立流程，参见 [21](21-v103-direct64.md)。
> 适用：`boot_a` = kShimC 项目的三系统扩展 kShimC-3OS（Android / macOS / Windows，16GB）、`current-slot: a` 的 sheng 16 GB / 1 TB

## 1. 目标

以后每次上游 `SharkyWoA-sheng` 发版，只同步 **Windows 的驱动栈**（`dist/drivers`、`dist/firmware`、`dist/umd`、`dist/umd_x86`），并在 **WinPE 里对离线的 Windows 11 卷做 DISM 注入**；不重装 Windows，也不碰 kShimC 引导链（`boot_a`）、macOS（`unixnu` / `boot_b`）与 Android。

首版基线：上游 **v2.1.4.2** 安装包

- `SharkyWoA-sheng-installer-v2.1.4.2.zip`，215,605,046 B
  sha256 `38ac10d8ecc8b87f78e8298367fce573cf32be9ab40f5f46943315795d88a95c`
- 内容：USB HID 误复位修正、N-7 96 项 GPT 兼容、直供电阈值触发、三容量 UEFI + Adreno740 重编、CPU 反馈（QcomCpuPerf）与 AndroidUsb 驱动。
- 与本仓库 `v2.1.4.2-zh-split` 的 `dist/` 逐文件比对：**964/964 个文件路径一致**，仅 `drivers/QcomBt7850/{.cat,.inf,.sys}` 不同（本地为 QcomBt7850 **2.1.10.0**，比上游新）。
  → 本地 zh 包的 `dist` 已是 v2.1.4.2 基线 + QcomBt 更新，**本次无需再注入其它驱动**；下文流程用于之后的上游版本。

## 2. 设备现状（前提）

| 位置 | 内容 |
|---|---|
| `boot_a` | kShimC-3OS（Android / macOS / Windows 三项 + sheng-dtb + Attached Shim） |
| `boot_b` | 旧 UniXNU 镜像（已不用；kShimC 全程单槽 a） |
| `winesp` (600 MiB?) | Windows ESP —— `\EFI\Microsoft\Boot\bootmgfw.efi` 等 |
| `win11` | Windows 11 NTFS |
| `winstage` | 现为 **SHARKYCFG** FAT32（旧 Sharky 菜单时代的 `\sharky-boot.cfg` + `\macos\slotb.efi`，320 MiB 镜像） |
| `unixnu` | macOS 根镜像（250 GiB） |
| `current-slot` | `a` |

## 3. 为什么不用上游现成的两条路

| 路径 | 问题 |
|---|---|
| `Update-OnTablet.bat`（Windows 内 `pnputil`，有 `-SkipUefi`） | 需要 Windows 能进桌面；是在线安装（占用中的驱动要重启后才生效），不是离线注入 |
| `install.sh --update-drivers` / `install.bat --update-drivers` | 会 `fastboot flash winstage`（WinPE）→ **erase ESP（winesp）** → `fastboot boot UEFI-sheng-16gb.img` → WinPE 的 `WinShengPeDrivers.cmd` → `--flash-uefi auto`（`WinShengUefiFlash --auto` 原地更新 UEFI / UEFI 槽）。它只认「官方单槽 dualboot / legacy UEFI」，我们的 `boot_a` 是 kShimC-3OS manifest，不在它的识别范围；也完全不需要它改 UEFI / 重建 ESP。 |

## 4. 实现方案（WinPE 离线注入，不写 boot 分区）

### 4.1 总览

```text
PC(fastboot) → fastboot boot UEFI-sheng-16gb.img（临时 UEFI，不改 boot_a）
   → Sharky UEFI（临时）→ 发现 winstage 的 WinPE → 自动启动 WinPE
   → WinShengPeDrivers.cmd（离线注入 win11）→ 重建 ESP → wpeutil reboot
   → boot_a（kShimC 菜单）→ Windows
```

### 4.2 关键点

- **SHARKYCFG 卷可以回收**：换成 kShimC 菜单后，kShimC 只读自身 manifest，不再读 `\sharky-boot.cfg`。所以 `winstage` 可以拿回来做 WinPE staging（原 10 GiB 分区）。
- **Sharky UEFI 的 WinPE 自动项只在 ESP 没有 Win11 启动器时出现**：`ShengAutoBoot.c` 里 `HasWin11`（ESP 有 `\EFI\Microsoft\Boot\bootmgfw.efi`）为真时不加 WinPE 项；上游的做法就是 `fastboot erase winesp`（清空 ESP）→ `fastboot boot UEFI-sheng-16gb.img` → UEFI 只看到 winstage 的 WinPE → 自动进 WinPE。**所以注入完成后、重启前必须先重建 ESP**，否则 kShimC 的 Windows 条目找不到 `bootmgfw.efi`。
- `fastboot boot UEFI-sheng-16gb.img` 是**临时**启动，不写 `boot_a` / `boot_b`；kShimC 菜单、`boot_b`、GPT 全部不动。

### 4.3 步骤

#### ① 准备上游 payload + WinPE staging

解压上游 zip，用上游 `installer/generate_payload.py --action update-drivers` 生成 WinPE staging（同时产出可 `fastboot flash winstage` 的 4K-sector FAT32 原始镜像）。本机 Windows 可直接调用生成器（路径按本机实际情况改）：

```powershell
python installer\generate_payload.py --action update-drivers --mode dual --win-gb 80 `
  --esp-part 30 --stage-part 31 --win-part 32 `
  --iso "G:\小米6spro\Windows11_ChinaOnly_arm64_professional_zh-cn_26300_9457.iso" --non-interactive `
  --skip-iso --build-stage-img "C:\sheng-work\winpe-update\winstage-update.img" `
  --stage-mb 3072 --out "C:\sheng-work\winpe-update\payload" --flash-uefi no
```

> 说明：`--skip-iso` 是「只用现成 ISO / 预解压目录生成 WinPE + 驱动包」；`--stage-mb` 是 FAT32 staging 镜像大小（WinPE + 驱动/固件约需 1.5–2 GiB，取 3072 MiB 留余量）。`--flash-uefi no` 只影响 WinPE 里会不会自动改 UEFI —— 我们不希望它动 `boot_a`。
> `payload\WinShengPeDrivers.cmd` + `WinShengPeDrivers.id` 是离线注入入口：`WinShengPeInstall.cmd` 开头 `if exist %SRC%\WinShengPeDrivers.cmd if exist %SRC%\WinShengPeDrivers.id` 会调用它。

#### ② 在 WinPE staging 里补「重建 ESP」脚本

上游 update-drivers 的 `WinShengPeDrivers.cmd` 结束时直接 `wpeutil reboot`，**它自己不重建 ESP**。在 `winstage.img` 里加 `WinShengEspRebuild.cmd`，并让 `WinShengPeDrivers.cmd` 在 `wpeutil reboot` 之前 `call` 它（或直接把下面内容接到它的 `:finish` 之后）：

```bat
:: 在 WinPE 中运行（管理员 cmd）——重建 ESP 的 BCD / bootmgfw.efi
set "WINVOL="
for %%D in (C D E F G H I J K L M N O P Q R S T U V W Y Z) do (
  if exist "%%D:\Windows\System32\config\SYSTEM" if exist "%%D:\Windows\System32\winload.efi" set "WINVOL=%%D:"
)
if not defined WINVOL goto :esp_fail
set "ESP="
for %%D in (S Q P O K J) do if exist "%%D:\EFI" set "ESP=%%D:"
if not defined ESP goto :esp_fail
bcdboot %WINVOL%\Windows /s %ESP% /f UEFI
bcdedit /store %ESP%\EFI\Microsoft\Boot\BCD /set {default} testsigning on
bcdedit /store %ESP%\EFI\Microsoft\Boot\BCD /set {default} nointegritychecks on
bcdedit /store %ESP%\EFI\Microsoft\Boot\BCD /set {default} recoveryenabled no
bcdedit /store %ESP%\EFI\Microsoft\Boot\BCD /set {default} bootstatuspolicy ignoreallfailures
```

> 若 `winesp` 擦除后 WinPE 没有给它盘符：先在 WinPE 用 `diskpart`（`list volume` / `select volume N` / `assign letter=S`）挂上 ESP（GPT 分区 30，300 MiB，FAT32）再 `bcdboot`。
> 重建 ESP 后还可把上游 `dist/esp_files` 里的文件补到 ESP（新装流程由 `WinShengPeInstall.cmd` 的 `bcdboot` 步骤完成；我们这里是已有 Windows，只做 `bcdboot` 即可）。

#### ③ 刷 WinPE staging，临时进入 WinPE（`boot_a` 不动）

```powershell
fastboot devices
fastboot flash winstage C:\sheng-work\winpe-update\winstage-update.img
fastboot erase winesp            # 清空 ESP：让临时 Sharky UEFI 走 WinPE 自动项（上游 update-drivers 也这么做）
fastboot reboot bootloader
fastboot boot "…\SharkyWoA-sheng\dist\UEFI-sheng-16gb.img"   # 临时 UEFI，不写分区
```

- 约 10–30 秒后进 WinPE。无人值守：`WinShengPeInstall.cmd` → 检测到 `WinShengPeDrivers.id` → 调 `WinShengPeDrivers.cmd`：
  1. 复制 `payload\firmware\*` → `%TARGET%\Windows\System32\drivers`
  2. 复制 Adreno740 / QcomIris UMD → `System32` / `SysWOW64`
  3. 离线注册表：Vulkan ICD、OpenCL、`EnableLUA=0`、RunOnce 遥测
  4. `dism /English /Image:%TARGET%\ /Add-Driver /Driver:X:\drivers /Recurse /ForceUnsigned`
  5. `dism /Get-Drivers` 核对所有 INF 已进 DriverStore → 写 `WinShengPeDrivers.result` = `RESULT=OK`
  6. 运行我们加的 ESP 重建（`bcdboot` + `bcdedit` 标志）→ `wpeutil reboot`
- 结果在 WinPE staging 卷（winstage）根目录：`WinShengPeDrivers.log`、`WinShengPeDrivers.result`、`WinShengPeDism.log`。

#### ④ 重启后

- `boot_a` 仍是 kShimC-3OS（`fastboot boot` 不写分区），`current-slot a` → kShimC 菜单 → 选 **Windows** 回到桌面。
- 若 Windows 进不去：说明 ESP 重建没成功 → 再 `fastboot boot UEFI-sheng-16gb.img` 进 WinPE 手动 `bcdboot`。

#### ⑤ 收尾

- 想恢复 SHARKYCFG（已无用途）：重刷 `C:\sheng-work\slotapp\winstage_unixnu_menu.img` 即可（可选）。
- `boot_a` 全程未改，无需恢复。

### 4.4 回滚与风险

- **`fastboot erase winesp`（清空 ESP）是全流程最危险的一步**。ESP 里只有 Windows 的 `\EFI\Microsoft\Boot\*`、`\EFI\Boot\*` 等，清掉后靠 WinPE 的 `bcdboot` 重建。若 WinPE 启动失败 / 中途断电，设备会停在 WinPE 或进不了 Windows；此时重新 `fastboot boot UEFI-sheng-16gb.img`（ESP 仍为空 → WinPE）重来即可。
- 不动 `boot_a`（kShimC）、`boot_b`、`unixnu`（macOS）、GPT、`windata`（D: 数据盘）。
- 上游 `--update-drivers` 默认会顺手更新 UEFI（`--flash-uefi auto`）；本方案**不用**它，`fastboot boot` 的一次性 UEFI 不写任何分区。
- 若只是想在 Windows 里更新（无需 WinPE）：上游 `Update-OnTablet.bat` 支持 `-SkipUefi`，只跑 `pnputil /add-driver` + 复制 UMD/固件；可作为备选。

## 5. 本次 v2.1.4.2 的结论

- 本机 Windows 由 `v2.1.4.2-zh-split` 安装包安装；该包 `dist/` 与上游 v2.1.4.2 一致（仅 QcomBt7850 为本仓库的 2.1.10.0）→ **已处于 v2.1.4.2 驱动基线，无需再注入**。
- 本文流程用于 **v2.1.4.2 之后** 的上游更新。

## 6. 状态（2026-12-31 更新）

- [x] 上游 v2.1.4.2 包下载 & sha256 校验
- [x] 与本地 zh 包逐文件比对（964 文件，3 差异：QcomBt7850）
- [x] WinPE 离线注入脚本确认（`WinShengPeDrivers.cmd` 步骤）
- [x] 首次实机 WinPE 注入验证（2026-12-28，对齐 2026-12-28 桌面包）
- [x] v1.0.3 实机验证（2026-12-31）：WinPE 仅注入 Adreno740 2.19.44.0、NanosicKeyboard 2.8.5.0、QcomAudio 2.4.28.0、QcomCamera 4.4.18.0 四项；DISM `rc=0`，Windows 登录后 `pnputil /install` 绑定完成，活跃版本逐项核对一致。细节见 [21](21-v103-direct64.md)
