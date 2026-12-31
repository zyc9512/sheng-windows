# sheng-windows

小米平板 6S Pro 12.4（`sheng` / SM8550 / 骁龙 8 Gen 2 / 16 GB / 1 TB UFS）运行
**Windows 11 ARM64 26H2** 的完整实践仓库：一键安装、开机方案选择、驱动/UEFI 升级、故障排查。

上游工程：[`SharkyWoA/SharkyWoA-sheng`](https://github.com/SharkyWoA/SharkyWoA-sheng)（UEFI / 驱动 / 一键安装器，AGPL-3.0）
当前对齐基线：**v1.0.3（驱动/安装器）+ 2026-12-30 UEFI（kShimC-3OS，64 MiB SGVR）**

> ⚠️ 会改写 GPT、`boot_a`、`userdata`，**数据不可恢复**，先备份。
> 仅供学习交流，风险自负；请勿转载上游文件到国内网盘/酷安。

---

## 🚦 第一步：选开机方案

三种方案**互斥占用 `boot_a`**（同一时间只能存在一种），详见 **[docs/16 · 开机方案选择](docs/16-boot-options.md)**：

| 方案 | 菜单 | 切换方式 | 适合 |
|---|---|---|---|
| **官方 Sharky 原生菜单**（推荐，当前形态） | Windows / HyperOS / FASTBOOT | 菜单里直接选，无需电脑 | 日常双系统，单槽 dualboot（v1.6.0+） |
| **官方 Sharky + A/B 切槽** | 传统双槽，菜单跟随活跃槽 | `fastboot --set-active=a/b` | 需要两套独立引导、保留回退槽 |
| **kShimC 多启动**（同一项目：初版双系统 / 三系统扩展·16GB） | 初版：Android / Windows（8 s 倒计时）；三系统扩展：Android / macOS / Windows（默认=上次启动） | 菜单直接选，无需电脑 | 不想依赖 A/B 切槽、要自定义菜单 / 三系统 |

```
                 ┌─ 官方单槽 dualboot（BootShim.Dualboot + patch_dualboot.py）→ boot_a 内嵌 UEFI
 boot_a 放什么 ──┼─ 官方 A/B（UEFI 写槽 + fastboot --set-active）             → 两槽互备
                 └─ kShimC（同一项目；自定义 shim + 原厂内核 + UEFI 载荷）    → 自绘菜单（初版双系统 / 三系统扩展）
```

---

## 📂 仓库结构

```
docs/
  00-index.md            总索引（按目标分流）
  01-environment.md      主机环境与工具链
  02-partition-layout.md GPT / 分区布局（含当前本机 583 GiB + 250 GiB 布局）
  03-build-payload.md    ISO → winstage 载荷
  04-flash.md            刷写顺序与命令
  05-boot-chain.md       官方 A/B 切槽方案
  06-16gb-uefi.md        16 GB 内存映射（v1.7.4 起官方已支持）
  07-troubleshooting.md  故障排查
  08-driver-update.md    驱动 / UEFI 升级与版本表
  09-upstream-official-flow.md  官方一键安装器流程
  10-upstream-repos.md   上游仓库索引
  11-maintenance.md      上游更新维护流程
  12-kshimc-menu.md      kShimC 菜单改造（反编译 + 重编）
  13-upstream-proposal.md 待提交上游的 issue/PR 草稿
  14-video-stack.md      Android/Windows 解码栈差异
  15-fingerprint.md      FPC1553 指纹驱动（已合并 + 固件内置）
  16-boot-options.md     ★ 三种开机方案对比与选择
scripts/                 可运行脚本（GPT、16GB 合并、切槽 .bat、build_kshimc.py、switch-boot-mode）
patches/                 16GB 合并、跳过 Sharky 菜单、DXVK 旋转等补丁
tools/                   GPU 视频处理器测试工具
```

---

## 🖥 本机当前形态（2026-12-12 实测）

| 项 | 值 |
|---|---|
| 型号 | Xiaomi Pad 6S Pro 12.4（`24018RPACC`） |
| SoC / 内存 | SM8550 / 16 GB LPDDR5X |
| 存储 | 1 TB UFS 4.0，4096 B 逻辑扇区 |
| Android | HyperOS `OS4.0.2.0.XPYCNXM` |
| 引导 | **官方单槽 dualboot**（`BootShim.Dualboot` + 16 GB UEFI，`boot_a`） |
| 分区 | userdata **583.12 GiB** + windata **250 GiB** + winesp 300 MiB + winstage 10 GiB + win11 128 GiB |
| 驱动 | v1.7.4（Adreno740 2.18.1.0 / NovatekTouch 2.4.7.0 / GptGuard / FPC1553 指纹） |
| Windows 内存识别 | ≈15 GB |

---

## ⚡ 常见任务速查

| 我要… | 文档 |
|---|---|
| 第一次装 Windows（保留安卓） | [09 官方一键安装器](docs/09-upstream-official-flow.md) |
| 升级到上游新版本（驱动 + UEFI） | [11 维护](docs/11-maintenance.md) / [08 版本表](docs/08-driver-update.md) |
| 在三种开机方案之间选择/切换 | **[16 开机方案](docs/16-boot-options.md)** |
| 用 kShimC 自定义菜单 | [12 kShimC](docs/12-kshimc-menu.md) |
| A/B 切槽 / 回退 | [05 引导链](docs/05-boot-chain.md) |
| **一键切换开机方案（A/B/C）** | `scripts/switch-boot-mode.bat`（见 [16](docs/16-boot-options.md) §6） |
| **只换开机菜单**（官方 Sharky / kShimC：初版 Android+Windows 双系统 8/12/16GB，kShimC 三系统扩展 Android+macOS+Windows 16GB） | [https://github.com/zyc9512/sheng-windows/releases/tag/v1.0.3-zh-split-r1](https://github.com/zyc9512/sheng-windows/releases/tag/v1.0.3-zh-split-r1) → `sheng-boot-flasher-v1.0.3-zh.zip` |
| **装/更新 Windows**（汉化安装器，含 Python/fastboot） | [https://github.com/zyc9512/sheng-windows/releases/tag/v1.0.3-zh-split-r1](https://github.com/zyc9512/sheng-windows/releases/tag/v1.0.3-zh-split-r1) → `sheng-windows-installer-v1.0.3-zh.zip` |
| 指纹（Windows Hello） | [15 指纹](docs/15-fingerprint.md) |
| 只装指纹驱动（不影响其他） | [15 · 独立安装包](docs/15-fingerprint.md) |
| 出问题（蓝屏/Device Error/回滚） | [07 排障](docs/07-troubleshooting.md) |

---

## 🧭 UEFI 版本对齐（v1.0.3 / 2026-12-30）

| 文件 | sha256 |
|---|---|
| `UEFI-sheng-12gb.img` | `b5b7ad471604847f030ba1ba7818f27a03fa71882fd9475d337500c54b5d382a` |
| `SILICIUM_UEFI_12GB.fd` | `095336cb790ddbaa91314e4e1c11a101f5642136b2042139c380fa2e1b2ffce4` |
| `UEFI-sheng-16gb.img`（官方） | `4138b4e4606a7aaf150777054cf2f0bb515e73e1d64f04e34a859fa3b3a6ca95` |
| `SILICIUM_UEFI_16GB.fd`（官方） | `306cce921235a804ca1433c5b5515793e7f8a38ef0619d993c8c2c0a1bb2bed8` |
| `BootShim.Dualboot.bin` | `e73bbbf42dfb2f310af0f3865786828ea5226c08b94d073600822c677ddfffa5` |
| `fpcsheng.elf`（指纹固件） | `4ea53ef678132a0114b6c1d276b8d526fff4ba0d9f7bb798505477984b70d88b` |

> kShimC-3OS 的 Windows 载荷已内嵌本版 16 GB UEFI 的直启构建（`direct103-64.fd`，sha256 `f78c162a…`），已去掉第二层菜单并保留 64 MiB SGVR；构建/校验记录见 [20](docs/20-uefi-kshimc3os-merge.md) 与 [21](docs/21-v103-direct64.md)。

---

## 🩹 已知坑（节选）

| 现象 | 根因 | 处理 |
|---|---|---|
| WinPE `0xc0000185` | 旧 UEFI ScsiDiskDxe bounce buffer | 升级 v1.1.0+ |
| 装完重启回安卓 | UEFI 只是 `fastboot boot` 临时加载 | 写进 boot 槽或换用 kShimC/官方 dualboot |
| 只认到 ~10.9 GB 内存 | 用了 12 GB 静态表 | v1.7.4 官方 16 GB FD，或 [06](docs/06-16gb-uefi.md) |
| 菜单选 HyperOS 后 Device Error | 旧版 UEFI 写坏 LUN4 GPT | v1.1.16+；`fastboot flash partition:4 <备份>` |
| Wi-Fi 大流量蓝屏 `0x14B` | WCN7850 RecoveryPolicy | v1.1.10+ |
| 指纹装不上 | 缺 `fpcsheng.elf` / testsigning 关 | [15](docs/15-fingerprint.md) |

---

## 许可

- 文档与脚本：MIT（注明来源者除外）
- `patches/` 针对上游 AGPL-3.0 工程，按 AGPL-3.0 分发
- 上游分发声明：**请勿转载到酷安 / 国内网盘**
- 不提供任何微软 ISO
