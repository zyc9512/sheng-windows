# 指纹驱动（FpcFingerprint / WinShengFpc）

> 2026-12-12：已把 **WinShengFpc v1.0.46.0（test-signed）** 合并进本地安装包
> `dist/drivers/FpcFingerprint/`，并接入 `WinShengInit.ps1` 首次开机自动安装。
> 上游 `SharkyWoA-sheng` 的 v1.7.4 安装包本身仍**不含**该驱动（只有子模块声明）。


> **版本提示（1.0.49 已知问题）**：上游 1.0.49 驱动包内的 `WinShengFpcEngine.dll`
> 仅 8,664 字节，加载报 `0x800700C1`（BAD_EXE_FORMAT），生物识别服务事件 1100 持续失败。
> 本仓库**继续使用 v1.0.46.0**（`WinShengFpcEngine.dll` = 191,392 B）。
> 校验与替换方法见 [18 · 已知问题](18-known-issues.md)。
> 2026-12-18：上游 **v1.9.2-hotfix3** 的 `FpcFingerprint/` 仍携带损坏的 1.0.49 Engine；
> 本仓库继续整目录覆盖为 **v1.0.46.0**（Engine `191448` B）。

## 1. 合并来源

| 项 | 内容 |
|---|---|
| 包名 | `WinShengFpc_v1.0.46.0_test.zip` |
| 驱动版本 | `1.0.46.0`（INF `DriverVer = 12/07/2026,1.0.46.0`） |
| 签名 | 测试证书 `winsheng_fpc_test.cer`（`CN=WinShengTest2026` 体系，需 testsigning） |
| 设备 | `ROOT\SHENG_FPC`，Class=Biometric，FPC1553 侧边指纹 |
| 上游源码 | [`SharkyWoA/FpcFingerprint`](https://github.com/SharkyWoA/FpcFingerprint)（无 Release 资产，需 `build_fpc.py` 自建） |

## 2. 打包进 `dist/drivers/FpcFingerprint/`

| 文件 | 去向 / 作用 |
|---|---|
| `WinShengFpc.sys` | `System32\drivers\`（WBDI 驱动） |
| `WinShengFpcEngine.dll` | `System32\WinBioPlugins\`（WBF Engine Adapter） |
| `WinShengFpc.inf` + `.cat` | DISM 注入 / `pnputil` 安装 |
| `winsheng_fpc_test.cer` | 信任到 ROOT + TrustedPublisher |
| `install_on_tablet.bat` | 平板上手动安装（管理员） |
| `create_root_dev.ps1` | 用 SetupAPI 创建 `ROOT\SHENG_FPC` |
| `reload_driver.bat` / `grab_logs.bat` | 热重载 / 抓日志 |
| `optional_kbd_rpmb_fix/NanosicKeyboard.sys` | 键盘与指纹争用 RPMB listener `0x2000` 时替换 |

## 3. 自动安装流程（`WinShengInit.ps1` 新增 STEP5G_FPC）

`WinShengInit.ps1` 由 WinPE 在目标系统首次开机时以 LocalSystem 执行，新增步骤：

1. `certutil` 信任 `winsheng_fpc_test.cer`（ROOT + TrustedPublisher）
2. 复制 `WinShengFpcEngine.dll` → `System32\WinBioPlugins\`
3. 若 `dist/Firmware/fpcsheng.elf` 或 `drivers/FpcFingerprint/fpcsheng.elf` 存在则复制到 `System32\drivers\`
4. `pnputil /add-driver WinShengFpc.inf /install`
5. `create_root_dev.ps1` 创建 `ROOT\SHENG_FPC`
6. `net start WbioSrvc`

日志：`C:\WinSheng\logs\winsheng_fpc.txt`；检查点：`STEP5G_FPC_OK / _SKIP / _ERR`。

## 4. 固件 `fpcsheng.elf`（已内置）

驱动运行时需要 `C:\Windows\System32\drivers\fpcsheng.elf`。本仓库已把从本机提取并重建的固件放进
`dist/Firmware/fpcsheng.elf`，首次开机由 `WinShengInit.ps1` STEP3 自动复制。

| 项 | 值 |
|---|---|
| 大小 | `2,232,408` 字节 |
| sha256 | `4ea53ef678132a0114b6c1d276b8d526fff4ba0d9f7bb798505477984b70d88b` |
| 来源 | 本机 `modem_a`（Disk 4 / Partition 7，FAT）`image\fpcsheng.*` |

### 提取与重建过程

`modem_a/image/` 里是 Qualcomm **拆分格式**：`fpcsheng.mdt` + `fpcsheng.b00`…`b08`。
不能直接顺序 cat，必须按 ELF 程序头偏移摆放：

| 文件 | 内容 | 摆放到 |
|---|---|---|
| `fpcsheng.mdt[:568]` | ELF 头 + 9 个程序头 | `0x0` |
| `fpcsheng.b01` | LOAD（代码） | `0x1000` |
| `fpcsheng.b02` | LOAD | `0xF4000` |
| `fpcsheng.b03` | LOAD | `0xF5000` |
| `fpcsheng.b04` | LOAD | `0xF8000` |
| `fpcsheng.b06` | LOAD（含 `b05` 的 DYNAMIC） | `0x1FA000` |
| `fpcsheng.b08` | 哈希段 | `0x220000` |
| `fpcsheng.b00` | 同 `mdt[:568]`（头副本，可忽略） | — |
| `fpcsheng.b05` / `b07` | DYNAMIC / GNU_RELRO 子区间（已被覆盖） | — |

最终镜像大小 `0x221058`，`readelf -l` 校验 9 个程序头全部在文件内。

### 其它来源

- 安卓侧 `adb pull /vendor/firmware/fpcsheng.elf`（需要 root；本机 HyperOS production build 拒绝 `adb root`）
- 或从 HyperOS ROM 的 `vendor.img` 解包


## 5. 验证

```powershell
Get-PnpDevice -Class Biometric | Format-Table Status,FriendlyName,InstanceId
Get-Service WbioSrvc
Get-Content C:\WinSheng\logs\winsheng_fpc.txt -Tail 20
```

然后在 **设置 → 账户 → 登录选项 → 指纹识别 (Windows Hello)** 录入。

## 6. 已知限制

- 测试签名：依赖 `testsigning on`（本仓库安装流程已设置）
- 与 `NanosicKeyboard` 共享 RPMB listener：如遇 `0x2000` 冲突，替换
  `drivers/NanosicKeyboard/NanosicKeyboard.sys` 为 `optional_kbd_rpmb_fix/` 内的版本
- 损坏模板库可删除 `C:\Windows\System32\drivers\winsheng_fpc.db`（会丢已录入指纹）

## 7. 实测记录（2026-12-12）

平板上执行 `install.bat --update-drivers --flash-uefi dualboot` 后：

| 检查 | 结果 |
|---|---|
| `Get-PnpDevice -Class Biometric` | OK（`Xiaomi Pad 6S Pro FPC1553 Fingerprint Sensor (WinSheng)`） |
| `WbioSrvc` | Running |
| `C:\Windows\System32\drivers\fpcsheng.elf` | 2,232,408 B |
| `winsheng_fpc.log` | `STEP5G_FPC_OK` |
| Windows Hello | 指纹录入 + 指纹登录 **均正常** |

同时这次升级把 UEFI 从 v1.7.2（`05d30365…`）更新到 **v1.7.4 官方 16GB**（`66404f54…`），
单槽双系统原地升级，HyperOS 未受影响。

> 上游 PR：[SharkyWoA-sheng#27](https://github.com/SharkyWoA/SharkyWoA-sheng/pull/27)