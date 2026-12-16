# 17 · 上游同步标准流程（本仓库固定做法）

> 从 v1.7.4 起，本仓库与上游 `SharkyWoA/SharkyWoA-sheng` 的每次合并都按本流程执行。

## 0. 前置

- 上游新 release：记录 `tag`、`dist/*.fd` 与 `*.img` 的 sha256
- 本机工具：Python 3.12、WSL Ubuntu（UEFI 构建树 `/root/build/uefi-src`）、
  kShimC4sheng（`MultiBootKernelPatcher.exe`、`sheng-runtime-windows.bin`）、`stock_kernel_raw.bin`、
  `boot_uncompressed.img`（stock boot v4 头）

## 1. 同步上游安装器

1. 解压上游 installer zip 到 `v<ver>/`
2. `dist/` 全量替换；记录 `UEFI-sheng{,-12gb,-16gb}.img`、`SILICIUM_UEFI*.fd`、`BootShim.Dualboot.bin` 新哈希
3. 更新 `docs/08` 版本表、`docs/06` 16GB 说明、`CHANGELOG`

## 2. 汉化（保持与 v1.7.4 一致的做法）

对 `installer/install.bat`：

- 用 GBK 保存，首行 `chcp 936`
- 内嵌 Python 助手改为 `encoding='gbk'`（它读取 install.bat 自身）
- 菜单：**2 项**（官方 Sharky 原生菜单 / 多系统 kShimC 菜单），位于"单双系统"之后
- `:resolve_flash_uefi_choice`：1 → `auto/dualboot`，2 → `no`
- 部署阶段提示保持**中英双语**（`中文 / English`）

对 `installer/generate_payload.py`：

- 生成的 WinPE 脚本以 **GBK** 写盘（`.encode("gbk","replace")`），开头 `chcp 936`
- `[N/6]`、`[N/7]`、`[OK]/[WARN]/[FATAL]` 提示保持中英双语

## 3. 两版 UEFI（核心）

| 版本 | 来源 | 用途 |
|---|---|---|
| 完整菜单 | 上游 `SILICIUM_UEFI_*.fd` | 官方 dualboot 镜像 |
| **Windows-only** | 上游 `UEFI-sheng` 源码 + [`patches/0006-uefi-skip-dynamic-menu-v174.diff`](../patches/0006-uefi-skip-dynamic-menu-v174.diff) 重编 | kShimC 镜像内嵌 |

重编步骤：

1. 把上游 `UEFI-sheng` 的 Sheng 包文件覆盖进 WSL 构建树 `Platforms/Xiaomi/shengPkg/`
2. 应用补丁：`ShengShowDynamicBootMenu(...)` 调用处改为"选第一个 `SharkyActionEfi` 项"
3. 分别构建 8 / 12 / 16 GB（`MemoryMapLib.c` 顶部加/不加 `SHENG_12GB_MEMORY_MAP`、`SHENG_16GB_MEMORY_MAP`）
4. 校验产物 3,145,728 字节；记录 sha256；实机验证"kShimC → Windows 不再弹 Sharky 菜单"

## 4. 镜像重建

- 官方 dualboot：`patch_dualboot.py patch --boot boot_uncompressed.img --shim BootShim.Dualboot.bin --fd SILICIUM_UEFI_<ram>.fd`
- kShimC：`scripts/build_kshimc.py --runtime … --kernel … --fd <winonly fd> --base-boot … --packer … --shim-from …`
- 三种内存版本各一套；记录大小与 sha256（官方 49,827,840 B / kShimC 55,582,720 B）

## 5. 打包（固定拆两个包）

| 包 | 内容 |
|---|---|
| `sheng-boot-flasher-v<ver>-zh.zip` | `INSTALL.bat`(GBK)、`install-boot.ps1`(BOM)、`payloads/<ram>/`（dualboot + kShimC）、`tools/fastboot.exe`、`README.txt`(BOM)、`payloads/SHA256SUMS.txt` |
| `sheng-windows-installer-v<ver>-zh.zip` | `INSTALL-WINDOWS.bat`(GBK)、`installer-pack/`（含汉化 install.bat / generate_payload.py）、`tools/python`、`tools/fastboot.exe`、`payloads/<ram>/`（仅 kShimC）、`README.txt` |

**引导方案只剩两种**：官方 Sharky 原生菜单、kShimC；A/B 切槽已放弃，不再打包。


