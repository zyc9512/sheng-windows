# scripts/ 蓝牙 CPU 修复工具（QcomBt7850 v2.1.10.0）

配套本仓库 Release `v2.1.4.2-zh-split` 里已合入的 **QcomBt7850 v2.1.10.0**。

## 背景

v2.1.9.0 修好了 BLE 鼠标卡顿，但引入了 CPU 缺陷：只要连着 BLE 鼠标，
`System`（PID 4）里的 RX 内核线程就长期占 **45.6–56.9% 单核**、约 130 次唤醒/秒。

两个叠加根因（都能用算术对上实测）：

1. **活跃窗口永不过期**：`active_until = 最后收到字节 + 2000 ms`，而 BLE HID
   每 7.5–15 ms 上报一次，每次都续约 → `2000 / 7.5 ≈ 267` 次，窗口在过期前
   被续约 267 次，等于「只要链路在就永远活跃」，鼠标不动也一样。
   每轮自旋 `40 × 50 µs = 2 ms` + 等待 `2 ms` = 4 ms 周期，
   `130 × 4 ms = 520 ms/s` = **52% 单核**（纯自旋占 26%）。
2. **hi-res ON/OFF 抖动**：每次切换都调用 `FlushLogFile()`，
   在 RX 热路径上同步重写整个 64 KB 日志（`FILE_WRITE_THROUGH`）。

v2.1.10.0 的修法：活跃窗口回落 **64 ms**；自旋改为**证据触发**（只有超时真的
在 RX FIFO 里发现未读字节才进入恢复窗口）；自旋硬上限每轮 500 µs、
每 100 ms ≤ 2000 µs = **2% 单核**；hi-res 加 250 ms 迟滞并移除热路径刷盘；
活跃兜底 2 → 4 ms（仍远小于最快的 7.5 ms 上报周期，避免卡顿回退）。

## verify-bt-cpu-fix.ps1 — 校验修复是否生效

