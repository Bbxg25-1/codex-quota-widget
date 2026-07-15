---
name: codex-quota-widget
description: "Use when the user asks to inspect Codex account Token usage, dynamic quota windows, reset credits, streak days, or launch the local Windows companion widget. 中文：当用户要查看 Codex 账户 Token、动态额度、重置次数、连续使用天数或启动小窗口时使用。"
---

# Codex 额度查看小窗口

English: Codex Quota Viewer Mini Window

## 适用场景 / Use Cases

- 查看总 Token 和今日 Token 使用量。
- 查看 Codex 当前返回的动态额度窗口、重置时间和完整重置次数。
- 查看连续使用天数。
- 启动或刷新 Windows 桌面小窗口。

English: Use this skill to inspect App Server account statistics, dynamic quota state, reset credits, streak days, or launch the Windows widget.

## 安全边界 / Security Boundary

- 通过本机 Codex CLI 的官方 App Server `stdio` 协议读取数据。
- 登录认证由 Codex 处理，小窗口不直接读取 access token。
- token 不打印、不保存、不写日志、不发送到第三方。
- 每次强制刷新使用一个短生命周期 App Server 进程。
- 本地 session 文件只作为额度备用数据，不会上传。

English: Authentication remains inside Codex. The widget uses the official local App Server stdio transport and never directly reads or transmits access tokens. Local session data is fallback-only and is never uploaded.

## 命令 / Commands

读取 JSON 快照：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\plugins\codex-quota-widget\scripts\Get-CodexQuotaSnapshot.ps1" -Json -ForceProfileRefresh
```

启动窗口：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\plugins\codex-quota-widget\scripts\Start-CodexQuotaWidget.ps1"
```

创建桌面快捷方式：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$env:USERPROFILE\plugins\codex-quota-widget\scripts\Install-DesktopShortcut.ps1"
```

## 行为 / Behavior

- Codex 未运行时窗口隐藏，运行时窗口显示。
- 不注册开机自启动。
- 单实例运行，重复点击只唤醒现有窗口。
- 支持手动刷新和每 10 分钟自动强制刷新。
- 总 Token、今日 Token 和连续使用天数来自 `account/usage/read`。
- 动态额度窗口和完整重置次数来自 `account/rateLimits/read`，session 日志只作备用。
- 公开默认图标使用 `assets/codex-quota-widget.png` 和 `.ico`。
- 本机私有自定义素材从 `%LOCALAPPDATA%\CodexQuotaWidget\assets` 读取。

English: The widget is single-instance, Codex-aware, refreshes every 10 minutes, uses official App Server account data, and supports local-only custom assets.
