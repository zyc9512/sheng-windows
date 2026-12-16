# flasher/ · 引导刷写包脚本（fork 版，2026-12-16 修复）

来自 `sheng-boot-flasher-v1.9.2-hotfix2-zh.zip`，已修复：

| 问题 | 修复 |
|---|---|
| `INSTALL.bat` 传 `-Root "%~dp0"` 尾部 `"` 被 PowerShell 当转义引号，`Test-Path` 报非法字符 | `install-boot.ps1` 内 `$Root = $Root.Trim().Trim('"').TrimEnd('\')`；`INSTALL.bat` 改由 `$PSScriptRoot` 定位 |
| 设备 `fastboot fetch` 不支持（`Device does not support fetch command`），`$ErrorActionPreference='Stop'` 下备份直接崩 | 新增 `Invoke-Fb` 包装（stderr 不抛异常、取退出码）；`Backup()` 改为尽力而为；`FlashFile()` 按退出码判断 |
| 菜单在 EOF / 非交互输入下无限刷屏 | 菜单加 EOF 保护 |
| README payload 名写成 `boot_kshimc_v1.9.2-hotfix2_*`（实际是 `v1.7.4`） | 已改正 |

对应 Release 包：`sheng-boot-flasher-v1.9.2-hotfix2-zh.zip`，sha256 `21f08bfbf20a136149ceb6fb2984b065101010164c3254302908e2eaae25e91c`。
