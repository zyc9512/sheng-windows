# 18 · 已知问题（v1.9.0 暂不同步）

> 状态：v1.9.2 已同步，但 **1.0.49 指纹引擎仍损坏**（8,664 B）→ 本仓库跳过该驱动，保留 **v1.0.46.0**；Settings 设备图已通过 STEP5H_OEMINFO 自动修复。
>
> v1.9.2-hotfix2 仍未修复：`FpcFingerprint/WinShengFpcEngine.dll` = **8,648 B**（应为 ≈191 KB）。

## 1. 指纹驱动 1.0.49：`WinShengFpcEngine.dll` 损坏

| 项 | 内容 |
|---|---|
| 现象 | 生物识别服务事件 `1100` 持续失败；Windows Hello 不可用 |
| 直接原因 | 1.0.49 驱动包内 `WinShengFpcEngine.dll` 仅 **8,664 字节**（正常约 191 KB） |
| 加载错误 | `0x800700C1` = `ERROR_BAD_EXE_FORMAT`（不是合法 PE/ARM64） |
| 性质 | 打包/构建错误，非硬件故障 |
| 影响 | v1.9.0 安装包的指纹驱动不可用 |

### 规避（本仓库做法）

- **不随 v1.9.0 升级 `dist/drivers/FpcFingerprint/`**；保留 v1.0.46.0（`WinShengFpcEngine.dll` = 191,392 B，sha256 `01addc6c…`）
- 如果已装 1.0.49：把 1.0.46.0 的 `WinShengFpcEngine.dll` 复制回
  `C:\Windows\System32\WinBioPlugins\`，再 `net stop WbioSrvc && net start WbioSrvc`
- 校验脚本：`scripts/verify-fpc-driver.ps1`（检查文件大小与 PE 头）

### 判断标准

```
WinShengFpcEngine.dll ≥ 100 KB 且 前两字节为 'MZ'  → 正常
否则 → 视为损坏，跳过或替换
```

## 2. 通用 PC 镜像缺少 Settings 主页设备图片

| 项 | 内容 |
|---|---|
| 现象 | 设置 → 系统 → 关于，设备图片为空/黑色位图 |
| 原因 | 镜像是**通用 PC 镜像**，未带本机型 OEM 资源：无 `OEMInformation\Logo`，也无设备 DMR 包 |
| 性质 | **镜像层资源缺失**，与硬件/驱动无关，不影响功能 |

### 可选修复

1. 注册表方式（最简单）：把一张 BMP 放到 `C:\Windows\System32\oem\sheng.bmp`，再写：

   ```powershell
   $k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation'
   New-Item $k -Force | Out-Null
   Set-ItemProperty $k Manufacturer 'Xiaomi'
   Set-ItemProperty $k Model 'Xiaomi Pad 6S Pro 12.4'
   Set-ItemProperty $k Logo 'C:\Windows\System32\oem\sheng.bmp'
   ```

2. DMR 包方式（正规但复杂）：需要制作 `DeviceMetadata` 包并放入
   `C:\ProgramData\Microsoft\Windows\DeviceMetadataStore`，本仓库暂不提供。

> 该问题只影响「关于」页的配图，不列入同步阻塞项。


### 本仓库已自动处理（v1.8.1 安装包起）

`installer-pack/scripts/WinShengInit.ps1` 新增 **STEP5H_OEMINFO**：首次开机/更新时

1. 生成 `C:\Windows\System32\oem\sheng.bmp`（400×200，渐变底 + 机型文字）
2. 写入 `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\OEMInformation`
   （`Manufacturer` / `Model` / `Logo` / `SupportHours`）

- 日志：`C:\WinSheng\logs\` 中出现 `STEP5H_OEMINFO_OK`
- **禁用方法**：创建空文件 `C:\WinSheng\oem_info.disable` 后再运行安装/更新，该步骤会跳过
- 已存在的 `sheng.bmp` 不会被覆盖（想换图请先删除再更新）

> 安装包 sha256 已更新为 `433ee05397ea48638ad80ef85ce70b06c4fbc0c07b823bbfe587ac9929d849c7`。

## 3. 同步策略（写入 playbook）

- 上游发布后先看指纹驱动：`FpcFingerprint/WinShengFpcEngine.dll` 大小是否正常
- 若异常：本次同步 **跳过该驱动目录**（保留上一版可用驱动），其余正常同步
- 若镜像仍为通用 PC 镜像：Settings 配图缺失按 §2 处理，不作为阻塞

## 4. 自定义 GPT（windata 扩容机型）兼容补丁（2026-12-16）

v1.9.2 起安装器的 geometry 校验假设官方分区布局，本机（userdata 583 GiB + windata 250 GiB，
winstage 10 GiB，userdata 起点 0x2F3900）会被拒绝。已在安装包内做最小放宽：

| 文件 | 修改 |
|---|---|
| `installer/restore_android.py` | 允许大分区名 `windata` / `xbl_sc_logs` |
| `installer/gen_dual_gpt.py` | winstage 允许 9 GiB **或 10 GiB**；放开 userdata 结束 LBA 256 扇区对齐检查（量产机起点 0x2F3900） |

> 仅影响 update-drivers 时的布局校验（不重新分区）；官方标准机型不受影响。
> 安装包已重传：sha256 `d99839cacbb07d584334665b267cc0c1e56e08fa5547381d94bb33a3f892f38d`。


## 5. 引导刷入包脚本修复（2026-12-16，v1.9.2-hotfix2 重传）

> 下表是历史行为。v1.0.3 引导包已于 2027-01-01 再次修正路径和备份异常。现版**不会在备份失败后自动继续**，详见 [引导脚本](../flasher/README.md)。

| 问题 | 根因 | 修复 |
|---|---|---|
| `Test-Path : 路径中具有非法字符` | `INSTALL.bat` 的 `-Root "%~dp0"` 尾部 `\"` 转义引号，PowerShell 收到带 `"` 的根目录 | `INSTALL.bat` 不再传 `-Root`（脚本用 `$PSScriptRoot`）；`install-boot.ps1` 增加 `$Root.Trim().Trim('"').TrimEnd('\')` |
| 备份步骤直接崩 | 设备不支持 `fastboot fetch`（`Unable to get max-fetch-size`），stderr 在 `ErrorActionPreference=Stop` 下变成终止异常 | `Backup()` 改为尽力而为（失败只警告，继续刷写） |
| `fastboot getvar` / `reboot` 抛红字 | fastboot 把 `Finished. Total time` 写到 stderr | 新增 `Invoke-Fb` 包装，统一不抛异常、按退出码判断 |
| 重定向输入时菜单死循环 | `Read-Host` 在 EOF 返回空 | 菜单循环加 `IsInputRedirected` EOF 保护 |

- `README.txt` payload 名更正：`boot_kshimc_v1.7.4_<ram>.img`（原文误写 v1.9.2-hotfix2）
- 新 `sheng-boot-flasher-v1.9.2-hotfix2-zh.zip` sha256：
  `21f08bfbf20a136149ceb6fb2984b065101010164c3254302908e2eaae25e91c`（137,377,493 B）
- 实机验证：16GB → kShimC 镜像刷入 `boot_a` 成功（sha256 `2afb5c86…` 校验通过）

## 6. WinPE 预检失败循环（2026-12-16 定位并修复）

| 项 | 内容 |
|---|---|
| 现象 | 进 WinPE 后 3–11 秒报 `Partition layout / identity preflight FAILED on Disk 0` 并重启；因 `WinShengPeDrivers.id` 仍在 winstage，UEFI 又进 WinPE → **无限循环** |
| 根因 | **WinPE 镜像里没有 `findstr.exe`**。`generate_payload.py` 生成的预检脚本用 `findstr /r /x "[A-WY-Z]:"` 校验盘符 → `ERRORLEVEL=9009` → `goto :preflight_abort` |
| 修复 | 移除 `generate_payload.py` 中全部 `findstr`：`_pe_find_volume` 改 cmd 内建检查（冒号位置/长度/非 `X:`）；单系统 helper 去掉 `findstr /n` |
| 验证 | `verify-part` 三条实际均 rc=0（分区大小在允许范围内），真正卡住的是 `findstr` 那一步 |
| 影响包 | `sheng-windows-installer-v1.9.2-hotfix2-zh.zip` 已重传，sha256 `55d58943b7b163efc59fd4c723ea3e8d34fa22d16ce511eadd1ec8cb5aae6d39` |

### 自定义 GPT 兼容（本机，详见 `docs/02`）
- `restore_android.py`：允许 `windata`
- `gen_dual_gpt.py`：winstage 允许 10 GiB；userdata 对齐放宽（`0x2F3900`）
- 源码已纳入仓库 `installer/` 与 `flasher/` 目录（每次同步沿用）

## 7. v1.9.2-hotfix3 同步记录（2026-12-18）

上游 hotfix3 变更（已合并）：
- `generate_payload.py`：WinPE 部署第 3 步黑屏进 9008 修复（#65）—— 每次 `diskpart set-id/rescan` 后加 `WinShengGptFix --fix-disk`；DISM `ScratchDir`/`LogPath` 移到 `%SRC%`/`WIN_DRV\WinSheng\PeScratch`，不占 32 MiB WinPE 内存盘；`_pe_find_volume` 改用 for 循环（#61，不再依赖 `findstr`）
- `WinShengGptFix.exe` 卷/盘探测容错（#61）
- NanosicKeyboard v2.8.3.0、NovatekTouch、ShengControlCenter（可选 288 Hz 触摸板平滑）

本仓库保留项：
- **指纹方案（上次合并）**：hotfix3 的 `FpcFingerprint/WinShengFpcEngine.dll` 仍为损坏的 1.0.49（8,6xx B）→ 整目录覆盖为 **v1.0.46.0**（Engine `191448` B），由 `WinShengInit.ps1` STEP5G_FPC 自动安装
- 自定义 GPT 补丁（`restore_android.py` 允许 `windata`；`gen_dual_gpt.py` winstage 允许 10 GiB、userdata 对齐放宽）
- `generate_payload.py`：在我们维护版（汉化 + no-findstr）上叠加 hotfix3 全部上游修改，生成脚本中 `findstr` 仍为 **0**（顺手清掉上游残留的单系统 `findstr /n`）
- OEM 设备图注入 STEP5H_OEMINFO 保留

重传包：
- `sheng-windows-installer-v1.9.2-hotfix3-zh.zip`：`e29847790902ad5fda8524da2f528aaabbc48de05b963574aebd1ac4f93e44ef`
- `sheng-boot-flasher-v1.9.2-hotfix3-zh.zip`：`16f14eb915b7ef209a177205a8258a6ac83a72d6ddd467e67d3db824637e7d4a`

## 8. v2.1.4.2 同步记录（2026-12-25 / 12-26 修正指纹）

- 上游 v2.1.4.2：USB HID 链路误复位修正、小米 N-7 96 项 GPT、直供电触发；三容量 UEFI 与 Adreno740 重编；CPU 反馈 / Android USB
- 合并 `zyc9512/SharkyWoA-sheng` 的 `bt-v2.1.10.0`：`QcomBt7850` 2.1.7.0 → **2.1.10.0**（证据门控自旋 + 占空比封顶）
- **指纹（2026-12-26 修正）**：上游 1.0.50.5 已修复（`WinShengFpcEngine.dll` 9,160 B 是有效 ARM64 PE）；改为正常合并上游 `FpcFingerprint/`，停用 1.0.46.0 覆盖
- 自定义 GPT 补丁（`windata`/winstage 10 GiB/userdata `0x2F3900`）与 OEM STEP5H_OEMINFO 保留
- UEFI 更新：`e732a160…`/`f6e58f04…`/`f992e776…`；kShimC payload 仍是旧 Windows-only FD（`1c8afc2e…`）
- 重传：`sheng-windows-installer-v2.1.4.2-zh.zip` sha256 `051271905d3198a8a045d7edf13330cbb755e977a55be9bc17625d953269fba9`；`sheng-boot-flasher-v2.1.4.2-zh.zip` sha256 `8ed96144e76d6339778ddb7809c1d16fe8adce8df1b1c9886b68c9d880ffdc49`