在**平板上**、管理员 PowerShell，连上 BLE 鼠标并**静置**：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\verify-bt-cpu-fix.ps1
```

它做四件事：

| 检查 | 判据 |
| --- | --- |
| 驱动版本 | `DriverVersion` 应为 `2.1.10.0` |
| 磁盘文件 | `C:\Windows\System32\drivers\QcomBt7850.sys` 存在 |
| CPU 占用 | 按逻辑核数换算**单核占比**，目标 **< 2%**（修复前 45.6–56.9%） |
| 驱动日志 | `winsheng_bt.log` 应有 `[TUNE]` 行；`hires ON/OFF` 不应成对刷屏 |

默认采样 12 次 × 5 秒（约 1 分钟）。可改：`-Samples 60 -IntervalSec 5`（5 分钟）。
退出码 0 = CPU 达标，1 = 未达标，便于脚本化。

> 单核占比 = `Get-Counter '\Process(System)\% Processor Time'` 读数 ÷ 逻辑核数，
> 与 `docs/07` 及 CPU 排查报告同口径（8 核机器即 ÷8）。

## inject-bt-offline.cmd — WinPE 离线注入（系统进不去时）

对应 `docs/08-driver-update.md` §B 的手工离线注入，**只加一个驱动**。

放进 WinPE 介质根目录（与 `WinSheng\drivers\QcomBt7850\` 同级），由
`winpeshl.ini` 拉起，或进 PE 后手工执行 `X:\inject-bt-offline.cmd`。

**它遵守本仓库踩过的三个坑**（见 `installer/README.md` 与 `docs/07`）：

| 坑 | 本脚本的做法 |
| --- | --- |
| WinPE **没有 `findstr.exe`**，调用返回 9009 → 预检失败 → 重启循环 | **零 `findstr`**，改用纯 cmd 子串替换 `if /i not "!LINE:qcombt7850=!"=="!LINE!"` 扫描 DISM 输出 |
| 中文 WinPE 的 `diskpart` 输出被本地化（「磁盘」而非 `Disk`），文本匹配失败 | **不解析 diskpart 文本**，改用文件身份定位 Windows 卷（`config\SYSTEM` + `config\SOFTWARE` + `winload.efi` 三者同时存在），多卷则拒绝猜 |
| DISM `ScratchDir`/`LogPath` 放在 WinPE 内存盘会失败（上游 #65） | ScratchDir 指向 `%TARGET%\WinSheng\PeScratch`（真实磁盘），LogPath 指向介质 `%SRC%` |

另外不调用 `wpeinit`。

**安全性**：全脚本**零** `format` / `diskpart` / `bcdboot` / `erase` / `Apply-Image` / `reg load`，
只做一次 `dism /Add-Driver`。不碰 ESP、BCD、引导文件、分区表，不动其他驱动。

执行后在介质根目录留下：

- `bt_inject.log` — 全过程与 DISM 返回码
- `bt_inject.result` — `RESULT=OK PHASE=complete` 或失败阶段
- `bt_before.txt` / `bt_after.txt` — 注入前后的 DriverStore 清单
- `bt_dism.log` — DISM 详细日志

完成后 `wpeutil reboot`。

## 在运行中的 Windows 里更新（最快，推荐）

系统能进桌面时不需要 WinPE，按 `docs/08` §A：

```cmd
certutil -addstore -f ROOT             <包>\QcomBt7850\winsheng_test.cer
certutil -addstore -f TrustedPublisher <包>\QcomBt7850\winsheng_test.cer
pnputil /add-driver <包>\QcomBt7850\QcomBt7850.inf /install
```

然后重启，再跑 `verify-bt-cpu-fix.ps1`。

> 重启后若蓝牙起不来，**不要**用 `pnputil /restart-device`（实测会
> `CM_PROB_FAILED_START`）。按组合芯片断电顺序：
> 禁 Wi-Fi → 禁蓝牙 → 启蓝牙 → 启 Wi-Fi。

## 可调参数（注册表）

`HKLM\SYSTEM\CurrentControlSet\Services\QcomBt7850\Parameters`（REG_DWORD，
每次设备启动重读，缺省用安全默认值）：

| 值 | 范围 | 默认 | 含义 |
| --- | --- | --- | --- |
| `ActiveWindowMs` | 0..2000 | 64 | 0 = 关闭活跃窗口守卫 |
| `GuardMs` | 1..16 | 4 | 活跃窗口内的超时兜底 |
| `HiresEnable` | 0/1 | 1 | 0 = 不提升定时器分辨率 |
| `BusyPollEnable` | 0/1 | 1 | 0 = 不忙轮询 |
| `SpinBudgetUs` | 0..20000 | 2000 | 每 100 ms 自旋预算，0 = 不自旋 |

想要「零额外开销」：`BusyPollEnable=0` + `HiresEnable=0` + `ActiveWindowMs=0`
（极端负载下可能重现少量毛刺，属预期取舍）。改完禁用→启用蓝牙即生效。

## 验证状态（诚实口径）

- ✅ Host 单测 14 组，在 `-O0` / `-O2` / UBSan 三种配置下全部通过（含锁定本次
  CPU 回归的用例：窗口在上报间隔内过期、证据门控、1000 轮风暴占空比 ≤2%、
  迟滞切换次数）
- ✅ ARM64 交叉编译 + PE 校验：PE32+ ARM64 native，仅依赖 `ntoskrnl.exe`
- ✅ 本目录两个脚本：语法检查通过、本机实跑通过；纯 cmd 扫描逻辑用正/反两组
  样本验证（命中=1、未命中=0，无假阳性）
- ❌ **真机 CPU 与卡顿回归未实测**，需用上面的 `verify-bt-cpu-fix.ps1` 确认

驱动源码：[`zyc9512/QcomWcn7850@93ed8a1`](https://github.com/zyc9512/QcomWcn7850/commit/93ed8a1271bbf6190b11bee6068dd104e8fc78bf)
