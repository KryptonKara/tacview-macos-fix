# Tacview 在 macOS 上白屏 / “加载失败”的修复

**CrossOver 26.3 下 Tacview 打开 `.acmi` 只剩白窗的根因、证据，以及一键绕过方案。**

[English README](../README.md) · [证据与排查笔记](../research/README.md) · [Wine Bug 60492](https://bugs.winehq.org/show_bug.cgi?id=60492)

![修复后：Whisky 的 Wine 11.23 中成功加载 Tacview](images/03-whisky-wine-escalation.jpg)

## 一句话结论

**不是 `.acmi` 坏了，是 CrossOver 26.3 自带 Wine 的 macOS OpenGL 驱动 bug。**

Tacview 创建 OpenGL 上下文时请求了 `WGL_CONTEXT_OPENGL_NO_ERROR_ARB`（`0x31B3` = 1）。
CrossOver 26.3 的 `winemac.drv` 不认识这个属性：

```text
trace:wgl:macdrv_context_create  Attrib 0x2091: 1 / 0x0001   (major = 1)
trace:wgl:macdrv_context_create  Attrib 0x2092: 5 / 0x0005   (minor = 5)
trace:wgl:macdrv_context_create  Attrib 0x31b3: 1 / 0x0001   (NO_ERROR = 1)
warn:wgl:macdrv_context_create   Unknown attribute  Attrib 0x31b3: 1 / 0x0001.
warn:wgl:win32u_wgl_context_reset Failed to create driver context for context ...
```

`wglCreateContextAttribsARB()` 因此失败，Tacview 拿不到 GL 上下文：标题栏已经显示
文件名，窗口却一片空白，后台一个线程空转约 52% CPU，看起来像“加载失败”。

**实际上文件已经读完了**：Tacview 自己的 trace 里写着
`Loaded [...Escalation...] text acmi file in 0.03 seconds`、`1,077,256 bytes`、
`2,337 complex objects`，随后还正常加载了 3D 模型。连 Tacview 自带的官方样例
`AddOns/Lua Tutorial 12 - IsPlaneInside/flight-01.txt.acmi` 在 CrossOver 下也一样白屏。

**绕过方法**：同一个 `Tacview64.exe`，改用 **Whisky 的 Wine 11.23**
（`Wine Libraries v4.9.0-beta.1`）。它接受 `no_error 1` 属性并成功创建上下文，
Tacview 日志会出现 `OpenGL version: 2.1 Metal - 91.7`，地图、轨迹、时间、回放条都能显示。

这不是本仓库写的 Wine 补丁，而是利用已经能正常工作的 Wine 11.23 引擎做的
workaround。上游报告见 [Wine Bugzilla #60492](https://bugs.winehq.org/show_bug.cgi?id=60492)
（2026-10-12 提交，报告者给出的 patch 是“接受并忽略 0x31B3”）。
本仓库不改 `CrossOver.app`，也不复用 CrossOver 的 Steam 瓶。

同系列项目：[whisky-ue5-video-fix](https://github.com/KryptonKara/whisky-ue5-video-fix) 记录了同一个 Whisky Wine 11.23 引擎上的 UE5 H.264/NV12 修复。

## 一键安装（v0.1.0 预览版）

**[下载 TacviewFix-0.1.0.zip](https://github.com/KryptonKara/tacview-macos-fix/releases/download/v0.1.0/TacviewFix-0.1.0.zip)**
（仅脚本＋文档，很小），或者直接 clone 本仓库。

- 安装器：[`install.command`](../install.command)
- 启动器：[`Tacview.command`](../Tacview.command)
- 两者都是纯 bash，兼容 macOS 自带的 bash 3.2。

### 环境要求

- **Apple Silicon Mac（M1 及以后）**
- **macOS 15.0 或更新**（包里 Wine 11.23 的二进制 `minos = 15.0`；macOS 14 及以下跑不了）
- 已安装 **Tacview 64-bit**（例如 CrossOver Steam 瓶里的 Steam 版，AppID 1174860）——
  本仓库**不包含、不下载 Tacview**
- 首次安装需联网；约 4.5 GB 可用磁盘（下载缓存 ≈ 482 MB、引擎 ≈ 1.3 GB、前缀 ≈ 0.65 GB）
- 没装 Rosetta 2 时脚本会提示并帮你安装（可能要管理员密码）

### 它会做什么

1. 检查 macOS 版本 / Rosetta 2 / 磁盘空间；
2. 从 frankea/Whisky 的 [v4.9.0-beta.1 release](https://github.com/frankea/Whisky/releases/tag/v4.9.0-beta.1)
   下载 `Libraries.tar.gz`（Wine 11.23），**校验固定 SHA-256**，只把
   `Libraries/Wine` 放进 `~/Library/Application Support/TacviewFix/Wine`；
3. 查找已有的 Tacview（默认找 `~/Library/Application Support/CrossOver/Bottles/*/…/common/Tacview`，
   也可用 `--tacview` 指定，或把 `Tacview/` 放在脚本旁边）；
4. 在 `~/Library/Application Support/TacviewFix/prefix` 创建**独立的全新 Wine 前缀**；
5. 安装 `~/Library/Application Support/TacviewFix/Tacview.command`，在桌面创建
   `TacviewFix.command` 快捷方式，然后弹出文件选择框。

### 它不会做什么

- **不包含/不下载 Tacview、Steam、CrossOver 或 Whisky.app**，也不用你的 Steam 账号；
- 不修改 `CrossOver.app`、既有窗口瓶、Whisky 的 Libraries；只用你自己的 Tacview 安装目录；
- 需要先用 Steam（或 CrossOver）自己装好 Tacview。

### 使用

```bash
./install.command                                  # 自动找 Tacview，安装，打开文件选择框
./install.command --tacview "/path/to/Tacview"     # 手动指定含 Tacview64.exe 的目录
./install.command --engine-tarball ./Libraries.tar.gz  # 离线：用本地且 SHA-256 匹配的引擎压缩包
./install.command --no-shortcut --no-launch        # 不建桌面快捷方式，装完不立即启动
```

装完后：双击桌面 **`TacviewFix.command`**（或
`~/Library/Application Support/TacviewFix/Tacview.command`）→ 选 `.acmi` 文件 → 等待。

**首次启动**（前缀刚创建后）可能要等约 30–60 秒，Wine 在初始化桌面服务；之后再开很快。
也可以把 `.acmi` 拖到 `TacviewFix.command` 上，或者在终端里：
```bash
"$HOME/Library/Application Support/TacviewFix/Tacview.command" "/path/to/file.acmi"
```

### 如果下载/接收后被 macOS 拦住

AirDrop、浏览器或聊天软件传过来的 zip 会带 `com.apple.quarantine`，解压后属性会
继承到 `Wine/bin/wine` 等二进制，macOS 会直接 `Killed: 9`（退出码 137）——
安装器会报“Wine 初始化失败”。脚本启动时会自动清自己目录的隔离属性；如果连
`.command` 都打不开：右键 → 打开，或在终端执行：

```bash
xattr -dr com.apple.quarantine "/path/to/extracted/tacview-macos-fix"
```

如果仍报“Wine 初始化失败”，先确认 `sw_vers` 的 macOS ≥ 15.0；其他排查见下方。

### 测试状态（v0.1.0 预览版，2026-12-18）

在 M5 Pro / macOS 27.2.1 上实测：`install.command` 自动找到 CrossOver Steam 瓶里的
Tacview，校验并解压本地已缓存的官方 `Libraries.tar.gz`，在空安装目录里成功创建
全新前缀；安装出的 `Tacview.command` 成功加载 Escalation 录像（2,337 个对象），
Heartland（1,405 个对象）也在同一 Wine 11.23 环境中加载并显示成功；
第二次运行正确复用已有引擎与前缀。**尚未**在第二台干净 Mac、macOS 15/26 或
Retail/Advanced 授权下验证。请视作预览版；欢迎提 issue。

## 已验证环境

| 组件 | 值 |
|---|---|
| 机器 | Apple M5 Pro，arm64 |
| 系统 | macOS 27.2.1 (26B131) |
| 失败环境 | CrossOver **26.3.0.39832**，瓶 `Steam`，Tacview 由 Steam 用 `-steam:true` 启动 |
| Tacview | **1.9.6.200 Demo**（Steam 版，余 21 天），构建于 2026-11-02，64-bit |
| 可用引擎 | Whisky **Wine Libraries v4.9.0-beta.1** → `wine-11.23`，x86_64 经 Rosetta 2 |
| 引擎压缩包 | `Libraries.tar.gz`，482,478,933 B，SHA-256 `bf9808ec714ee516a0265dd5cf9f82a39291ca246b331e5ad39022e20c97e4ec` |
| 绕过用前缀 | 全新独立 `WINEPREFIX`（不复用 CrossOver 瓶或 Whisky 瓶） |
| Tacview 看到的 OpenGL | vendor `Apple`；renderer `Apple M5 Pro`；version `2.1 Metal - 91.7` |
| 实测录像 | 2 个 Nuclear Option `.tmp.acmi`；分别加载 2,337 和 1,405 个 complex objects |

**未验证**：Intel Mac、第二台 macOS 15/26 机器、其他 Tacview 版本/授权、
其他 CrossOver 版本、32 位 `Tacview.exe`，以及所有视图是否在 OpenGL 2.1 下完整。

## 截图

| CrossOver 26.3：文件加载了，但窗口全白 | CrossOver 26.3：官方自带样例也一样 |
|---|---|
| ![](images/01-crossover-blank.jpg) | ![](images/02-crossover-bundled-sample-blank.jpg) |

| Whisky Wine 11.23：Escalation 录像 | Whisky Wine 11.23：Heartland 录像 |
|---|---|
| ![](images/03-whisky-wine-escalation.jpg) | ![](images/04-whisky-wine-heartland.jpg) |

Wine 11.23 下地图、舰船/飞机轨迹、时钟、回放条都出来了；右下角可能仍有红字
`Please update your graphics card driver`，因为 Apple 只给了这个非 core 请求一个
旧版 OpenGL 2.1 兼容上下文。`in Tacview Advanced.` 横幅是 Demo 版限制，与故障无关。

## 排除了哪些可能

- **不是 `.acmi` 内容**：用户文件解析成功并加载 3D 模型；Tacview 自带样例同样触发白窗。
- **不是插件**：临时把整个 `AddOns` 目录改名禁用全部插件，CrossOver 下结果不变；之后已恢复。
- **不是 Steam/授权**：Steam 正常启动 Tacview，程序读完文件并正常退出；
  Demo 横幅是试用版限制。
- **`WGL_ARB_context_flush_control` 警告**：Wine 11.23 成功时也有这条警告，不是原因。
- **`Hulldown1.obj / Hulldown2.obj not found`**：只和 Nuclear Option 录像的可选模型有关；
  官方样例没有它，却依然在 CrossOver 下白屏。

## 录像文件的两个小插曲（不是故障原因）

- 两个 Heartland / Escalation `.tmp.acmi` 在记录中间截断，没有收尾行；Tacview 仍能读，
  `-432/-433 remove undeclared object` 是非致命警告。
- 桌面另有一个 776 B 的 `.acmi` 其实是 macOS「替身」(Finder alias)，指向废纸篓里
  9.97 MB 的原文件——不是 ACMI，需要从废纸篓把原文件拖回来。详见
  [research/file-notes.md](../research/file-notes.md)。

## 局限

- Wine 11.23 只给 Tacview 一个 **OpenGL 2.1 Metal** 兼容上下文；在已验证的录像里
  轨迹、地图、时间和回放正常，但红字提示仍在，部分地形/较新渲染效果可能不完整。
  这不是永久的 Wine 修复。
- 引擎要求 **macOS 15+**；Apple Silicon 需 Rosetta 2。
- 只在 **Tacview 1.9.6.200 Demo (Steam)** 上测过；Retail/Advanced、其他版本、
  Intel Mac 未验证。
- 本仓库不含 Tacview 本体，安装器只指向你已有的 Tacview。

## 如果安装器报“Wine 初始化失败”

1. **先看 `sw_vers`**：低于 15.0 就是这个包跑不了（Wine 11.23 二进制最少要求 macOS 15.0）。
2. **quarantine**：执行 `xattr -dr com.apple.quarantine "/path/to/extracted/tacview-macos-fix"`；
   也清理安装目录：`xattr -dr com.apple.quarantine "$HOME/Library/Application Support/TacviewFix"`。
3. **Rosetta**：`arch -x86_64 /usr/bin/true; echo $?` 应为 0；否则
   `sudo softwareupdate --install-rosetta --agree-to-license`。
4. **半成品前缀**：`rm -rf "$HOME/Library/Application Support/TacviewFix/prefix"` 后重跑
   `install.command`。
5. 看实际错误：`~/Library/Logs/TacviewFix/wineboot-*.log` 和
   `~/Library/Logs/TacviewFix/install-*.log`。`Killed: 9` / 退出码 137 通常是
   quarantine 或安全软件；`requires macOS 15` / dyld 错误是系统版本；`No space left`
   是空间不足。

## 仓库结构

```text
install.command              一键安装器（预览版）
Tacview.command              日常启动器
docs/README.zh-CN.md         本文件
docs/images/                 前后对比截图
research/                    trace 节选、WGL 属性说明、系统信息和排查笔记
```

## 时间线

- **2026-12-18 09:40** — CrossOver 26.3 下启动 Tacview 1.9.6 Demo：Escalation 录像已加载，
  却只显示空白窗口并空转。
- **2026-12-18 上午** — 诊断：CrossOver `+wgl` 日志显示拒绝 `0x31B3`；自带样例可复现；
  换用 Whisky 的 Wine 11.23 后两个录像都能加载并显示。
- **2026-12-18 11:00** — 发布本仓库、安装器/启动器和 v0.1.0 预览 release。

## 致谢

- **Raia Software** — Tacview 应用及其 trace 日志。
- **Wine / CodeWeavers** — Wine、CrossOver；该问题即 Wine bug 60492。
- **frankea/Whisky** — Whisky 社区 fork 及其
  [Wine Libraries v4.9.0-beta.1](https://github.com/frankea/Whisky/releases/tag/v4.9.0-beta.1)
  引擎（Wine 11.23），安装器从官方 release 下载它。
- 本仓库的诊断、日志、脚本和文档有 AI 协助整理，并在上表硬件上核对。
