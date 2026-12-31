# 08 · 只更新驱动（不重装系统）

上游每个版本除了 UEFI，还会更新 `dist/drivers` 下的签名驱动。典型例子是 **v1.1.2**：

> 修复：连接磁吸键盘并开机时，新插入充电器无法充电。

v1.1.2 相对 v1.1.0 只改了这些文件（UEFI 镜像**字节相同**）：

```
drivers/QcomAudio/{QcomAudio.sys,QcomAudio.inf,QcomAudio.cat}
drivers/NanosicKeyboard/{NanosicKeyboard.sys,NanosicKeyboard.inf,NanosicKeyboard.cat}
```

对应地，只更新驱动有两种做法。

## A. 在运行中的 Windows 里更新（最快）

1. 把新版驱动目录拷到平板（USB/MTP/网盘都行），例如 `C:\drv-v1.1.2\`
2. **管理员** PowerShell / cmd：

```cmd
certutil -addstore -f ROOT            C:\drv-v1.1.2\QcomAudio\winsheng_test.cer
certutil -addstore -f TrustedPublisher C:\drv-v1.1.2\QcomAudio\winsheng_test.cer

pnputil /add-driver C:\drv-v1.1.2\QcomAudio\QcomAudio.inf /install
pnputil /add-driver C:\drv-v1.1.2\NanosicKeyboard\NanosicKeyboard.inf /install
```

3. 重启（音频/充电相关的状态机需要重新初始化）。

检查是否生效：

```cmd
pnputil /enum-drivers | findstr /i "qcomaudio nanosic"
```

> 驱动是 `winsheng_test.cer` 签名的测试签名驱动，BCD 里已开 `testsigning`（安装时写入），
> 所以 `pnputil` 能装；若提示签名不受信任，先做上面两条 `certutil`。

回滚：`pnputil /delete-driver oemXX.inf /uninstall`（编号从 `pnputil /enum-drivers` 里找），
再从旧版安装包里把 `dist/drivers/...` 覆盖回去。

## B. 离线注入（系统进不去时的通用做法）

与上游 `install.sh --update-drivers` 等价，只是用 WinPE 手工做：

1. 进 WinPE（把 UEFI 写进 `boot_a` 时，菜单里选 Windows 进不去可用 `fastboot boot UEFI-*.img`）
2. WinPE 里：

```cmd
diskpart
  list volume
  select volume <WIN11 卷号>
  assign letter=W
exit

dism /English /Image:W:\ /ScratchDir:W:\WinSheng\PeScratch ^
     /Add-Driver /Driver:X:\drivers /Recurse /ForceUnsigned
