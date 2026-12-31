# 16 · 开机方案选择：官方 Sharky 原生菜单 / A/B 切槽 / kShimC

> 三种方案都围绕 **`boot_a`（和备用的 `boot_b`）里放什么** 展开，**同一时间只能生效一种**。
> 选型前先确认：上游基线版本、是否需要电脑切槽、是否要自定义菜单、是否保留回退槽。

---

## 0. 一键包（v1.0.3，已拆分为两个）

| 包 | 用途 | 大小 | sha256 |
|---|---|---|---|
| [sheng-boot-flasher-v1.0.3-zh.zip](https://github.com/zyc9512/sheng-windows/releases/tag/v1.0.3-zh-split/download/v1.0.3-zh-split/sheng-boot-flasher-v1.0.3-zh.zip) | **只换开机菜单**：官方 Sharky / kShimC，8/12/16 GB；kShimC-3OS 内嵌 v1.0.3 2026-12-30 UEFI 直启构建（64 MiB SGVR） | 216.4 MiB | `c7c5fc41f404949dcca47601ae2ecbc822e7b552b8d3c55f42281d6b9686c516` |
| [sheng-windows-installer-v1.0.3-zh.zip](https://github.com/zyc9512/sheng-windows/releases/tag/v1.0.3-zh-split/download/v1.0.3-zh-split/sheng-windows-installer-v1.0.3-zh.zip) | **只装/更新 Windows**：汉化入口 + v1.0.3 驱动/工具 + OEM 设备图 | 362.3 MiB | `d5754192cc95d381cef3a261521912cf0e51586fa796056ab8ea931335ff22e2` |

安装器流程（引导方案在单双系统之后，内存只问一次）：

```text
1) 操作：全新安装 / 更新驱动+UEFI / 恢复原厂安卓
2) 单双系统：双系统 / 单系统
3) 内存版本：8 / 12 / 16 GB
4) 引导方案：官方 Sharky 原生菜单 / 多系统 kShimC 菜单
5) 按提示选择 ISO
```

- v2.1.4.2 上游：USB HID 链路误复位修正、N-7 96 项 GPT 兼容、直供电触发、三种容量 UEFI + Adreno740 重编
- **指纹**：上游已修复（1.0.50.5，Engine 9,160 B 为有效 ARM64 PE），本包直接使用上游 `FpcFingerprint/`，不再用 1.0.46.0 覆盖
- **QcomBt7850 2.1.10.0**：合并自 `zyc9512/SharkyWoA-sheng` 的 `bt-v2.1.10.0`（CPU 占用修复）
- 自定义 GPT 兼容补丁（`windata`、winstage 10 GiB、userdata `0x2F3900`）与 OEM 注入保留
- UEFI：v1.0.3 为 `bdd677db…` / `b5b7ad47…` / `4138b4e4…`（启动镜像）及 `a7377408…` / `095336cb…` / `306cce92…`（FD）；kShimC-3OS 已内嵌 16 GB 直启构建（64 MiB SGVR），见 [21](21-v103-direct64.md)

---

## 1. 一张表看懂

| | **A. 官方 Sharky 原生菜单**（单槽 dualboot） | **B. 官方 Sharky + A/B 切槽** | **C. kShimC 多启动菜单** |
|---|---|---|---|
| 上游支持 | ✅ v1.6.0+ 官方（`BootShim.Dualboot.bin` + `patch_dualboot.py`） | ✅ 官方传统方式 | ⚠️ 本仓库改造（12） |
| `boot_a` 内容 | BootShim + 16 GB UEFI **单镜像** | 纯 UEFI 镜像 | kShimC 自定义镜像（含原厂内核 + UEFI 载荷） |
| 开机菜单 | Windows / HyperOS / FASTBOOT | 跟随活跃槽（UEFI 菜单） | Android / Windows（8 s 倒计时） |
| 切换 Android↔Windows | 菜单直接选 | `fastboot --set-active=a/b` 或 UEFI 菜单 | 菜单直接选 |
| 需要电脑 | ❌ | ✅（切槽） | ❌ |
| 升级方式 | `install.bat --update-drivers --flash-uefi dualboot`（原地） | `fastboot flash boot_a/b <UEFI>` | 重新构建 kShimC 镜像后刷 `boot_a` |
| HyperOS 是否被改 | 否（原厂内核保留在 shim 内） | 否 | 否（原厂内核作为菜单项） |
| 回退难度 | 低（菜单有 HyperOS） | 低（切槽） | 中（需保留原 boot 备份） |
| 大小 | ≈50 MB | ≈0.8 MB/槽 | ≈53 MB |
| 当前设备 | ✅ **正在使用** | 可选 | 曾验证 |

---

## 2. 方案 A：官方 Sharky 原生菜单（推荐）

### 原理

```
boot_a = BootShim.Dualboot.bin + patch 过的 HyperOS 头 + 16 GB UEFI FD
   │
   ├─ 选 Windows  → 跳转内嵌 UEFI → Windows Boot Manager
   ├─ 选 HyperOS  → 交回原厂内核（Android 正常启动）
   └─ 选 FASTBOOT → 进 fastboot
```

- shim 由上游 `patch_dualboot.py` 生成，`boot_a` 仍是合法 Android boot 镜像（保留原厂内核）
- UEFI 以 16 GB 静态表运行（v1.7.4 官方提供 `SILICIUM_UEFI_16GB.fd`）
- **HyperOS 侧无感知**，不会改分区、不会切槽

### 安装 / 升级

```bat
install.bat --update-drivers --ram 16 --flash-uefi dualboot --iso <Win11_ARM64.iso> --non-interactive
```

- `--flash-uefi dualboot`：WinPE 内原地重建 `boot_a`（先 dry-run 校验）
- 只更新驱动、不动引导：`--flash-uefi no`
- 平板本地更新：`Update-OnTablet.bat`（v1.7.4 自带，同样支持 dualboot）

### 验证

```bash
fastboot getvar current-slot            # a
python installer/patch_dualboot.py inspect boot_a.img
```

`inspect` 应输出 `kind=single-slot-dualboot`、`fd_size=0x300000`。

### 适用

- 日常双系统、不想每次切槽
- 需要保留官方升级路径（`--update-drivers` 一条命令）

---

## 3. ~~方案 B：官方 Sharky + A/B 切槽~~（已放弃，仅存档）

### 原理

```
boot_a = UEFI 镜像（16 GB FD + gpt 表）
boot_b = 备用（另一份 UEFI 或原厂 boot）
ABL 只引导活跃槽 → fastboot --set-active 切换
```

### 命令

```bash
# 切到 A（Windows 侧）
fastboot --set-active=a
fastboot reboot

# 切到 B（备用/安卓）
fastboot --set-active=b
fastboot reboot
```

槽内 UEFI 更新：

```bash
fastboot flash boot_a UEFI-sheng-16gb.img
fastboot flash boot_b UEFI-sheng-16gb.img
```

### 适用

- 想保留两个独立引导（一个 Windows、一个安卓/实验）
- 接受切槽需要电脑/另一台设备

### 风险

- 切槽后 ABL 只认活跃槽，忘记切回会以为"安卓丢"。见 [05](05-boot-chain.md)、[07](07-troubleshooting.md)

---

## 4. 方案 C：kShimC 多启动菜单

> 说明：**kShimC 与 kShimC-3OS 是同一个项目**（kShimC4sheng 的 sheng 版）。初版 kShimC 只支持 **Android + Windows 双系统**（8/12/16GB 三套镜像，`boot_kshimc_v1.7.4_<ram>.img`）；**kShimC-3OS** 是同一项目的**三系统扩展**（Android + macOS + Windows，仅 16GB，`boot_kshimc_3os_16gb.img`，图形菜单、第 3 项 Windows+图标、默认启动=上次启动的系统，见 §4.1）。

### 原理

```
boot_a = kShimC（自定义 shim，53 MiB）
   ├─ 内嵌原厂 HyperOS 内核（选 Android 时交回）
   ├─ 内嵌 BootShim + UEFI 载荷（选 Windows 时加载）
   └─ 8 s 倒计时菜单（默认 Android）
```

- 不依赖 ABL 切槽，`fastboot --set-active` 意义变小
- 菜单文字/超时/默认项可改（反编译 + 重编，见 [12](12-kshimc-menu.md)）
- 镜像需与上游 UEFI 同步升级（否则 UEFI 落后）

### 构建与刷入

```bash
# v1.7.4 已重建好（16 GB FD），直接刷：
fastboot flash boot_a boot_kshimc_v1.7.4.img
fastboot reboot

# 下载：https://github.com/zyc9521/sheng-windows/releases/download/kshimc-v1.7.4-16gb/boot_kshimc_v1.7.4.img
# 构建方法见 docs/12 §6.1
```

> 具体参数与反编译细节见 [12](12-kshimc-menu.md)；上游升级后需重新构建。

### 适用

- 不想依赖 A/B 切槽、要自定义菜单
- 能从 Windows 主机完成构建

### 代价

- 每次上游 UEFI 更新都要重建镜像
- 体积大（≈53 MB），`boot_a` 分区需足够（本机 128 MB）

---


### 4.1 kShimC 三系统扩展（kShimC-3OS，仅 16 GB）

与初版 kShimC 同一项目、同一套 kShimC runtime 的扩展版，只是换了打包内容与 UI/默认逻辑：

| 项 | 初版 kShimC | kShimC 三系统扩展（kShimC-3OS） |
|---|---|---|
| 菜单项 | Android / Windows | Android / macOS / Windows（图形 Atlas 菜单，8 s 倒计时） |
| 容量 | 8 / 12 / 16 GB | 仅 16 GB |
| 镜像 | `payloads\<ram>\boot_kshimc_v1.7.4_<ram>.img`（55,582,720 B） | `payloads\16gb\boot_kshimc_3os_16gb.img`（131,080,192 B，sha256 `8d483b05…bf95d990`） |
| macOS 项 | 无 | UniXNU `sheng-uefi`（内嵌 `UNXNFAT1` payload；需设备已有 `unixnu` 分区与 macOS 根镜像） |
| Windows 项 | Windows-only UEFI 载荷 | v1.0.3 16 GB UEFI（官方 `306cce92…`）改直启后构建 `f78c162a…`，64 MiB SGVR；菜单显示 **Windows** + Windows 图标（不再显示 Linux），选 Windows 直达系统 |
| 默认启动 | Android（固定） | **上次启动的系统**（SDAM 记录；无记录回退 Android） |
| 选择方式 | 音量键 + 电源键 | 同左（音量 +/- 选择，电源键确认） |

- 刷入：`INSTALL.bat` 菜单选 **3**（kShimC-3OS 三系统·16GB）→ 确认 YES → 写 `boot_a`；或 `fastboot flash boot_a boot_kshimc_3os_16gb.img`。
- 只写 `boot_a`，不动 GPT / `boot_b` / `unixnu` / Windows 分区。
- 回滚：刷回 `payloads\<ram>\boot_kshimc_v1.7.4_<ram>.img` 或 `boot_sharky_dualboot_<ram>.img`。

## 5. 怎么选（决策树）

```
需要「开机不用电脑就切 Android/Windows」？
├─ 是 → 要官方升级路径、少折腾？
│        ├─ 是 → A（官方单槽 dualboot，推荐）
│        └─ 否 → C（kShimC，自定义菜单）
└─ 否 → 想保留两个独立引导/回退槽？
         ├─ 是 → B（A/B 切槽）
         └─ 否 → A（最省事）
```

---

## 6. 方案间切换

> 本仓库提供一键切换脚本：**`scripts/switch-boot-mode.bat`**（PC 上运行，需 fastboot）
> 菜单：查看状态 / 切 A 槽 / 切 B 槽 / 刷 kShimC 到 boot_a / 刷任意镜像 / 官方 dualboot 更新 / 备份 boot。
> 脚本会在覆盖前尝试 `fastboot fetch` 备份 `boot_a`/`boot_b`，并要求输入 `YES` 确认。


> 切换前**备份当前 `boot_a`**：`fastboot flash boot_a` 会被覆盖。

```bash
# 备份
fastboot fetch boot_a boot_a.backup.img    # 或从已知镜像重建

# A → C
fastboot flash boot_a boot_kshimc.img
fastboot reboot

# C → A
install.bat --update-drivers --flash-uefi dualboot --ram 16 --iso <ISO> --non-interactive

# A/B 互切
fastboot --set-active=b
```

> `fastboot fetch` 并非所有 fastboot 版本支持；更稳妥的方式是保留当初刷入的镜像文件。

---

## 7. 当前设备状态（2026-12-31）

| 项 | 值 |
|---|---|
| 生效方案 | **C. kShimC-3OS 三系统扩展** |
| `boot_a` | kShimC-3OS（v1.0.3 16 GB UEFI 直启构建，64 MiB SGVR，无第二层菜单） |
| UEFI sha256 | `306cce921235a804ca1433c5b5515793e7f8a38ef0619d993c8c2c0a1bb2bed8`（官方 FD）；内嵌直启 FD `f78c162a292b3f6d131a04c5af61a3e20743ae19c75b5b0abd2adb4b6388fd6b` |
| 分区 | userdata 583.12 GiB / windata 250 GiB / winesp 300 MiB / winstage 10 GiB / win11 128 GiB |
| 驱动 | v1.0.3 桌面包（Adreno740 2.19.44.0 / NovatekTouch 2.4.16.0 / NanosicKeyboard 2.8.5.0 / QcomAudio 2.4.28.0 / QcomCamera 4.4.18.0 / FPC1553 1.0.50.6） |

---

## 8. 常见问题

| 问题 | 处理 |
|---|---|
| 菜单只有 HyperOS / FASTBOOT，没有 Windows | UEFI 认不到 ESP 里的 `bootmgfw.efi`；检查 winesp 是否被格、分区表是否被 GptGuard/UEFI "修复"过（见 07） |
| 选 Windows 又回菜单 | UEFI 载荷与 FD 不匹配（12 GB FD 配 16 GB 表）；重刷对应版本 |
| 升级后菜单消失 | `--flash-uefi no` 只更新驱动；引导需要 `dualboot` 或重新刷 kShimC |
| `Device Error` 全部 boot 失败 | LUN4 GPT 损坏，`fastboot flash partition:4 gpt_restore4_lun4.bin`（07） |

> **2026-12-16 重传**：安装器已修复「WinPE 无 `findstr.exe` 导致预检失败循环」并合并自定义 GPT 补丁（sha `55d58943b7b163efc59fd4c723ea3e8d34fa22d16ce511eadd1ec8cb5aae6d39`）；flasher 已修复 `Test-Path` / `fastboot fetch` 崩溃（sha `21f08bfbf20a136149ceb6fb2984b065101010164c3254302908e2eaae25e91c`）。
