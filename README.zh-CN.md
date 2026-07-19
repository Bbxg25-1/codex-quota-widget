# Codex 额度查看小窗口

[English](README.md)

[![Windows 测试](https://github.com/Bbxg25-1/codex-quota-widget/actions/workflows/test.yml/badge.svg)](https://github.com/Bbxg25-1/codex-quota-widget/actions/workflows/test.yml)
[![最新版本](https://img.shields.io/github/v/release/Bbxg25-1/codex-quota-widget?display_name=tag)](https://github.com/Bbxg25-1/codex-quota-widget/releases/latest)
![Windows](https://img.shields.io/badge/Windows-10%2B-0078D4)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)
[![MIT License](https://img.shields.io/badge/License-MIT-2F5D50)](LICENSE)

一个 Windows 桌面小窗口，用于查看 Codex 总 Token、当天 Token、动态额度窗口、重置时间和次数，以及连续使用天数。

![运行中的窗口预览](assets/preview-running.png)

## 安全与隐私说明

小窗口会启动本机已安装的 Codex CLI，并通过官方默认的 `stdio` 传输与**本机** Codex App Server 通信。认证始终留在 Codex 内部。

- 不读取、输出、持久化或传输 access token。
- 账户使用量和额度读取本机 App Server 方法 `account/usage/read` 与 `account/rateLimits/read`。
- 本机 Codex session 文件仅作为降级数据，始终留在本机，绝不会上传。
- 不调用私有 Web API，也不会向其他服务发送数据。
- 不注册开机启动，不提供安装器、包管理器集成或代码签名步骤。
- 自定义素材仅限本机使用；请勿提交没有明确再分发授权的素材。

本项目不是 OpenAI 官方产品。Codex App Server 的契约可能随 Codex 或 ChatGPT 更新而变化。

## 功能

- 总 Token、按本地日期计算的当天 Token，以及当前/最长连续使用天数。
- 动态额度窗口名称、剩余额度百分比、重置时间和完整重置次数。
- 英文和简体中文界面。中文 Windows 默认使用 `zh-CN`，其他 Windows UI 语言默认使用英文。
- 按本地时区显示重置时间、每日使用量、时间戳和日期比较。
- 手动刷新、单实例运行，以及随 Codex 状态显示/隐藏。
- 支持本机私有自定义素材，缺失时使用项目原创默认素材。

## 三步快速开始

1. 从 [Releases](https://github.com/Bbxg25-1/codex-quota-widget/releases) 下载便携式 ZIP，解压到**任意可写文件夹**。`%USERPROFILE%\plugins\codex-quota-widget` 只是示例；脚本会根据自身所在文件夹定位资源。
2. 打开 Windows 版 Codex 并完成登录。
3. 运行 `scripts\Start-CodexQuotaWidget.ps1`，或者运行 `scripts\Install-DesktopShortcut.cmd` 为当前解压副本创建桌面快捷方式。

PowerShell 可能显示未签名脚本警告。请先审阅脚本。以下命令仅对本次启动使用 `Bypass`，不会更改机器范围的策略：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Start-CodexQuotaWidget.ps1
```

### 为什么使用 `ExecutionPolicy Bypass`

上面的 `Bypass` 只作用于该次 `powershell.exe` 进程。它不会修改系统执行策略、签名脚本或跳过 Windows 安全提示。若希望设置持续的本机策略，请在审阅脚本后使用合适的 Windows PowerShell 策略，例如 `RemoteSigned`：

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
```

## 刷新行为

默认的 5 秒定时器**不是**每 5 秒轮询一次 App Server。它只检查 Codex 进程状态，并使用已有的缓存快照更新可见窗口。

- 打开窗口、唤醒已有实例和点击“刷新”都会强制刷新账户数据。
- 独立的 10 分钟定时器会自动强制刷新账户数据。
- 两次强制刷新之间，App Server 快照缓存 10 分钟；在成功读取后若 App Server 请求失败，会继续使用缓存数据。

## 配置

所有设置都是可选环境变量。无效的语言或时区值会安全地回退到自动本地设置。

| 变量 | 用途 |
| --- | --- |
| `CODEX_CLI_PATH` | 当 Codex 不在默认发现位置时，指定 `codex.exe` 的完整路径。 |
| `CODEX_QUOTA_LANGUAGE` | 强制使用 `en` 或 `zh-CN`。未设置时，根据 Windows UI 区域选择语言。 |
| `CODEX_QUOTA_TIMEZONE` | Windows `TimeZoneInfo` ID，例如 `Pacific Standard Time` 或 `China Standard Time`。默认使用 Windows 本地时区。 |
| `CODEX_QUOTA_USE_BUNDLED_ASSETS` | 设置为 `1`，本次启动仅使用随项目提供的公开素材。 |

示例：

```powershell
$env:CODEX_QUOTA_LANGUAGE = "zh-CN"
$env:CODEX_QUOTA_TIMEZONE = "China Standard Time"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Start-CodexQuotaWidget.ps1
```

## 数据来源

| 显示数据 | 来源 |
| --- | --- |
| 总 Token、当天 Token、连续使用天数 | 本机 Codex App Server：`account/usage/read` |
| 动态额度窗口、重置时间、完整重置次数 | 本机 Codex App Server：`account/rateLimits/read` |
| App Server 不可用时的 Token 总量降级数据 | 仅本机 Codex session 文件 |

降级数据不会认证到 Web 端点，也不会离开这台电脑。

## 本机私有素材

`assets/` 中的公开素材为本项目原创、可再分发的素材。拥有合法使用权的个人素材应放在仓库外：

```text
%LOCALAPPDATA%\CodexQuotaWidget\assets
```

支持的本机文件名为 `character-card.png`、`character.png` 和 `icon.ico`。存在时优先使用这些文件，否则回退到项目默认素材。设置 `CODEX_QUOTA_USE_BUNDLED_ASSETS=1` 可临时跳过本机私有素材。

## 常见问题

### Codex 安装在其他位置

将 `CODEX_CLI_PATH` 设置为 `codex.exe` 的完整路径，然后重新运行小窗口。

### 窗口提示需要登录或无法刷新

打开 Windows 版 Codex，完成登录，然后点击“刷新”。网络异常、Codex 登录过期或 App Server 接口变更都可能导致当前账户请求失败。

### 为什么两次刷新之间显示的是较早的数据？

5 秒检查只观察 Codex 进程状态和缓存数据。请点击“刷新”、重新打开/唤醒窗口，或等待 10 分钟的强制账户刷新。

### 会随 Windows 开机启动吗？

不会。项目刻意不创建任何开机启动注册。桌面快捷方式是可选的，只有手动打开时才会运行。

### 这是 OpenAI 官方工具吗？

不是。它使用 Codex 提供的官方本机 App Server 接口，但属于独立项目。

## 手动命令

直接运行快照读取器：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Get-CodexQuotaSnapshot.ps1 -Json -ForceProfileRefresh
```

为当前解压目录创建快捷方式：

```powershell
cmd.exe /c .\scripts\Install-DesktopShortcut.cmd
```

构建便携式发布归档：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Build-Release.ps1 -Version 0.4.0 -OutputDirectory .\dist
```

## 项目结构

```text
.codex-plugin/                 插件清单
assets/                        原创公开素材和预览图
scripts/                       小窗口、App Server 读取器、素材、快捷方式和发布脚本
skills/                        Codex skill 入口
tests/Run-Tests.ps1            轻量级 Windows PowerShell 测试套件
README.md                      英文文档
CONTRIBUTING.md                开发和贡献说明
```

## 开发

Windows PowerShell 5.1 是受支持的最低运行时。提交变更前运行完整测试：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1
```

本地化、隐私、素材和发布要求见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 许可证

[MIT License](LICENSE)，Copyright (c) 2026 pimin。