### 5.1 指纹驱动守门（v1.9.0 教训）

同步前检查 `dist/drivers/FpcFingerprint/WinShengFpcEngine.dll`：

- 正常 ≈ 191 KB（v1.0.46.0），前两字节 `MZ`
- 若 <100 KB（如 1.0.49 的 8,664 B）→ **本次跳过该驱动目录**，保留上一版可用文件
- 校验脚本：`scripts/verify-fpc-driver.ps1`

## 6. 发布与归档

1. 新 Release：两个 zip 作为资产，notes 写明大小/sha256/流程变化
2. 更新 `docs/16`（§0 包说明、kShimC 镜像哈希、两版 FD 表）
3. 更新 `CHANGELOG`
4. 记录实机验证结论（安装器流程、kShimC→Windows 直进、汉化/编码）

## 7. 编码铁律（踩过的坑）

- 所有 `.bat` → **GBK + CRLF**（UTF-8 会被 cmd 读成乱码）
- 所有 `.ps1` / `.txt` → **UTF-8 with BOM**
- 中文文件名不要进 zip（解压后易乱码），一律用 ASCII 文件名
- `install.bat` 汉化后必须把内嵌 Python 助手的读取编码改成 GBK，否则 `Invalid --release-dir`

## 8. 仓库排版同步（每次发版必做）

除版本与包信息外，同时刷新仓库的**结构与排版**，保证与当前方案一致：

### 8.1 README.md

- 首屏方案表：只保留 **官方 Sharky 原生菜单 / kShimC 多系统菜单**（A/B 不再出现）
- 「本机当前形态」表更新：上游基线版本、引导方案、分区布局、驱动版本、实测内存
- 「版本对齐」表更新：新 `UEFI-sheng*.img` / `SILICIUM_UEFI*.fd` / `BootShim` / `fpcsheng.elf` 哈希
- 快捷入口：两个包（flasher / installer）指向**最新 Release**，旧的包链接移除
- 已知坑表：保留仍然有效的条目，删除已被上游修复的

### 8.2 docs/00-index.md

- 按目标分流表保持「方案选择 → 安装 → 升级 → 原理 → 排障」顺序
- 文档清单状态列（✅ / 📝）与实际一致；新增文档（如本次 docs/17）补行

### 8.3 docs/16-boot-options.md

- §0 一键包：新版 Release 链接、两个 zip 的大小与 sha256、安装器流程步骤
- 两版 UEFI 对照表：完整菜单 / Windows-only 的最新哈希（UEFI 未变时注明"沿用"）
- kShimC 镜像三套哈希；A/B 段落保持"已放弃，仅存档"

### 8.4 其它文档

- `docs/02`：分区布局若变化则更新当前布局表
- `docs/06`：官方 16 GB FD 说明与旧合并方案的历史标注
- `docs/08`：新增版本行（驱动/解码/UEFI 变化摘要）
- `docs/15`：指纹驱动与固件状态（含 Windows Hello 验证结论）
- `CHANGELOG`：置顶本次条目，写清包名/大小/sha256/流程变化

### 8.5 排版规范

- 统一术语：**官方 Sharky 原生菜单**、**kShimC 多系统菜单**、**Windows-only UEFI**
- 表格列对齐、标题层级不乱跳；每节末尾尽量给「实测 / 状态 / 注意」一句结论
- 相对链接一律指向仓库内路径；Release 链接用完整 URL
- 删除过期内容（旧包名、旧哈希、"待验证"结论），避免与当前版本冲突

## 9. 仓库自维护脚本（2026-12-16 起）

为避免每轮重新打补丁，以下脚本以仓库为准，每次同步后从仓库取出覆盖/对比：

- `installer/`：汉化版 `install.bat`、`generate_payload.py`（含 **no-findstr** 修复）、`restore_android.py`（允许 `windata`）、`gen_dual_gpt.py`（winstage 10 GiB + userdata 对齐放宽）
- `flasher/`：修复后的 `INSTALL.bat`、`install-boot.ps1`（路径引号、`fastboot fetch` 容错、EOF 菜单保护）

同步步骤：拉取新上游 → 对比 `installer/` 四个文件 → 按「汉化 + no-findstr + 自定义 GPT」重放 → 打包上传 → 更新 `docs/16` sha / `CHANGELOG` / `docs/18`。
