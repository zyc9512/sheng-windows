# flasher/ · 引导刷写包脚本

对应 Release 资产：

```text
sheng-boot-flasher-v1.0.3-zh.zip
230,680,971 B (220.0 MiB)
sha256 003b6a7d13a0d7541d2eeadacc48d943d592f8def5cb6f3893adce763a375b35
```

**2027-01-01 脚本修订**：旧包（`4cfde974…`）请重新下载并解压到新目录。入口不再传 `-Root`，Windows PowerShell 5.1 下不再因 fastboot 写入 stderr 而直接退出。七个镜像不变。

刷入前核对序列号、镜像、目标槽位和校验值。输入 `YES` 后尝试备份。设备明确不支持 `fetch` 时，**本次没有备份**，回车取消；只有已另存可恢复的原引导才输入大写 `SKIP` 继续。连接异常、备份不完整或清单校验失败均停止刷写。

菜单：

1. 官方 Sharky 原生菜单（8 / 12 / 16 GB）
2. 初版 kShimC 双系统（8 / 12 / 16 GB）
3. kShimC-3OS 三系统扩展（Android / macOS / Windows，仅 16 GB）
4. 查看设备与 payload 状态
5. 备份 `boot_a` / `boot_b`
6. 恢复本地备份

选项 3 的 `payloads/16gb/boot_kshimc_3os_16gb.img` 只适用于 16 GB，Windows 直启、SGVR 64 MiB。
镜像 SHA-256：`8d483b05ecc5e7984b8897828632b57e3c8649e92f6640c41ddbaeb7bf95d990`。
详见 [实测记录](../docs/21-v103-direct64.md)。设备不支持 fetch 时请准备独立备份。
官方 Sharky 与初版 kShimC 的 8/12/16 GB 镜像仍为原 v2.1.4.2/v1.7.4 基线；
本次脚本修订未更改 kShimC-3OS 的 Windows UEFI 载荷。
