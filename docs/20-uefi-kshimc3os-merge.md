# 20 · kShimC-3OS 合并 2026-12-28 版 UEFI

> 日期：2026-12-29 · 状态：已刷入 `boot_a` 并实机进入 Windows

## 来源与校验

- 上游桌面包目录：`D:\Users\Admin\Desktop\SharkyWoA-sheng`
- 包内 `dist/SHA256SUMS.txt` 的 963 项 SHA-256 全部通过。
- 本文档记录 2026-12-28 版合并过程；**当前 16 GB 引导已更新为 v1.0.3 直启构建**，见 [21](21-v103-direct64.md)。
- 三套新版 UEFI：

| 文件 | sha256 |
|---|---|
| `SILICIUM_UEFI.fd`（8 GB） | `98c57072c570b286f38126a9b5097acd40876a2b764188a4e6fd2f0aeb356363` |
| `SILICIUM_UEFI_12GB.fd` | `f08e38427aa8e6fb529e4c422c3489625d1a2ac347383fc0b1be6f8f4cb04371` |
| `SILICIUM_UEFI_16GB.fd` | `60f76d40ddc43d87a6638b2b19c4a48b1560b3c4452a77fd8efb167d2e4bee0c` |
| `UEFI-sheng-16gb.img`（官方启动镜像） | `eab664bccbd3bc0e1d9efa80c88860eac49207d56e19746a35422f35c27bd55c` |

新版 16 GB FD 与旧版 `f992e776…` 相比只有一个固件卷模块发生变化：
`50A15B6F-E3A9-4192-9640-369CB367C4DE`（`SmBiosTableDxe`）。
新增 SMBIOS 板载设备/内存/面板信息，构建日期为 `12/28/2026`。
`BdsDxe`（`6D33944A-EC75-4855-A54D-809C75241F6C`）与旧版官方 FD 字节一致。

## kShimC-3OS 载荷

Windows 选项仍使用“选择后直接进入 Windows、不再弹出 Sharky 菜单”的 BdsDxe，
其模块 sha256 为：

```text
ecb6479be3571b4975388077c134e5b5502bb24749fdb8c4d6f00a08aaf30b82
```

把新版官方 FD 的 BdsDxe 替换为该模块后，得到：

```text
direct_zncl2.fd
2e14ba4fab4fddf657642d463cc299e9aee301d8597793e57fa362588a26c64e
```

校验结果：

- 共 57 个有效模块；与新版官方 FD 逐项比较，只有 BdsDxe 不同。
- 未替换任何模块的“重封装对照 FD”与官方 `60f76d40…` **逐字节一致**。
- 最终 kShimC-3OS 镜像：

```text
boot_kshimc_3os_16gb_uefi_20261228.img
131,080,192 B
e59c66c7ea2587fec122850082fe5dff2279fa595477f1c1ad94f4ae82c5070a
```

与上一版已验证镜像 `850ea67b…` 相比，只有 Windows 载荷变化；
Android、macOS、sheng-dtb 和 Attached Shim 均保持一致。

> 合并时曾因重新封装外层 FFS 文件头时未保留 `State=0xF8` 导致黑屏；
> 修复后对照镜像已与官方逐字节一致，实机重启进入 Windows 正常。

## 刷入与回滚

```powershell
fastboot -s 5a0006c9 flash boot_a boot_kshimc_3os_16gb_uefi_20261228.img
fastboot -s 5a0006c9 reboot
```

本次只写 `boot_a`，未改写 `boot_b`、GPT、`winesp` 或 Windows/macOS 数据分区。
刷入后如 ABL 将 A 槽标记为 unbootable，可在 fastboot 中执行
`fastboot -s 5a0006c9 set_active a` 后重启。

回滚镜像：上一版 `boot_a_kshimc_3os_16gb_uefi_v2.1.4.2.img`
（sha256 `850ea67b3877444757f1469ffcbfcfbc3b7fc7f22a63d4ae6f0aec8f458fd392`），
或原始 kShimC-3OS 镜像 `boot_kshimc_3os_16gb.img`
（sha256 `c858c5dd075246f7d52150ab0ebb927b488dd87075d94f38ed7d2c1e554a79e5`）。

## 仓库包

引导刷写包 `sheng-boot-flasher-v2.1.4.2-zh.zip` 已替换
`payloads/16gb/boot_kshimc_3os_16gb.img`，并更新 `payloads/SHA256SUMS.txt`。
新包为 226,859,120 B，sha256：

```text
53f4cdc2c3978f0e07ad7f3dd8d3a380be7556200b8ced0422f19d2a46b17b0f
```

官方 Sharky 引导镜像和初版 kShimC 镜像未改动。
