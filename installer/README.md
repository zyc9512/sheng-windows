# installer/ · 本仓库维护的安装器脚本（fork 版）

来源：上游 `SharkyWoA/SharkyWoA-sheng` **v1.9.2-hotfix2** 的 `installer/`，在本仓库做了以下长期维护修改：

### 汉化
- `install.bat`：GBK 编码 + `chcp 936`；交互菜单双语（操作/单双系统/内存/引导）；引导方案为 **2 项**（官方 Sharky 原生菜单 / kShimC 多系统菜单，1→dualboot|auto，2→no）
- `generate_payload.py`：WinPE 阶段提示双语；写入脚本用 GBK（`.encode("gbk","replace")`）+ `chcp 936`

### 本机自定义 GPT 兼容（本机布局见 `docs/02`）
- `restore_android.py`：`allowed_names` 增加 `windata`
- `gen_dual_gpt.py`：`VALID_WINSTAGE_BYTES` 允许 **9 GiB 或 10 GiB**；放开 userdata 结束 LBA 256 扇区对齐检查（零售机起点 `0x2F3900`）

### 关键修复（2026-12-16）
- `generate_payload.py`：**移除全部 `findstr` 依赖**（WinPE 镜像里没有 `findstr.exe`，`findstr /r /x` 盘符校验会返回 9009 → 预检失败 → WinPE 重启循环）
  - `_pe_find_volume` 盘符校验改为 cmd 内建字符串检查
  - 单系统 `verify_single_boot_out` 去掉 `findstr /n` 编号，直接 `for /f` 读取

### 打包
`install.bat` / `generate_payload.py` / `restore_android.py` / `gen_dual_gpt.py` 直接覆盖进
`installer-pack/installer/`；`installer-pack` 其余内容用上游原版（`WinShengInit.ps1` 另加 OEM 设备图注入块，见 `docs/18` §2）。

> 每次同步上游后：先对比上游这些文件，按「汉化 + findstr + 自定义 GPT」三步重新应用，
> 再 `Compress-Archive` 打包并更新 Release 与 `docs/16` 的 sha256。

## 2026-12-18：升级到 v1.9.2-hotfix3 基线

在本地化版上叠加 hotfix3 上游修改：
- `_pe_find_volume` 改 for 循环（上游 #61；同时清掉上游仍残留的单系统 `findstr /n`，生成脚本 findstr=0）
- 每次 `diskpart set-id/rescan` 后调用 `WinShengGptFix --fix-disk`（#65）
- DISM `ScratchDir` 改用 `%SRC%\WinSheng\PeScratch`、`LogPath` 指向 `%SRC%`（离开 WinPE 内存盘）

## 2026-12-26：升级到 v2.1.4.2 基线

- `generate_payload.py` / `install.bat` 换到 v2.1.4.2 基线（上游已自带 pe_guard、no-findstr、PE 审计、OpenCL）
- 保留汉化、2 项引导方案、自定义 GPT 补丁（`restore_android.py` 允许 `windata`；`gen_dual_gpt.py` winstage 10 GiB + userdata 对齐放宽）
- 指纹不再覆盖：使用上游 `FpcFingerprint/` 1.0.50.5

## 2026-12-31：升级到 v1.0.3 基线

- `installer-pack/` 其余文件（`dist/`、`scripts/`、`installer/`）整体换为 v1.0.3 基线；`pe_guard.py` 与上一版一致。
- 重新叠加本地兼容：`gen_dual_gpt.py` 允许 winstage 9 GiB 或 10 GiB 并放宽 userdata 对齐；`restore_android.py` 允许 `windata`；`WinShengInit.ps1` 重新植入 OEM 设备图块（STEP5H）。
- `install.bat` / `generate_payload.py` 使用 v1.0.3 上游原版（已自带双语菜单与 `--flash-uefi` 选项），不再手工汉化覆盖；中文入口由安装包根目录的 `INSTALL-WINDOWS.bat` 提供。
- `dist/` 963 项 SHA-256 已逐项核对；驱动签名证书仍为 `ZnCl2-Juenfy`（DER SHA-256 `630efacdf2d96979c2c1cf6444e56a051f6e55f030808beae80154a011fffcfd`）。
