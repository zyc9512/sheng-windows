# flasher/ · 引导刷写包脚本

对应 Release 资产：

```text
sheng-boot-flasher-v1.0.3-zh.zip
230,679,860 B (220.0 MiB)
sha256 4cfde974886ca5a7087d864b061f75f471f475b7671cff29a55e42c82e592b88
```

菜单：

1. 官方 Sharky 原生菜单（8 / 12 / 16 GB）
2. 初版 kShimC 双系统（8 / 12 / 16 GB）
3. kShimC-3OS 三系统扩展（Android / macOS / Windows，仅 16 GB）
4. 查看设备与 payload 状态
5. 备份 `boot_a` / `boot_b`
6. 恢复本地备份

选项 3 的 `payloads/16gb/boot_kshimc_3os_16gb.img`

选项 3 只适用于 16 GB，Windows 直启、SGVR 64 MiB。
镜像 SHA-256：`8d483b05ecc5e7984b8897828632b57e3c8649e92f6640c41ddbaeb7bf95d990`。
详见 [实测记录](../docs/21-v103-direct64.md)。设备不支持 fetch 时请准备独立备份。
官方 Sharky 与初版 kShimC 的 8/12/16 GB 镜像仍为原 v2.1.4.2/v1.7.4 基线；
本次只更新 kShimC-3OS 的 Windows UEFI 载荷。
