# flasher/ · 引导刷写包脚本

对应 Release 资产：

```text
sheng-boot-flasher-v2.1.4.2-zh.zip
226,859,120 B (216.4 MiB)
sha256 53f4cdc2c3978f0e07ad7f3dd8d3a380be7556200b8ced0422f19d2a46b17b0f
```

菜单：

1. 官方 Sharky 原生菜单（8 / 12 / 16 GB）
2. 初版 kShimC 双系统（8 / 12 / 16 GB）
3. kShimC-3OS 三系统扩展（Android / macOS / Windows，仅 16 GB）
4. 查看设备与 payload 状态
5. 备份 `boot_a` / `boot_b`
6. 恢复本地备份

选项 3 的 `payloads/16gb/boot_kshimc_3os_16gb.img`
（sha256 `e59c66c7ea2587fec122850082fe5dff2279fa595477f1c1ad94f4ae82c5070a`）
已合并 2026-12-28 桌面包的 16 GB UEFI：
`SILICIUM_UEFI_16GB.fd` 为 `60f76d40ddc43d87a6638b2b19c4a48b1560b3c4452a77fd8efb167d2e4bee0c`，
并保留“选择 Windows 后直接进入系统”的 BdsDxe 补丁。合并与校验记录见
[docs/20](../docs/20-uefi-kshimc3os-merge.md)。

脚本保留以下 fork 修复：

- 清理 `-Root` 尾部引号和反斜杠，避免 `INSTALL.bat` 参数引号错误。
- `fastboot fetch` 不受设备支持时仅警告并继续；所有 fastboot 调用按退出码判断。
- 菜单支持 EOF，非交互输入不会无限循环。
- 选项 3 使用相对路径 `16gb\boot_kshimc_3os_16gb.img`，并校验 `payloads/SHA256SUMS.txt`。

官方 Sharky 与初版 kShimC 的 8/12/16 GB 镜像仍为原 v2.1.4.2/v1.7.4 基线；
本次只更新 kShimC-3OS 的 Windows UEFI 载荷。
