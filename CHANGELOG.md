# Changelog

## 2027-01-01 · v1.0.3 引导包原地址修订

- 修正发布包 `INSTALL.bat` 多传 `-Root` 引起的路径引号错误；改用 `$PSScriptRoot`。
- 修正 Windows PowerShell 5.1 处理 fastboot 标准错误输出时意外退出的问题。设备明确不支持 `fetch` 时默认取消，仅已有独立备份才可输入 `SKIP`。其他备份失败停止刷写。
- 旧引导包（`4cfde974…`）请重新下载。下方双包表已更新为修订后摘要。七个镜像、工具和 Windows 安装包不变。

## 2026-12-31 · 同步 v1.0.3（64 MiB SGVR 直启构建）并发布双包

- 新增 Release [`v1.0.3-zh-split-r1`](https://github.com/zyc9512/sheng-windows/releases/tag/v1.0.3-zh-split-r1)：
  - `sheng-windows-installer-v1.0.3-zh.zip`，306,342,866 B（292.2 MiB），sha256 `84f629cf06bbcf1f9e83738ec5a478b026389d7fe9bfb95f8273c46f0dbf4dc5`
  - `sheng-boot-flasher-v1.0.3-zh.zip`，230,680,971 B（220.0 MiB），sha256 `003b6a7d13a0d7541d2eeadacc48d943d592f8def5cb6f3893adce763a375b35`
- v1.0.3 驱动：Adreno740 2.19.44.0、NanosicKeyboard 2.8.5.0、QcomAudio 2.4.28.0、QcomCamera 4.4.18.0；
  963 项 `SHA256SUMS` 逐项通过，签名仍为 `ZnCl2-Juenfy`（`630efacd…`）。
- UEFI 2026-12-30：16 GB 官方 FD `306cce92…`、12 GB FD `095336cb…`；SGVR 由 128 MiB 改为 **64 MiB**。
- kShimC-3OS 只改了新版 BdsDxe 的启动项选择（按完整路径直启 Windows），
  内嵌 FD 为 `f78c162a…`，镜像 `kshimc-sheng-16gb-v103-direct64.img`
  （131,080,192 B，`8d483b05…`）；选 Windows 直达桌面，无第二层菜单，实测 SGVR 64 MiB（基址 `0xA40000000`）。
  细节见 `docs/21-v103-direct64.md`。
- 安装器同步：`installer-pack/` 换 v1.0.3 基线，重新叠加自定义 GPT 兼容与 OEM 设备图块；
  `install.bat`/`generate_payload.py` 用 v1.0.3 上游原版，中文入口由根目录 `INSTALL-WINDOWS.bat` 提供。
- WinPE 离线注入实机验证：仅注入上述四项驱动，DISM `rc=0`，登录后绑定完成，活跃版本全部核对一致（见 docs/19、21）。
- 旧 Release `v2.1.4.2-zh-split` 保留不改，供回退。引导包内其余 8/12 GB 镜像未更新。

## 2026-12-29 · kShimC-3OS 合并 2026-12-28 UEFI；引导刷写包重传

- 桌面包 `SharkyWoA-sheng`（963 项校验通过）的 16 GB UEFI 已合并进 kShimC-3OS：
  `payloads/16gb/boot_kshimc_3os_16gb.img` 新 sha256
  `e59c66c7ea2587fec122850082fe5dff2279fa595477f1c1ad94f4ae82c5070a`（131,080,192 B）。
- 新版 `SILICIUM_UEFI_16GB.fd` 为 `60f76d40ddc43d87a6638b2b19c4a48b1560b3c4452a77fd8efb167d2e4bee0c`。
  与旧版相比仅 `SmBiosTableDxe` 模块变化，新增 SMBIOS 板载设备/内存/面板信息；构建日期 `12/28/2026`。
- kShimC-3OS 保留原 Android / macOS / sheng-dtb / Attached Shim 载荷，仅替换 Windows UEFI；
  Windows 项继续直接进入系统，不弹出 Sharky 菜单。合并及校验细节见 `docs/20-uefi-kshimc3os-merge.md`。
- 引导刷写包 `sheng-boot-flasher-v2.1.4.2-zh.zip` 重传：226,859,120 B，sha256
  `53f4cdc2c3978f0e07ad7f3dd8d3a380be7556200b8ced0422f19d2a46b17b0f`。
  `flasher/install-boot.ps1` 与发布包对齐（新增菜单 3 kShimC-3OS）；`payloads/SHA256SUMS.txt` 已更新。
- Windows 安装包 `sheng-windows-installer-v2.1.4.2-zh.zip` 未改动：
  289,403,093 B，sha256 `6ae6b847d5533cc5770ca003ff9646495becfaea56b00b1fe49a0dd3d1a12248`。
- 实机只刷写 `boot_a`，Windows 正常启动。首次封装曾漏写外层 FFS 文件 `State=0xF8` 导致黑屏，
  修复后对照重封装 FD 与官方新版 FD 逐字节一致。

## 2026-12-27 · v2.1.4.2-zh-split 重传（kShimC 三系统扩展 kShimC-3OS + docs/19）

- `sheng-boot-flasher-v2.1.4.2-zh.zip` 217.2 MB `2657d7eb…881`：kShimC 项目新增三系统扩展（与初版 kShimC 同一项目；初版为 Android+Windows 双系统）：`payloads/16gb/boot_kshimc_3os_16gb.img`（Android / macOS / Windows，上次启动为默认，Windows 名称+图标），INSTALL.bat 菜单选 3
- `sheng-windows-installer-v2.1.4.2-zh.zip` 276.0 MB `43dd1370…ec8`：新增 `installer-pack/docs/19-winpe-offline-driver-sync.md`

## 2026-12-27 · docs/19：上游驱动同步（WinPE 离线注入，kShimC 三系统）

- 对齐上游 v2.1.4.2 包（sha256 `38ac10d8…`）并逐文件比对 `dist/`：964 文件，仅 `drivers/QcomBt7850` 3 文件不同（本地为 2.1.10.0）
- 新增 docs/19：`fastboot boot UEFI-sheng-16gb.img` 临时 UEFI + winstage WinPE staging + `WinShengPeDrivers.cmd` 对 win11 卷 DISM 离线注入 → 重建 ESP → 回 kShimC 菜单（`boot_a` 全程不动）
- 说明为何不用上游 `install.sh --update-drivers`（会 erase ESP + 原地更新 UEFI，只识别官方单槽 dualboot）；备选 `Update-OnTablet.bat -SkipUefi`
- docs/00-index：对齐基线 v1.7.4 → v2.1.4.2，新增文档 19 行

## 2026-12-25/26 · 同步上游 v2.1.4.2（合并 QcomBt 2.1.10.0；指纹改为上游 1.0.50.5）

- 发布 [`v2.1.4.2-zh-split](https://github.com/zyc9512/sheng-windows/releases/tag/v2.1.4.2-zh-split)：
- `sheng-windows-installer-v2.1.4.2-zh.zip`（283.2 MB，`051271905d3198a8a045d7edf13330cbb755e977a55be9bc17625d953269fba9`）
- `sheng-boot-flasher-v2.1.4.2-zh.zip`（131.0 MB，`8ed96144e76d6339778ddb7809c1d16fe8adce8df1b1c9886b68c9d880ffdc49`）
- 上游 v2.1.4.2：USB HID 误复位修正、N-7 96 项 GPT、直供电触发、三容量 UEFI/Adreno740 重编、CPU 反馈/Android USB
- 合并 QcomBt7850 **2.1.10.0**（来自 `zyc9512/SharkyWoA-sheng` 的 `bt-v2.1.10.0`，CPU 高占用修复）
- **指纹修正**：上游 1.0.50.5 已正常（Engine 9,160 B 为有效 ARM64 PE）→ 正常合并上游 `FpcFingerprint/`，停用 1.0.46.0 覆盖
- 自定义 GPT 补丁与 OEM 注入保留；UEFI 已更新（kShimC payload 仍为旧 Windows-only FD）

## 2026-12-18 · 同步上游 v1.9.2-hotfix3（合并指纹方案 v1.0.46.0）

- 发布 [`v1.9.2-hotfix3-zh-split](https://github.com/zyc9512/sheng-windows/releases/tag/v1.9.2-hotfix3-zh-split)：
- `sheng-windows-installer-v1.9.2-hotfix3-zh.zip`（281.9 MB，`e29847790902ad5fda8524da2f528aaabbc48de05b963574aebd1ac4f93e44ef`）
- `sheng-boot-flasher-v1.9.2-hotfix3-zh.zip`（131.0 MB，`16f14eb915b7ef209a177205a8258a6ac83a72d6ddd467e67d3db824637e7d4a`）
- 上游 hotfix3：WinPE 黑屏进 9008 修复（`--fix-disk`、DISM Scratch/Log 移出内存盘、移除 wpeinit）、缺 findstr 修复（#61）、NanosicKeyboard 2.8.3.0 / NovatekTouch / ShengControlCenter 288Hz
- **指纹方案继续合并**：hotfix3 的 1.0.49 `WinShengFpcEngine.dll` 仍损坏 → 整目录覆盖为 **v1.0.46.0**（Engine `191448` B）
- **UEFI 有更新**：hotfix3 官方 UEFI 为 `31012588…` / `a1b9ad56…` / `e305dace…`（安装器 dist 与 dualboot 模式使用）；kShimC payload 仍是旧 Windows-only FD（`1c8afc2e…`）
- 自定义 GPT 补丁与 OEM 设备图注入保留；`generate_payload.py` 更新到 hotfix3 基线（保留汉化与 no-findstr）；仓库 `installer/` 同步；docs 16/08/15/18、README、installer README 更新

## 2026-12-16 · 仓库纳入 installer/ 与 flasher/ 脚本；安装器 no-findstr 修复重传

- 新增仓库目录 `installer/`（`install.bat`、`generate_payload.py`、`restore_android.py`、`gen_dual_gpt.py`）与 `flasher/`（`INSTALL.bat`、`install-boot.ps1`）
  - 记录并长期维护：汉化、2 项引导菜单、自定义 GPT 兼容（`windata` / winstage 10 GiB / userdata `0x2F3900`）
  - `generate_payload.py`：移除全部 `findstr`（WinPE 无此命令，曾导致预检失败无限重启）
- `sheng-windows-installer-v1.9.2-hotfix2-zh.zip` 重传：sha256 `55d58943b7b163efc59fd4c723ea3e8d34fa22d16ce511eadd1ec8cb5aae6d39`（295,529,543 B）
- `sheng-boot-flasher-v1.9.2-hotfix2-zh.zip`：sha256 `21f08bfbf20a136149ceb6fb2984b065101010164c3254302908e2eaae25e91c`（路径引号 / `fastboot fetch` / EOF 菜单修复）
- 文档：`docs/17` §9、`docs/18` §6、`docs/16` 哈希与说明同步

## 2026-12-16 · 引导刷入包脚本修复（v1.9.2-hotfix2 重传）

- `sheng-boot-flasher-v1.9.2-hotfix2-zh.zip` 重新上传：
  - 大小 137,377,493 B（131.0 MiB）
  - sha256 `21f08bfbf20a136149ceb6fb2984b065101010164c3254302908e2eaae25e91c`
- 修复 `INSTALL.bat`：`-Root "%~dp0"` 尾反斜杠转义引号 → PowerShell 收到带 `"` 的路径 →
  `Test-Path : 路径中具有非法字符`。改为不传 `-Root`，脚本用 `$PSScriptRoot`
- 修复 `install-boot.ps1`：
  - `$Root = $Root.Trim().Trim('"').TrimEnd('\')` 清理引号
  - `fastboot fetch` 设备不支持（`Unable to get max-fetch-size`）时不再因 `ErrorActionPreference=Stop` 中断，改为警告并继续刷写
  - 新增 `Invoke-Fb` 包装，所有 fastboot 调用的 stderr 不再抛异常（此前 `fastboot getvar`/`reboot` 的 `Finished. Total time` 也会炸）
  - 菜单循环增加 EOF 保护（重定向输入不再死循环）
- `README.txt`：payload 名从 `boot_kshimc_v1.9.2-hotfix2_*` 更正为 `boot_kshimc_v1.7.4_*`
- `docs/16` §0、`docs/18` §5 同步新哈希与修复说明
- 上游基线不变（v1.9.2-hotfix2），安装器包未改动


## 2026-12-16 · 同步上游 v1.9.2-hotfix2

- 发布 [`v1.9.2-hotfix2-zh-split`](https://github.com/zyc9521/sheng-windows/releases/tag/v1.9.2-hotfix2-zh-split)：
  - `sheng-windows-installer-v1.9.2-hotfix2-zh.zip`（281.8 MB，`c170e0ef97d9fc4221996fad2ef8c288ca6b78651ea9244069156ec3da8e7ce9`）
  - `sheng-boot-flasher-v1.9.2-hotfix2-zh.zip`（131.0 MB，`ed5ba684718fe8f9ee5b0a87548e6aaf513870bf77698548def0b84b241bf262`）
- 上游 hotfix2：`restore_android.py` 补全 `xbl_sc_logs` 等非 LUN0 名、逐 LUN `last_parti`；`gen_dual_gpt.py` 支持多套 stock Disk GUID
- `install.bat` / `generate_payload.py` 与 v1.9.2 字节一致 → 沿用汉化版本
- **UEFI 未变** → payload 镜像沿用；**指纹守门**：1.0.49 Engine 仍坏（8,648 B）→ 保持 1.0.46.0
- 自定义 GPT 兼容补丁重新应用到 hotfix2 版 `restore_android.py` / `gen_dual_gpt.py`；OEM 设备图注入保留
- 仓库排版刷新：README、docs/00、docs/16 §0、docs/08、docs/18、本 CHANGELOG

## 2026-12-16 · 实机执行 v1.9.2 驱动更新（自定义 GPT 兼容补丁）

- 实机在 fastboot 下用 v1.9.2 安装器执行 `--action update-drivers --flash-uefi no`（保留 boot_a 的 kShimC）
- 安装器因自定义分区布局被拒 → 打补丁后通过：
  - `restore_android.py`：允许 `windata` / `xbl_sc_logs`
  - `gen_dual_gpt.py`：winstage 允许 10 GiB；放开 userdata 对齐检查（0x2F3900 起点）
- WinPE 驱动更新已执行（驱动/UMD/固件），未覆盖引导；安装包重传 sha256 `d99839cacbb07d584334665b267cc0c1e56e08fa5547381d94bb33a3f892f38d`
- `docs/18` 增加第 4 节兼容补丁说明；`docs/16` 哈希同步

## 2026-12-15 · 同步上游 v1.9.2（指纹守门触发）

- 发布 [`v1.9.2-zh-split`](https://github.com/zyc9521/sheng-windows/releases/tag/v1.9.2-zh-split)：
  - `sheng-windows-installer-v1.9.2-zh.zip`（281.7 MB，`95c7692069d7d996d39b826bc53b5e3febd021528b652ab1bc20eeda5880e6ad`）
  - `sheng-boot-flasher-v1.9.2-zh.zip`（131.0 MB，`c31a33157eb825513d21b54d757659150aa1aeb575c776ae3c42f50cbba154fc`）
- 上游 v1.9.2：内置 platform-tools r37.0.4；`M80pKeys.sys`（笔侧键 WDM 下滤）；新增 `--action restore-android`
- **UEFI 未变** → Windows-only FD 与 kShimC 镜像沿用
- **指纹守门触发**：1.0.49 `WinShengFpcEngine.dll` 仍为 8,664 B → 跳过该驱动目录，保留 v1.0.46.0（191,392 B）
- `generate_payload.py` 重写较多（ESP 身份校验、GptFix 强制校验）→ 移植 20 条阶段双语提示，其余 FATAL/WARN 保持英文
- 汉化 install.bat（含 restore-android 菜单项、2 项引导方案）；OEM 设备图注入保留
- 仓库排版：README 双包入口、docs/00 基线、docs/16 §0、docs/08 版本行、docs/18、本 CHANGELOG

## 2026-12-14 · 安装包加入 OEM 设备图自动注入（可选）

- `WinShengInit.ps1` 新增 **STEP5H_OEMINFO**：生成 `C:\Windows\System32\oem\sheng.bmp`
  并写 `OEMInformation`（Manufacturer/Model/Logo/SupportHours），修复 Settings「关于」页空白/黑图
- 可选开关：存在 `C:\WinSheng\oem_info.disable` 时跳过；已有 `sheng.bmp` 不覆盖
- 安装包重传：`sheng-windows-installer-v1.8.1-zh.zip` sha256 `433ee05397ea48638ad80ef85ce70b06c4fbc0c07b823bbfe587ac9929d849c7`
- `docs/18` 增加自动处理与禁用说明；`docs/16` §0 哈希同步

## 2026-12-14 · v1.9.0 暂缓同步（记录已知问题）

- 上游 v1.9.0 **暂不同步**，基线保持 v1.8.1
- 问题 1：1.0.49 驱动包 `WinShengFpcEngine.dll` 仅 8,664 B，加载报 `0x800700C1`，生物识别事件 1100 失败
  - 处理：继续使用 v1.0.46.0（191,392 B）；新增 `scripts/verify-fpc-driver.ps1` 校验
  - playbook 新增「指纹驱动守门」：DLL <100 KB 则本次跳过该驱动
- 问题 2：镜像为通用 PC 镜像，Settings 主页缺 OEM 设备图（无 `OEMInformation\Logo` / DMR 包）
  - 性质：镜像层资源缺失，不影响功能；提供注册表 + BMP 的临时修复方法
- 新增 `docs/18-known-issues.md`；`docs/15`、`docs/17`、`docs/00` 同步

## 2026-12-12 · 同步上游 v1.8.1

- 发布 [`v1.8.1-zh-split`](https://github.com/zyc9521/sheng-windows/releases/tag/v1.8.1-zh-split)：
  - `sheng-windows-installer-v1.8.1-zh.zip`（184.6 MB，`535ee2d74fdb3c941f4023493d3fb9774ae7da9d5576bd4340f6b8a89686a6b5`）
  - `sheng-boot-flasher-v1.8.1-zh.zip`（131.0 MB，`519db1d2f3239978451c41b8fce000358b1b849dd2efe62b1c463bdb8c8bd8ee`）
- 上游 v1.8.1：`install.bat` 增加 `:check_is_admin`（fltmc + PowerShell 双重检测）；`generate_payload.py` 更新
- **UEFI 未变**（与 v1.8.0/v1.7.4 字节一致）→ Windows-only FD 与 3 套 kShimC 镜像沿用
- 汉化移植：install.bat 并入新增管理员检测；generate_payload.py 重新移植 32 条 WinPE 阶段双语提示（GBK + `chcp 936`）
- 仓库排版刷新：README 双包入口、docs/00 基线、docs/16 §0、docs/08 版本行、本 CHANGELOG

## 2026-12-12 · 同步上游 v1.8.0

- 发布 [`v1.8.0-zh-split`](https://github.com/zyc9521/sheng-windows/releases/tag/v1.8.0-zh-split)：
  - `sheng-windows-installer-v1.8.0-zh.zip`（183.9 MB，`0a4889f5c2a376620ed1b74e2ec059f9ff475afd2fc341220af4a447caaec0e8`）
  - `sheng-boot-flasher-v1.8.0-zh.zip`（131.0 MB，`96de71d94eb0096fbd6893683cf1c1f2798ef73a2cf3b684dffcc9eb4c39f0ba`）
- 上游 v1.8.0 重点：DXVA AV1 硬解、Vulkan 零拷贝 Present-Only WSI（`Adreno740` 2.18.5.0）
- **UEFI 未变**（与 v1.7.4 字节一致）→ Windows-only FD 与 3 套 kShimC 镜像沿用
- `install.bat` 与上游一致 → 沿用已汉化版本；`generate_payload.py` 有变更 → 重新汉化 32 条 WinPE 阶段提示（GBK + chcp 936）
- `dist/` 驱动/固件更新到 v1.8.0；docs/08、docs/16、README 同步

## 2026-12-12 · 部署阶段改为中英双语

- WinPE 部署脚本 27 条、install.bat 8 条提示改为 **中文 / English** 双语
  （en-US WinPE 缺字体时仍可读英文；中文控制台显示中文）
- 安装包重传：`sheng-windows-installer-v1.7.4-zh.zip` sha256 `9b5022e69b47d14f3af4b77b65d8255e1c5c0d799d6d85310b09c344125f5e03`

## 2026-12-12 · 部署阶段中文化

- `installer-pack/installer/install.bat`：补充 8 条部署阶段提示（Python/发布目录/配置摘要/UAC 等）中文
- `installer-pack/installer/generate_payload.py`：**WinPE 部署脚本** 27 条阶段提示中文化
  （[0/6] 格式化 → [1/6] 应用镜像 → [3/6] 注入驱动 → [5/6] bcdboot → [7/7] 重启 等），
  生成脚本改用 **GBK** 编码并在开头 `chcp 936`
- 安装包重传：`sheng-windows-installer-v1.7.4-zh.zip` sha256 `bb32c264fd2c64c90289bbcb811b514f502c4e8a1e7f1b21ff69c06af0d34daf`
- 提示：en-US WinPE 可能缺少中文字体，个别中文会显示为方块；控制台（PC 端）中文正常

## 2026-12-12 · 拆分为两个包 + 流程调整（放弃 A/B 切槽）

- 发布 [`v1.7.4-zh-split`](https://github.com/zyc9521/sheng-windows/releases/tag/v1.7.4-zh-split)：
  - `sheng-boot-flasher-v1.7.4-zh.zip`（127.9 MB，`45bed48de7e1cceef101c24c85c21423a43888d514af2f8628456b89aec9e521`）：只换开机菜单（官方 Sharky / kShimC，8/12/16GB）
  - `sheng-windows-installer-v1.7.4-zh.zip`（204.3 MB，`0678a7b8ffd735712ca80a43084ca68e7c2e99b51a2c0d720d1f80c609114faa`）：只装/更新 Windows（汉化 install.bat + Python + fastboot）
- 安装器流程调整：引导方案移到"单双系统"之后；内存版本只询问一次（同时传给 launcher 与 install.bat）
- 放弃 A/B 切槽方案：刷写器与安装器只保留官方 Sharky 原生菜单 / kShimC 两种；docs/16 方案 B 标记为存档
- kShimC 镜像使用 Windows-only UEFI（已实机验证：选 Windows 直接进系统，不再弹 Sharky 菜单）

## 2026-12-12 · v4：kShimC 使用 Windows-only UEFI（两版 FD）

- 用上游 `UEFI-sheng` v1.7.4 源码 + `patches/0006-uefi-skip-dynamic-menu-v174.diff` 自编 **Windows-only UEFI**：
  - 8 GB `c43985c9573bcc7b4bbf6cfe1d4b4f3eb135354f2a77c587c6ff3425b90925e3`
  - 12 GB `b177e572c1f885ac010681b77c49af9d75f75b91fb1143c8cbb02638f69b0259`
  - 16 GB `9262e901f501e5ad619893b13911fc3242f26231e00c4b63224568cc990044f3`
- 用该 FD 重建 kShimC 镜像（跳过 Sharky 菜单，直接进 Windows）：
  - 8 GB `1805e57f50b7df972054f5cebeb9a3fcef5bd8c02c70a10db75b21defc856580`
  - 12 GB `90d2b080d47d6bfff67fa1338d3b2e3857d583b66ec4b32129dcf7fbf46e9cac`
  - 16 GB `2afb5c86eb1f2567f8445a0d90ee3b5814ceeed0c428ffc4bec53fdf6db84eb8`
- 官方 dualboot 镜像仍使用上游完整菜单 FD（两版引用并存）
- 包更新：`sheng-installer-v1.7.4-allram-zh.zip`，sha256 `4449db12c0ff4e1d94457d19ce6a8dcb66db004cce041c37d1976d8ecd5595ed`
- 新增补丁文件 `patches/0006-uefi-skip-dynamic-menu-v174.diff`；`docs/16` 增加两版 FD 对照表

## 2026-12-12 · 安装包 v3：引导方案改为 2 选 1（官方 Sharky / kShimC）

- `sheng-installer-v1.7.4-allram-zh.zip` 更新，sha256 `223bfad62c0f0e0b7728d049ce0eb9bf5ccc7d2273f4af6fa2d57a58b3dd4e80`
- `install.bat` 的“选择引导菜单方案”由 3/4 项改为 **2 项**：
  1. 官方 Sharky 原生菜单（`--flash-uefi dualboot` / 更新时 `auto`）
  2. 多系统 kShimC 菜单（`--flash-uefi no`，不覆盖现有引导）
- `INSTALL-WINDOWS.bat`：先选引导方案；选 kShimC 时自动按内存版本把 `boot_kshimc_*.img` 刷入 `boot_a`，
  再以 `no` 运行安装器；选官方则直接 `dualboot`
- 同步更新 `docs/16`、包内 `README.txt`

## 2026-12-12 · 安装包 v2 修复（可正常运行）

- `sheng-installer-v1.7.4-allram-zh.zip` 重新上传，sha256 `2a07b497023bd6ed3a17e3f604468ba1cafe86b9bbed19398e755831001763db`
- 修复 4 个问题：
  1. 中文文件名 `安装-Windows.bat` 在 zip 中按 GBK 存储，解压后乱码 → 改名 **`INSTALL-WINDOWS.bat`**
  2. 汉化后 `install.bat` 为 GBK，其内嵌 Python 助手按 UTF-8 读取自身导致 `Invalid --release-dir` → 改为 **GBK**
  3. 上游安装器依赖本机 Python → 包内内置 **`tools/python`（3.12.10）**，启动器自动加 PATH
  4. 上游脚本自行提权时参数被破坏（`elease-dir`）→ 启动器**先自行 UAC 提权**再调用
- `docs/16` 增加“v2 修复”说明表

## 2026-12-12 · 全内存版本一键刷入/安装包（汉化 install.bat）

- 发布 **`sheng-installer-v1.7.4-allram-zh.zip`**（258.6 MB，`3f84c2ed…`）
  - [[Release](https://github.com/zyc9521/sheng-windows/releases/tag/installer-v1.7.4-allram-zh)]
  - 开机方案：官方 Sharky 菜单 / kShimC 菜单 / 官方 UEFI A-B，**各含 8/12/16 GB 三套 payload**
  - 官方安装器：**`installer/install.bat` 已汉化**（帮助、菜单、交互提示），随包提供完整 `installer-pack`
  - 中文入口：`INSTALL.bat`（刷菜单）、`安装-Windows.bat`（装系统/更新驱动）
  - 内置 `tools/fastboot.exe`（platform-tools 36.0.0）
  - 刷入前校验 SHA256、需输入 YES、尝试 fastboot 备份
- `docs/16` §0 更新为全内存版本说明；`README` 快捷入口更新

## 2026-12-12 · 一键刷入包（官方 Sharky 菜单 / kShimC 菜单 / UEFI A-B，16 GB）

- 发布 **`sheng-boot-installer-v1.7.4-16gb.zip`**（44 MB）：
  - [[Release](https://github.com/zyc9521/sheng-windows/releases/tag/boot-installer-v1.7.4-16gb)]
  - 菜单 1：官方 Sharky 原生菜单（单槽 dualboot）`boot_sharky_dualboot_16gb.img` 49,827,840 B `2474ee1924f60089b0d52e410c494f84379c26c59e839ff106cc5817668201f7`
  - 菜单 2：kShimC 多系统菜单 `boot_kshimc_v1.7.4.img` 55,582,720 B `8bc1e00933cd14ae20dcf63e899b7c9904a8ca2b80c0ea168a59c94e5c363559`
  - 菜单 3：官方 UEFI A/B 槽 `UEFI-sheng-16gb.img` 823,296 B `e5ee432596bd817e052ccd16a3067f064e4a63ceb885bde66e0344ec86c16e4f`
  - 内置 `tools/fastboot.exe`（platform-tools 36.0.0）、`INSTALL.bat`、`install-boot.ps1`、`payloads/SHA256SUMS.txt`
  - 刷入前校验哈希、需输入 YES、尝试 `fastboot fetch` 备份
- `docs/16` 新增 §0 一键刷入包；`README` 快捷入口更新

## 2026-12-12 · 收录 kShimC 构建脚本与辅助模块

- `scripts/build_kshimc.py`：一条命令重建 kShimC 镜像
  - 输入：runtime / stock-kernel.raw / `SILICIUM_UEFI_*.fd` / stock boot v4 / packer exe / 192 B BootShim
  - 自动生成载荷、`pack.ini`、调用 packer、组装 boot v4、输出 `.sha256`
  - 内建已知输入哈希校验（v1.7.4 16/12/8 GB FD 识别）
  - 已用真实输入复现出 `8bc1e009…`（与 Release 资产一致）
- `scripts/kshimc/`：vendored `bootimg.py` / `manifest.py`（kShimC GPL-3.0）+ `LICENSE-GPL-3.0.txt` + README（输入哈希表）
- `docs/12` §6.1 构建命令改为脚本用法；`README` 目录说明同步

## 2026-12-12 · kShimC 镜像用 v1.7.4 UEFI 重建

- 产物 **`boot_kshimc_v1.7.4.img`**（55,582,720 B）
  - sha256 `8bc1e00933cd14ae20dcf63e899b7c9904a8ca2b80c0ea168a59c94e5c363559`
  - 内嵌官方 16 GB `SILICIUM_UEFI_16GB.fd`（`1c8afc2eafe05238ae6584615ebb448df1a2106d6b3573e5cb95ed71d9915d3a`）
  - 载荷 `192 B BootShim + FD`（`64fc6ebf474b3cf86f69ded60e532e525c411eb638f96bd8c34138b2fcb5a502`）
  - manifest：`Android`（Linux BaseImage）→ `Windows`（FreeExec COPY 0xFFC00000）→ Shim，timeout 8000 ms
- 发布到 GitHub Release：[`kshimc-v1.7.4-16gb`](https://github.com/zyc9521/sheng-windows/releases/download/kshimc-v1.7.4-16gb/boot_kshimc_v1.7.4.img)
- `docs/12` 增加 §6.1 重建产物与构建/校验命令；`docs/16` 方案 C 改为直接刷该镜像

## 2026-12-12 · 新增开机方案切换脚本

- `scripts/switch-boot-mode.bat` + `scripts/switch-boot-mode.ps1`
  - 查看状态（fastboot 设备 / current-slot / 本地镜像 SHA256 / `patch_dualboot.py inspect`）
  - A/B 切槽（`fastboot --set-active`）
  - 刷 kShimC / 任意 boot 镜像到 `boot_a` / `boot_b`
  - 调用官方 `install.bat --update-drivers --flash-uefi dualboot`（方案 A 原地升级）
  - 覆盖前尝试 `fastboot fetch` 备份，且每次写操作要求输入 `YES`
- `docs/16` §6、`README` 快捷入口已加入该脚本
- 适用 PC 侧（Windows + platform-tools）；平板上无法自己刷自己的 boot

## 2026-12-12 · v1.7.4 对齐 + 三种开机方案文档

- 与上游 [`SharkyWoA/SharkyWoA-sheng`](https://github.com/SharkyWoA/SharkyWoA-sheng) **v1.7.4** 对齐：
  官方 16 GB UEFI（`SILICIUM_UEFI_16GB.fd` / `UEFI-sheng-16gb.img`）、12 GB FD `66404f54…`、
  `UEFI-sheng-12gb.img` `953f122c…`、`BootShim.Dualboot.bin` `bdce7741…`
- 新增 **[docs/16 · 开机方案选择](docs/16-boot-options.md)**：
  - A. 官方 Sharky 原生菜单（单槽 dualboot，当前使用）
  - B. 官方 Sharky + A/B 切槽
  - C. kShimC 多启动菜单
  - 含对比表、决策树、方案间切换与回滚
- 重写 `README.md` / `docs/00-index.md`：按「方案选择 → 安装 → 升级 → 原理 → 排障」重新排版
- [docs/02](docs/02-partition-layout.md) 补充当前分区布局：userdata 583.12 GiB + windata 250 GiB + ESP 300 MiB + stage 10 GiB + win11 128 GiB
- [docs/06](docs/06-16gb-uefi.md) 标注 v1.7.4 起官方 16 GB 支持，旧合并流程转为历史参考
- [docs/15](docs/15-fingerprint.md)：FPC1553 指纹驱动 v1.0.46.0 已合并、`fpcsheng.elf` 内置、Windows Hello 实测通过

本仓库跟踪上游 [SharkyWoA/SharkyWoA-sheng](https://github.com/SharkyWoA/SharkyWoA-sheng) 的发布，
并维护一份 16 GB 内存映射的 UEFI 合并镜像。

## 2026-12-12 · 合并指纹驱动 WinShengFpc v1.0.46.0

- 来源：`WinShengFpc_v1.0.46.0_test.zip`（test-signed，`CN=WinShengTest2026`）
- 打包到 `dist/drivers/FpcFingerprint/`：`WinShengFpc.sys` / `WinShengFpcEngine.dll` /
  `WinShengFpc.inf` / `.cat` / `winsheng_fpc_test.cer` + `install_on_tablet.bat` /
  `create_root_dev.ps1` / `reload_driver.bat` / `grab_logs.bat`
  + `optional_kbd_rpmb_fix/NanosicKeyboard.sys`（RPMB listener `0x2000` 冲突时替换）
- `scripts/WinShengInit.ps1` 新增 **STEP5G_FPC**：首次开机自动信任证书 →
  复制 Engine DLL 到 `WinBioPlugins` → `pnputil /add-driver /install` →
  `create_root_dev.ps1` 创建 `ROOT\SHENG_FPC` → 启动 `WbioSrvc`
- `dist/SHA256SUMS.txt` 重新生成（447 条）
- **固件已内置**：`dist/Firmware/fpcsheng.elf`（2,232,408 B，`4ea53ef6…`），
  由本机 `modem_a/image/fpcsheng.mdt + .bNN` 按 ELF 程序头偏移重建；首次开机自动复制到
  `System32\drivers\`
- 说明文档：[docs/15-fingerprint](docs/15-fingerprint.md)

## 2026-12-12 · 同步上游 v1.7.4

**上游变化**

- **官方 16 GB 内存 UEFI**：dist 直接提供 `SILICIUM_UEFI_16GB.fd`（`1c8afc2e…`）、
  `UEFI-sheng-16gb.img`（`e5ee4325…`），安装器按 8/12/16 GB 自动识别；旧的
  "12 GB FD 改 `0xFF8C`" 手工合并镜像（`21ade8b6…`）不再需要
- UEFI 本体也更新了：12 GB `66404f54…`（v1.6.0 为 `05d30365…`）、8 GB `8e894b2a…`
- **`ShengSurfaceMode.exe`**：修托盘菜单切到 1080p 再切回后图标/菜单缩小
- 15 个签名驱动 `pnputil` 全量更新 + `WinShengGptGuard` + 固件 + `WinShengInit.ps1`
  （USB3 / Wi-Fi / `SanPolicy=1`）
- 单槽双系统支持 `--flash-uefi dualboot`，WinPE 内原地升级 UEFI，不碰 HyperOS

**注意：本版安装包不含指纹驱动**

`components.toml` / README 里声明了 `FpcFingerprint`（`WinShengFpc.sys` + `WinShengFpcEngine.dll`），
但 v1.7.4 的 `dist/drivers/` **没有** `FpcFingerprint` 目录——上游目前只提供源码仓
[`SharkyWoA/FpcFingerprint`](https://github.com/SharkyWoA/FpcFingerprint)（无 Release 资产），
需要自行用 `build_fpc.py` 构建 + 签名，且依赖设备固件 `fpcsheng.elf`。详见 `docs/15-fingerprint.md`。

## 2026-12-07 · docs/11 增加「只更新驱动 / 同时更新 UEFI」分支判断

- 先比 `dist/*.img` 的 sha256：全 `SAME` → 只更新驱动；有 `CHANGED` → 看当前菜单方案
- 三种情况对应三条命令：
  - UEFI 未变 → `--flash-uefi no`（只临时引导 WinPE）
  - UEFI 变了 + kShimC → 先重建 kShimC（2b）再 `--flash-uefi no`
  - UEFI 变了 + Sharky A/B → 默认 `auto` 原地更新 UEFI 槽
- 附哈希对比脚本和"看开机菜单判断方案"的识别方法
## 2026-12-10 · 新增 D3D11VideoProcessor 旋转补齐

- 新增 [docs/14](docs/14-video-stack.md)：Android / Windows 解码栈差异、DXVK 视频处理器现状
- 新增 `patches/apply_dxvk_videoprocessor_rotation.py`：
  - `VideoProcessorSetStreamRotation` 不再报不支持
  - `GetVideoProcessorCaps` 声明 `FEATURE_CAPS_ROTATION`
  - `CheckVideoProcessorFormat` 按格式返回真实 INPUT/OUTPUT
  - `BlitStream` 用 2×3 仿射矩阵实现 90/180/270 旋转（复用原着色器，零额外 draw/带宽）
- 参考 diff：`patches/0004-dxvk-videoprocessor-rotation.diff`（+71/-12）
- 已在 `anonymix007/dxvk`（umd）源码树上验证补丁可幂等应用
## 2026-12-10 · 同步上游 v1.7.2（含 v1.7.0/v1.7.1）

**上游变化**

- **Adreno740.sys v2.18.1.0**：修外接 DP 随机闪屏/整屏拉伸 —— `DispPresentRects()` 对 Target 0/1
  统一要求活跃 flip allocation 或 `TOPAZGPU_ALLOC_F_PRIMARY` 主表面（`a740_disp_present_matches_target()`），
  杜绝 CEF/Edge 小表面污染 DP 扫描输出
- **NovatekTouch v2.4.7.0**：原生 Windows HID 橡皮擦（`Col05` 增加 `Invert 0x3C` / `Eraser 0x45`，
  `Col06 Feature 0x0C` 扩展）、`WH_KEYBOARD_LL` 钩子拦截笔侧键 `F13/F14` 连发（OneNote 圈选不再中断）、
  速度自适应悬浮防抖
- **NanosicKeyboard**：修平板模式 2 秒回弹锁死
- **v1.7.1 / v1.7.2 累计**：新增 **WinShengGptGuard** 磁盘过滤驱动（GPT 保护）、`SM8550Perf v2.3.0.0`、
  14 个自签驱动统一 `CN=WinShengTest2026` 证书
- **UEFI 未变**：`UEFI-sheng-12gb.img` 仍为 `05d30365…` → 16 GB FD 与单槽 dualboot 镜像无需重建

**本仓库**

- 升级只需驱动：`install.bat --update-drivers --flash-uefi no`（docs/11 §3.1）
- 实机验证（2026-12-10）：Windows 正常；**Adreno740 2.18.1.0**、**WinShengGptGuard** 已安装；小米焦点笔侧键长按圈选/橡皮擦正常
- `README`/`docs/00`/`docs/06`/`docs/08` 版本表更新
## 2026-12-09 · 同步上游 v1.6.0（含 v1.5.3）

**上游变化**

- **v1.5.3**：Adreno740-D3D11-DXVK UMA 内存池修复 —— 分块上限收到 32 MiB device / 16 MiB mapped，
  起始 2 MiB，释放即回缩；`IDXGIDevice3::Trim()` + `pfnTrimResidencySet`；桌面稳态 GPU BO
  从 2,323 MB 降到 652–794 MB（-66%~-71%），120 Hz 稳帧
- **v1.6.0**：**DPU 9.0 硬件 4 层 MPO3 + Dual-LM Source Split + 硬件 iFlip**（`MaxOverlayPlanes=4`,
  `FlipIndependent=1`），严格 `(CTL_FLUSH & active_flush_mask)==0` Latch 判据 + `PROG_FETCH` 窗口保护，
  根治 120 Hz 白色横条闪烁与 VBlank 误判；KMD `2.17.x` + Mesa Turnip 零 Blit 快路径
- **官方 Single-Slot Multi-OS Dualboot**：`dist/BootShim.Dualboot.bin` + `SILICIUM_UEFI*.fd` +
  `installer/patch_dualboot.py`（`inspect`/`patch`/`unpatch`），安装器 `--flash-uefi dualboot`；
  单槽内 Sharky 菜单支持 Windows / HyperOS（SDAM2 one-shot 同槽冷复位握手）/ Linux EFI / Fastboot
- **UEFI 更新**：`UEFI-sheng-12gb.img` → `05d30365ca23b0a2d83e49d9135896a491b9340a3964724c5246dbb06ab08892`

**本仓库产物**

```
SILICIUM_UEFI_16GB.fd     3,145,728 B  sha256 21ade8b6a7d7d0048ffb3048262f0eb842d7325dd2dd1cbebd238d02f36542e2
boot_dualboot_16gb.img   49,827,840 B  sha256 5fc73a63327fec801a81ca21de0ce584e7c0cae8d3167ad18eac1da2b34cf235
```

- 16 GB：`SILICIUM_UEFI_12GB.fd` 的 `DRAM bank 1 high` 改 `0x240000000 → 0x340000000`
- 单槽双系统镜像：原厂 gzip kernel 解开（46,676,480 B）→ 未压缩 boot v4 → `patch_dualboot.py patch`
- **kShimC 方案从此可退役**：官方 dualboot 由上游维护，升级不再需要重编 UEFI
- 实机验证（2026-12-09）：Sharky 菜单 → **HyperOS** 同槽握手进安卓（`boot_completed=1`）、→ **Windows** 正常；Adreno 驱动已更新、120 Hz 显示无白条闪烁
## 2026-12-09 · 事故记录：关闭 testsigning 导致无法启动

- 现象：`bcdedit /set testsigning off` 后 Windows 启动失败（驱动为测试签名，内核拒绝加载）
- 修复：fastboot 下重跑 `install.bat --update-drivers --flash-uefi no`，WinPE 重建 ESP 并恢复
  `testsigning on` / `nointegritychecks on`
- 结论：**不要关闭测试签名**；"测试模式"水印只能在不关闭签名前提下处理（或接受）
- 细节见 [docs/07](docs/07-troubleshooting.md)
## 2026-12-08 · 同步上游 v1.4.0

**上游变化（v1.2.3 → v1.4.0）**

- **SM8550Perf v2.2.2.0（`SM8550Kit beffc49` + `SM8550Perf 452591c`）**：新增
  `sm8550_gic_msi_heal_stuck()`，在 25 ms 守护循环里监控 PCIe0 MSI SPI（`SPI 800..815`），
  检出 `en=1, pend=1, act=0` 卡死即清挂起、重路由 CPU 0、重注入边沿 —— 根治 Wi-Fi 高负载
  断流（约 25% 队列静默）与 MHI 看门狗硬重启（4.88 GB 五阶段压测 0 断连）
- **NanosicKeyboard v2.6.3.0**：重构为 WDM 总线驱动，枚举 `NANO8030\HIDKBD\0` 与
  `NANO8030\SLATE\0`（`PNP0C60`），`ConvertibilityEnabled=1` → 原生 Windows 平板模式、
  磁吸键盘取下/背折时自动弹触控键盘
- **NovatekTouch v2.4.4.0**：修高频拖动时 `last_spi_irq`/GPIO25 看门狗误判导致的短暂断触
- **Adreno740 v2.17.2.0**（PR #12/#4/#5）：DP 冗余 HPD、GIC-600 SPI 300 双次 pending 自愈、
  `TELM` 不阻塞 `EngThread`、`VS_VERSION_INFO`；**Mesa Turnip** 修 Win32 WSI 多缓冲轮转 +
  transfer-only BGRA8 线性共享交换链零 Blit 快路径；**VKD3D** 日志受 `ADRENO_D3D12_LOG_FILE` 控制
- 全量自研驱动日志静默 + 64 KB 硬上限
- **UEFI 未变**：`UEFI-sheng-12gb.img` 仍为 `11dedeff53dc40986a705c4276f794aa06ceb3689caec8e68d5998582e7eaaf3`

**本仓库**

- 16 GB 合并镜像与 kShimC 镜像**都无需重建**（UEFI 字节相同）：
  - `UEFI-sheng-16gb-v1.2.3.img` `78b68345…`
  - `boot_a_android_windows.img` `08d159e3…`
- 升级只需驱动：`install.bat --update-drivers --flash-uefi no`（docs/11 §3.1）
- 实机验证（2026-12-10）：Windows 正常；**Adreno740 2.18.1.0**、**WinShengGptGuard** 已安装；小米焦点笔侧键长按圈选/橡皮擦正常
- 实机验证（2026-12-08）：SM8550Perf **2.2.2.0** + Wi-Fi 稳定、**平板模式自动触控键盘**、**触控拖动不断触**、Adreno/Novatek/Nanosic 版本均已更新
- `README`、`docs/00`、`docs/06`、`docs/08` 版本表更新
## 2026-12-08 · 同步上游 v1.2.3

**上游变化（v1.1.17 → v1.2.3，含 v1.2.0~v1.2.2）**

- **QcomIris.sys v2.5.0.0**：`IOCTL_IRIS_OPEN_SESSION` 接入 `WIN_IRIS_OPEN_FLAG_DECODE_ORDER`，
  向 Iris v3 固件下发 `HFI_PROP_DECODE_ORDER_OUTPUT = 1`（B 帧不囤积）+ `IRIS_DECODE_FLAG_NONBLOCK`；
  `adreno740_d3d11umd` 保持 6 个 D3D11VA 硬解 Profile，新增 32 槽 DPB 回写与时间戳匹配
- **NovatekTouch.sys v2.4.1.0**：修 `GIC_SPI 357`（GSIV 389）ISR 恒返 `FALSE` 被 Windows ARM64 HAL
  永久屏蔽的问题；新增 `irq_seq`/`SE_IRQ_EN` 屏蔽/看门狗自愈，异常时降级 `sleep+poll`
- **Adreno740.sys v2.16.5.0**：`IB1` 循环后补 `CP_THREAD_CONTROL(SYNC|BOTH)`，避免 `BV` 线程漏收
  `IB1LIST_END` 卡死触发 500 ms 复位闪屏；`IFPC` 门控与空闲环 `STOP=1` 踢醒
- **Turnip `vulkan_freedreno`**：`tu_cmd_render()` 前补 `iview->image && iview->image->mem` 空指针保护，
  修 `Explorer.EXE 0xc0000005` 崩溃黑屏
- **UEFI 更新**：`UEFI-sheng-12gb.img` → `11dedeff53dc40986a705c4276f794aa06ceb3689caec8e68d5998582e7eaaf3`；
  对应 UEFI-sheng commit `a3d237c2`（ACPI 暴露 `spi4@0xa90000` 的 `GIC_SPI 357`）—— 触控修复依赖这条
- 驱动更新后**自动重启**（沿用 v1.2.2 的 `generate_payload.py`/`WinShengInit.ps1`）

**本仓库**

- 16 GB 合并镜像重建：`UEFI-sheng-16gb-v1.2.3.img`
  `sha256 78b68345f36df0f9cd4da994df33805ab0ef12d43a49b63601a868a94ea656fc`（794,624 B）
- `README`、`docs/00`、`docs/06`、`docs/08` 版本表更新
- kShimC 镜像用 v1.2.3 UEFI 重建（含新 ACPI `GIC_SPI 357`）：`boot_a_android_windows.img` → `08d159e30574b020b2eb41f069cd8d6a946bdc60456f22aeb4f3a341f128cd50`
- 实机验证（2026-12-08）：`install.bat --update-drivers --flash-uefi no` 刷入后，**Adreno740 2.16.5.0**、**NovatekTouch 2.4.1.0** 生效；kShimC 菜单正常
- ⚠️ 当前设备 `boot_a` 是 kShimC 镜像（内嵌 v1.1.x 的 UEFI），**触控修复依赖新 UEFI** →
  要用上 v1.2.3 的触控/GPU 修复需要重建 kShimC（把新 FD 打进 payload），见 `docs/12` 与 `docs/11` §2b
## 2026-12-07 · 同步上游 v1.1.17

**上游变化**

- **Adreno740.sys v2.15.0.0**：开启 WDDM 2.7 `SupportSmoothRotation`，补齐四向 `RotationSupport`
  （`Identity` / `Rotate90` / `Rotate180` / `Rotate270` + `Offset0`），120 Hz MDP9 零拷贝直翻路径
  上做 DWM 预旋转，修复 Windows 设置里"显示方向"灰掉、以及物理旋转屏幕不跟随的问题
- **WCN7850 `0x1000007E` 蓝屏修复**：根因是 `EnableSecondaryStation=1` 创建 Secondary STA 后
  空闲 VDEV teardown 把 `[Port+0x40]` 清空，后续手动扫描触发空指针；`FixWcn7850PciePm.ps1`
  增加 `EnableSecondaryStation=0`
- **UEFI 未变**：`UEFI-sheng-12gb.img` 仍为 `12b5e47720ba26eb12298c617e34ea50e410db742291a18451a1d700d52c9c6e`

**本仓库**

- 16 GB 合并镜像无需重建，继续用 `c625ed2fdaf60faf91a8394538242f8cb8fd0127c2d5dfe96fded2a8043e39e9`
- `docs/08` 版本表补 v1.1.17 行；`docs/06` 注明 UEFI 未变
- 升级方式：`install.bat --update-drivers`（桌面 `SharkyWoA-sheng` 换成 v1.1.17 解压包）
- 实机验证（2026-12-07）：`install.bat --update-drivers --flash-uefi no` 刷入后，Adreno740 **2.15.0.0**、四向旋转正常、Wi-Fi 正常
## 2026-12-07 · kShimC 方案实机验证通过

- 刷入 `boot_a_android_windows.img`（`ecefb2b9…`）后：
  - 菜单：`Android` + `Windows` 两项 ✅
  - Android / Windows 均能正常启动 ✅
  - Windows 内存仍 **≈15 GB**（16 GB 机型动态识别生效）✅
- 结论：日常双系统可完全用 kShimC 菜单，**不再需要 fastboot 切槽**；
  Sharky UEFI 保留在 `boot_b` 作为回退入口
## 2026-12-07 · 收录 kShimC 多启动菜单改造

- 新增 [docs/12](docs/12-kshimc-menu.md)：把 kShimC 菜单改成 Android + Windows，
  UEFI 侧跳过 Sharky 菜单（`patches/0003-uefi-skip-sharky-menu.diff`）
- 记录 kShimC manifest 结构、`FreeExec + COPY` 到 `0xFFC00000` 的 UEFI 交接方式、
  WSL1 + codeload + 子模块锁定 SHA 的完整复现路径，以及 8 个踩坑点
- 产物：`boot_a_android_windows.img`（53.01 MiB，`ecefb2b9…`）
## 2026-12-07 · 确认上游 A/B 槽修复（v1.1.16）

- 上游 `UEFI-sheng` commit `10996c3c`：1:1 Qualcomm ABL / bootctrl A/B 切槽
  （交换 `PartitionTypeGUID` + 更新 UFS `bBootLunEn`），修 HyperOS fastboot 循环
- `c93908c5`：切槽时识别 Android boot header v0–v2（triple-boot slot_b）
- 实测（v1.1.16 16GB 镜像）：
  - Sharky 菜单选 HyperOS → 安卓正常启动（slot a，`boot_completed=1`）
  - 再 `fastboot --set-active=b` → 重启回到 Sharky 菜单 → Windows 正常
  - LUN4 GPT 未再损坏（此前旧版 UEFI 两次写坏）
- 结论：`docs/07` 里"不要用菜单 HyperOS"的警告对 v1.1.16 及以后**不再适用**；
  GPT 备份与恢复步骤保留作为保险
## 2026-12-07 · 实机验证通过

- 设备：sheng / 16 GB / 1 TB / HyperOS OS4.0.2.0.XPYCNXM
- 组合：UEFI `UEFI-sheng-16gb-v1.1.16.img`（`c625ed2f…`）+ 官方 `install.bat --update-drivers`
- 结果：
  - Windows 正常启动（Sharky 菜单 → 默认 Windows）
  - 内存显示 **≈15 GB**（16 GB 静态表生效）
  - 屏幕**自动旋转**生效（v1.1.16 的 QSH 加速度计）
  - 安卓保留在 slot A（`fastboot --set-active=a` 切换）
## 2026-12-07 · 同步上游 v1.1.16

**上游变化（v1.1.16）**

- **屏幕自动旋转**：`QcomAudio v2.3.3.0` 通过 ADSP FastRPC `sensorspd` 订阅 QSH `icm4x6xx` 加速度计，
  `QcomSensors v2.2.5.0` 输出 HUTRR39b HID 3D 加速度计给 Windows 的 `SensorsHidClassDriver` /
  `Simple Device Orientation Sensor`（同时保留光感、Hall、指纹中断）
- Adreno740 x86 包一致性：`vulkan_freedreno_x86.dll` / `adreno740_ogl_x86.dll` 与 `dist/umd_x86` 同步并重签 `Adreno740.cat`
- 累计包含 v1.1.11–v1.1.15：USB3 外置盘、全双工音频崩溃、Chromium GPU 光栅化、WCN7850 空闲/重连修复、Adreno 主line 对齐
- **UEFI 再次更新**：`UEFI-sheng-12gb.img` → `12b5e477…`

**本仓库**

- 16 GB 合并镜像基于 v1.1.16 重建：
  `sha256 c625ed2fdaf60faf91a8394538242f8cb8fd0127c2d5dfe96fded2a8043e39e9`（794624 字节）
- `docs/06`、`docs/08` 版本表补 v1.1.16 行
- 升级方式：官方 `install.bat --update-drivers`（Windows）或 `./installer/install.sh --update-drivers`
## 2026-12-06 · 事故记录：LUN4 GPT 被写坏导致双槽全挂

刷 v1.1.10 UEFI 到 `boot_a` 后，设备进入"任何 boot 都报 `Device Error`、两个槽都起不来"的状态。

- 症状：`fastboot boot` / `continue` 均 `Device Error`，`reboot` 5 秒回 fastboot，slot retry 递减
- 根因：**LUN4 的 GPT 损坏**（UEFI 跨 LUN 改 `*_a/_b` 属性时几何不匹配；LUN4 是 96 个分区项）
- 修复：`fastboot flash partition:4 <官方 ROM>/gpt_both4.bin` + `erase misc` + `reboot-bootloader` + `continue`
- 结论：**恢复后暂时留在 v1.0.2 的 16GB UEFI**，v1.1.10 的 UEFI 待上游确认后再上

详见 [docs/07](docs/07-troubleshooting.md)。
## 2026-12-06 · 同步上游 v1.1.10

**上游变化（v1.1.10）**

- 修复 **WCN7850 Wi-Fi 持续下载大文件时的 `0x14B` 蓝屏**：
  `RecoveryPolicy = 4`、补 `pci.sys` 真实 GUID 电源管理键、`DmaAddressWidth = 36`、保留 Wi-Fi 7
- **UEFI 再次更新**：`UEFI-sheng-12gb.img` → `d00a49aa…`（含 16 GB 内存空洞、boot header v0–v2 修复）
- 驱动：Adreno740（KMD + D3D11 UMD）、NovatekTouch、QcomAudio、QcomCamera、QcomSensors
- 工具：`WinShengGptFix.exe` 更新，新增 `WinShengUefiFlash.exe`
- 新增 `installer/install.bat`（官方 Windows 安装器）与 `sheng-debug-linux-v2.img`
- 单独附件 `FixWcn7850PciePm.ps1`：老用户免重下整包的 Wi-Fi 修复脚本

**本仓库**

- 16 GB 合并镜像基于 v1.1.10 重建：
  `sha256 6d647f9e67c51b061b7e38b848e3f8096bbf3d253c64411ff2afdd677e793ecf`
  （相对 v1.1.10 12gb 仍只差 1 字节、dtb 未变）
- 新增 [docs/08](docs/08-driver-update.md) 的 Wi-Fi `0x14B` 修复一节与官方 `install.bat` 说明
- [docs/07](docs/07-troubleshooting.md) 增加 `0x14B` 条目
- [docs/06](docs/06-16gb-uefi.md) 版本对照补 v1.1.10 行
## 2026-12-06 · 同步上游 v1.1.2

**上游变化（v1.1.2）**

- 修复：平板连接磁吸键盘并开机时，新插入的充电器无法充电
  → 驱动更新：`QcomAudio`、`NanosicKeyboard`（`*.sys/.inf/.cat`）
- 移除 `dist/UEFI-sheng-test.img`
- **UEFI 镜像未变**：`UEFI-sheng-12gb.img` 仍是 `7ddf35d3…`，与 v1.1.0 逐字节相同

**本仓库**

- 新增 [docs/08-driver-update.md](docs/08-driver-update.md)：在线 `pnputil` / 离线 DISM 两种只更新驱动的做法
- [docs/06-16gb-uefi.md](docs/06-16gb-uefi.md) 增加版本对照表
- 合并镜像结论：16 GB 版在 v1.1.0 / v1.1.2 上完全相同
  `sha256 4918fd7418bec71ee6c88930fcb30a3eafe6742c3d5fb78007977cac41e9266c`
- 已用 v1.1.2 的 12gb 镜像重新跑过 `patch_uefi_16gb.py`，产物与原 16GB 镜像哈希一致

## 2026-12-06 · 初始版本（基于 v1.1.0）

- Windows 11 ARM64 全流程（环境、分区、payload、刷写、引导链、救砖）
- 16 GB 静态内存映射的源码补丁与二进制补丁
- 实测设备：小米平板 6S Pro 12.4 / 16 GB / 1 TB / HyperOS OS4.0.2.0