```

3. 重启。

## C. 上游脚本（Linux/macOS 主机）

```bash
./installer/install.sh --update-drivers --ram 12
```

它会构建一个 ~650 MiB 的轻量 WinPE，离线更新 12 个驱动 + UMD + 固件，不动用户数据。

## 版本对照

| 上游版本 | UEFI 镜像 sha256（12gb） | 主要变化 |
|---|---|---|
| v1.0.2 | `587407f6…` | 首个 8GB/12GB 双镜像版本 |
| v1.1.0 | `7ddf35d3…` | 修 `0xc0000185`（ScsiDiskDxe 分片 2 MiB）、SMEM 402 动态内存表、安装器支持 `--flash-uefi` |
| v1.1.2 | `7ddf35d3…`（相同） | QcomAudio + NanosicKeyboard 驱动更新：磁吸键盘开机时插充电器不充电 |
| v1.1.10 | `d00a49aa…` | WCN7850 Wi-Fi `0x14B` 蓝屏修复（`RecoveryPolicy=4`、`pci.sys` GUID PM、36-bit DMA）、Adreno740/触摸/相机/传感器驱动更新、新增 `WinShengUefiFlash.exe` 与官方 `install.bat` |
| v1.1.16 | `12b5e477…` | 屏幕自动旋转（QcomAudio v2.3.3.0 + QcomSensors v2.2.5.0 的 QSH 加速度计）、Adreno740 x86 UMD 同步、QcomUsb 更新 |
| v1.1.17 | `12b5e477…` | **Adreno740.sys v2.15.0.0**：WDDM 2.7 `SupportSmoothRotation` + 四向 `RotationSupport`（3048×2032@120Hz 零拷贝 MDP9 直翻），修复设置里"显示方向"灰掉；**WCN7850 `0x1000007E` 蓝屏修复**（`EnableSecondaryStation=0`） |
| v1.2.3 | `11dedeff…` | **QcomIris v2.5.0.0** 硬解 B 帧 `DECODE_ORDER`（零软解回退）+ 非阻塞 FIFO；**NovatekTouch v2.4.1.0** 修 `GIC_SPI 357` 中断被 HAL 永久屏蔽；**Adreno740 v2.16.5.0** GPU 抢占死锁（0.5s 闪屏）+ Turnip `iview` 空指针；驱动更新自动重启 |
| v1.4.0 | `11dedeff…` | **SM8550Perf v2.2.2.0**：GIC-600 MSI SPI 卡死自愈（`sm8550_gic_msi_heal_stuck`，Wi-Fi 高负载断流/硬重启根因）；**NanosicKeyboard v2.6.3.0**：WDM 总线 + `NANO8030\SLATE\0`，原生平板模式/自动触控键盘；**NovatekTouch v2.4.4.0** 拖动断触；**Adreno740 v2.17.2.0** + Mesa 零 Blit 交换链；全量驱动日志 64 KB 上限 |
| v1.5.3 | `11dedeff…` | **Adreno740-D3D11-DXVK**：UMA 多进程 GPU 内存块膨胀修复（32 MiB device / 16 MiB mapped 分块，-66%~-71% 稳态；`Trim()`/`TrimResidencySet`），120 Hz 桌面/浏览器稳帧 |
| v1.6.0 | `05d30365…` | **DPU 9.0 四层 MPO3 + Dual-LM Source Split + 硬件 iFlip**（`MaxOverlayPlanes=4`, `FlipIndependent=1`）、根治 120 Hz 白条闪烁与 VBlank Latch 误判；**官方单槽双系统**（BootShim.Dualboot）；Mesa Turnip 零 Blit |
| v1.7.1 | `05d30365…` | 新增 **WinShengGptGuard** 磁盘过滤驱动（保护 GPT）+ `SM8550Perf v2.3.0.0`；14 个自签驱动统一 `CN=WinShengTest2026` 签名 |
| v1.7.2 | `05d30365…` | **Adreno740 v2.18.1.0** 修外接 DP 随机闪屏/拉伸（`a740_disp_present_matches_target()` 双 Target 守卫）；**NovatekTouch v2.4.7.0** 原生 HID 橡皮擦（`Invert 0x3C`/`Eraser 0x45`）+ 悬浮防抖 + 侧键防连发；**NanosicKeyboard** 修平板模式 2 秒回弹 |
| v1.7.4 | `66404f54…` | **官方 16 GB 内存 UEFI**（`SILICIUM_UEFI_16GB.fd` / `UEFI-sheng-16gb.img`，含 8/12/16 GB 自动识别）；`ShengSurfaceMode.exe` 修托盘切换分辨率后缩小；15 个签名驱动 `pnputil` 全量更新；单槽双系统 `--flash-uefi dualboot` 原地升级 |
| v1.8.0 | `66404f54…` | **DXVA AV1 硬解**（Iris v3 VPU，D3D11 DXVA AV1 Profile0 8/10-bit + OBU 合成器，B 站多层 GOP 花屏修复，Edge AV1 CPU 72-99% → 13-18%）；**Vulkan 零拷贝 Present-Only WSI**（无 VSync 帧节奏修正）；`Adreno740` 2.18.5.0；推荐平板内 `Update-OnTablet.bat` |
| v1.8.1 | `66404f54…` | `install.bat` 管理员检测修复（`call :check_is_admin`）；`generate_payload.py` 更新并重新汉化；UEFI 与 v1.8.0 字节一致；推荐平板内 `Update-OnTablet.bat` 升级 |
| v1.9.2 | `66404f54…` | 内置官方 platform-tools r37.0.4；`M80pKeys.sys` 替换笔侧键过滤（纯 WDM 下滤，去全局键盘钩子）；新增 `--action restore-android`（恢复原厂安卓 GPT）；UEFI 未变；**指纹 1.0.49 Engine 仍损坏 → 本仓库保持 1.0.46.0** |
| v1.9.2-hotfix2 | `66404f54…` | `restore_android.py` 补全非 LUN0 分区名（`xbl_sc_logs` 等）并逐 LUN 校验 `last_parti`；`gen_dual_gpt.py` 支持多套 stock Disk GUID；UEFI 未变；指纹 1.0.49 仍损坏（8,648 B）→ 保持 1.0.46.0 |
| v1.9.2-hotfix3 | `66404f54…` | WinPE 部署修复（`--fix-disk` after set-id/rescan、DISM ScratchDir/LogPath 移出内存盘、移除 wpeinit）；`findstr` 缺失预检修复；NanosicKeyboard 2.8.3.0、NovatekTouch、ShengControlCenter 288Hz；**指纹 1.0.49 仍损坏 → 保持 1.0.46.0** |
| v2.1.4.2 | `f6e58f04…` | USB HID 误复位修正；N-7 96 项 GPT；三种 UEFI + Adreno740 重编；CPU 反馈/Android USB；**指纹改用上游 1.0.50.5**；合并 QcomBt7850 2.1.10.0 |
| 2026-12-28 桌面包 | `f08e3842…` | 新版 SMBIOS 板载设备/内存/面板信息（仅 `SmBiosTableDxe` 变化）；12 GB FD `f08e3842…`、16 GB FD `60f76d40…`；**kShimC-3OS 已内嵌 16 GB 新版 UEFI**，见 [20](20-uefi-kshimc3os-merge.md) |
| v1.0.3（2026-12-30） | `095336cb…` | Adreno740 **2.19.44.0**、NanosicKeyboard **2.8.5.0**、QcomAudio **2.4.28.0**、QcomCamera **4.4.18.0**；12 GB FD `095336cb…`、16 GB FD `306cce92…`；**SGVR 改为 64 MiB**，kShimC-3OS 已内嵌无第二层菜单的直启构建，见 [21](21-v103-direct64.md) |

本仓库的 16GB 合并镜像：
v1.1.0 / v1.1.2 → `4918fd74…`，v1.1.10 → `6d647f9e…`。

## D. v1.1.10 的 Wi-Fi `0x14B` 修复（重点）

如果你已经装过 v1.1.9 / v1.1.10-pre，**不需要重下 123 MiB 整包**，上游单独提供了
[`FixWcn7850PciePm.ps1`](https://github.com/SharkyWoA/SharkyWoA-sheng/releases/download/v1.1.10/FixWcn7850PciePm.ps1)。

在平板**管理员 PowerShell**里跑一次并重启：

```powershell
powershell -ExecutionPolicy Bypass -File .\FixWcn7850PciePm.ps1
```

它做的事（来自上游说明）：

- `RecoveryPolicy` 从 `1`（直接 `KeBugCheckEx(0x14B)`）改成 **`4`**（`WdfDeviceFailedAttemptRestart`，软重启网卡，不蓝屏）
- 在 `pci.sys` 真实 GUID 子键 `Device Parameters\e5b3b5ac-9725-4f78-963f-03dfb1d828c7` 下写
  `ASPMOptIn=0` / `ASPMOptOut=1` / `D3ColdSupported=0` / `RecoveryDisabled=1`
- `PCIEPolicy=1`，关掉 `S0D3ColdEnable` / `S0IdleEnable` / `LowPowerListenEnable` / `D3TimingOpEnable` 等
- `powercfg` 无线节能 AC+DC 设为 0，`Set-NetAdapterPowerManagement` 关选择性挂起/WoWLAN
- `DmaAddressWidth=36`、`NumOfMapRegisters=64`、`RxBufferBudget=4096`，**保留 Wi-Fi 7 (802.11be)**

> 我们的机器是 v1.1.2 驱动基线，**必须**先走 A/B 更新驱动（QcomWcn7850 及其配套），
> 再跑这个脚本；只跑脚本而驱动是旧版的话部分键值不生效。

## E. v1.1.10 起有官方 Windows 安装器

v1.1.10 的包里新增了 `installer/install.bat`，可以直接在 Windows 上双击，
选择「更新所有驱动 + UEFI」。本仓库 `docs/01` 里那套 MSYS2/Python 手工工具链，
只在我们当时（v1.1.0，还没有 install.bat）才有必要。
