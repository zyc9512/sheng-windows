# 00 · 总索引

本仓库记录 **小米平板 6S Pro 12.4（`sheng` / SM8550 / 16 GB / 1 TB / HyperOS OS4.0.2.0）**
运行 **Windows 11 ARM64 26H2** 的完整流程、脚本与踩坑。

- 上游工程：[`SharkyWoA/SharkyWoA-sheng`](https://github.com/SharkyWoA/SharkyWoA-sheng)（UEFI / 驱动 / 一键安装器，AGPL-3.0）
- 当前对齐基线：**v1.0.3（驱动/安装器）+ 2026-12-30 UEFI（kShimC-3OS，64 MiB SGVR）**
- 本仓库补充：无 Linux/macOS 主机实操、16 GB 内存映射历史方案、三种开机方案对比、指纹驱动、故障排查

---

## 1. 按目标分流

| 目标 | 入口 |
|---|---|
| **选开机方案**（官方菜单 / A/B 切槽 / kShimC） | **[16 开机方案选择](16-boot-options.md)** |
| 第一次装 Windows（保留安卓） | [09 官方一键安装器](09-upstream-official-flow.md) |
| 已装好，升级上游版本（驱动 + UEFI） | [11 维护](11-maintenance.md) · [08 版本表](08-driver-update.md) |
| 16 GB 机型说明（历史方案） | [06 16GB UEFI](06-16gb-uefi.md) |
| 自定义开机菜单 | [12 kShimC](12-kshimc-menu.md) |
| A/B 切槽与回退 | [05 引导链](05-boot-chain.md) |
| 指纹 / Windows Hello | [15 指纹](15-fingerprint.md) |
| 从零理解原理 | [01](01-environment.md) → [02](02-partition-layout.md) → [03](03-build-payload.md) → [04](04-flash.md) |
| 出问题 | [07 故障排查](07-troubleshooting.md) |

---

## 2. 三条主线

```text
A. 全新安装
   解锁 → 官方 installer → WinPE 装 Windows → bcdboot 建 ESP → 选开机方案（16）

B. 日常维护（不动 Windows 分区）
   上游发版 → 下载 installer → install.bat --update-drivers --flash-uefi <方案> → 验证 → 更新 CHANGELOG

C. 引导方案
   官方单槽 dualboot（A） / A-B 切槽（B） / kShimC 菜单（C） —— 详见 16
```

---

## 3. 文档清单

| # | 文档 | 用途 | 状态 |
|---|---|---|---|
| 01 | [environment](01-environment.md) | 主机环境与工具链 | ✅ |
| 02 | [partition-layout](02-partition-layout.md) | GPT 读取、分区布局（含当前 583+250 GiB） | ✅ |
| 03 | [build-payload](03-build-payload.md) | ISO → `winstage` 载荷 | ✅ |
| 04 | [flash](04-flash.md) | 刷写顺序与命令 | ✅ |
| 05 | [boot-chain](05-boot-chain.md) | 官方 A/B 切槽方案 | ✅ |
| 06 | [16gb-uefi](06-16gb-uefi.md) | 16 GB 内存映射（历史合并方案 + v1.7.4 官方版） | ✅ |
| 07 | [troubleshooting](07-troubleshooting.md) | 蓝屏 / Device Error / GPT 回滚 | ✅ |
| 08 | [driver-update](08-driver-update.md) | 驱动升级与各版本对照表 | ✅ |
| 09 | [upstream-official-flow](09-upstream-official-flow.md) | 官方安装器参数与流程 | ✅ |
| 10 | [upstream-repos](10-upstream-repos.md) | 上游仓库索引 | ✅ |
| 11 | [maintenance](11-maintenance.md) | 上游更新 → 合并 → 刷入 → 提交 | ✅ |
| 12 | [kshimc-menu](12-kshimc-menu.md) | kShimC 菜单改造（反编译 + 重编） | ✅ 实机验证 |
| 13 | [upstream-proposal](13-upstream-proposal.md) | 待提交上游的 issue/PR 草稿 | 📝 |
| 14 | [video-stack](14-video-stack.md) | Android/Windows 解码栈差异 | ✅ |
| 15 | [fingerprint](15-fingerprint.md) | FPC1553 指纹驱动 v1.0.46.0（已合并 + 固件内置 + 独立包） | ✅ 实机验证 |
| 16 | [boot-options](16-boot-options.md) | **三种开机方案对比、选择、切换** | ✅ |
| 17 | [sync-playbook](17-sync-playbook.md) | 上游同步标准流程（含仓库排版刷新） | ✅ |
| 18 | [known-issues](18-known-issues.md) | 已知问题（v1.9.0 暂缓：指纹 DLL 损坏 / Settings 配图缺失） | 📝 |
| 19 | [winpe-offline-driver-sync](19-winpe-offline-driver-sync.md) | 上游驱动同步：WinPE 离线注入（kShimC 三系统版） | 📝 方案 |
| 20 | [uefi-kshimc3os-merge](20-uefi-kshimc3os-merge.md) | kShimC-3OS 合并 2026-12-28 版 UEFI | ✅ 实机验证 |
| 21 | [v103-direct64](21-v103-direct64.md) | v1.0.3 驱动 + 2026-12-30 UEFI 直启构建（64 MiB SGVR） | ✅ 实机验证 |

---

## 4. UEFI 版本对齐（v1.0.3 / 2026-12-30）

| 文件 | sha256 |
|---|---|
| `UEFI-sheng-12gb.img` | `b5b7ad471604847f030ba1ba7818f27a03fa71882fd9475d337500c54b5d382a` |
| `SILICIUM_UEFI_12GB.fd` | `095336cb790ddbaa91314e4e1c11a101f5642136b2042139c380fa2e1b2ffce4` |
| `UEFI-sheng-16gb.img`（官方） | `4138b4e4606a7aaf150777054cf2f0bb515e73e1d64f04e34a859fa3b3a6ca95` |
| `SILICIUM_UEFI_16GB.fd`（官方） | `306cce921235a804ca1433c5b5515793e7f8a38ef0619d993c8c2c0a1bb2bed8` |
| `BootShim.Dualboot.bin` | `bdce7741283ea1cd50be2fd7390ef49fcac28014d26d3af1e34fae50146e04bd` |
| `fpcsheng.elf`（指纹固件） | `4ea53ef678132a0114b6c1d276b8d526fff4ba0d9f7bb798505477984b70d88b` |

> 16 GB 机型自 v1.7.4 起由官方直接提供 FD，无需再手工合并静态表（旧方案见 [06](06-16gb-uefi.md)）。
> kShimC-3OS 已内嵌本版 16 GB UEFI 的直启构建（64 MiB SGVR，无第二层菜单），见 [21](21-v103-direct64.md)。

---

## 5. 命令速查

```bash
# 官方单槽 dualboot：安装 / 升级（推荐）
install.bat --update-drivers --ram 16 --flash-uefi dualboot --iso <ISO> --non-interactive

# 只更新驱动（不动引导）
install.bat --update-drivers --flash-uefi no --iso <ISO> --non-interactive

# A/B 切槽
fastboot --set-active=a && fastboot reboot
fastboot --set-active=b && fastboot reboot

# 查看/检查 dualboot 镜像
python installer/patch_dualboot.py inspect boot_a.img

# 16 GB 旧方案（仅 v1.7.4 前需要）
python scripts/patch_uefi_16gb.py -i dist/UEFI-sheng-12gb.img -o UEFI-sheng-16gb.img

# 救砖：LUN4 GPT 损坏
fastboot flash partition:4 gpt_restore4_lun4.bin
fastboot erase misc && fastboot continue

# 临时引导 UEFI
fastboot boot UEFI-sheng-16gb.img
```

---

## 6. 三条铁律

1. **先备份**：GPT（`partition:0`、`partition:4`）、`boot_a`、`userdata` 重要数据
2. **16 GB 机型别用 `--ram 12` 的默认 FD**（v1.7.4 起用 `--ram 16` 自动选 16 GB FD）
3. **所有 boot 都 `Device Error` 先查 LUN4 GPT**（见 [07](07-troubleshooting.md)）
