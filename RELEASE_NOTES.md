# v0.4.0 更新说明

> English release notes follow the Chinese section.

## 主要改进

- 重置时间、当天 Token、时间戳和日期比较默认使用 Windows 本地时区；可用 `CODEX_QUOTA_TIMEZONE` 覆盖。
- 小窗口支持英文和简体中文；可用 `CODEX_QUOTA_LANGUAGE=en` 或 `CODEX_QUOTA_LANGUAGE=zh-CN` 覆盖自动选择。
- 新增 Windows PowerShell 测试工作流和基于标签的 GitHub Release 便携式 ZIP 构建流程。
- 英文和简体中文 README 现在说明可解压到任意可写目录运行，不依赖固定安装路径。
- 隐私行为没有变化：继续使用官方本机 Codex App Server `stdio`，不读取或传输 access token，session 降级数据仅保留在本机，也不注册开机启动。

## 性能

- 启动不再等待 Codex App Server 握手：窗口立即显示，账户数据由后台线程获取后自动填入（此前首帧最长阻塞约 26 秒，且握手会同步执行两次）。
- 手动刷新、10 分钟自动刷新和托盘唤起同样改为后台获取，界面不再卡死。
- 每 5 秒定时刷新的 UI 线程开销大幅下降：Codex 进程检测缓存命中 PID，会话文件扫描按修改时间缓存，尾部读取从固定 4.7 MB 改为 256 KB 起步按需翻倍，无账户数据时的兜底全量扫描改为按日期过滤并复用缓存。

## 修复

- 修复 Paint 事件注册方式，`$form.Paint.Add(...)` 改为 `$form.Add_Paint(...)`，此前三处绘制回调从未生效。
- 修复 `System.Drawing.Font` 的歧义重载，字体样式改传 `[System.Drawing.FontStyle]` 枚举，此前标签字体设置会失败。
- 未安装本机私有素材时不再于启动时报空路径错误。
- 启动失败不再静默：编译失败会写入 `%LOCALAPPDATA%\CodexQuotaWidget\startup-error.log` 并弹出提示，启动期间的非终止错误也记入同一日志。
- 新增自定义控件编译探针、真实启动冒烟测试，以及针对上述缺陷的静态断言。

# v0.4.0 Release Notes

## Highlights

- Reset times, daily tokens, timestamps, and date comparisons now default to the Windows local time zone, with `CODEX_QUOTA_TIMEZONE` as an optional override.
- The widget supports English and Simplified Chinese, with `CODEX_QUOTA_LANGUAGE=en` and `CODEX_QUOTA_LANGUAGE=zh-CN` overrides for automatic language selection.
- Windows PowerShell tests and tag-driven GitHub Release packaging now produce a portable ZIP.
- Complete English and Simplified Chinese documentation explains portable use from any writable extracted folder rather than a fixed installation path.
- Privacy behavior is unchanged: the widget uses the official local Codex App Server `stdio`, never reads or transmits access tokens, keeps session fallback data local-only, and creates no startup registration.

## Performance

- Startup no longer waits for the Codex App Server handshake: the window appears immediately and account data fills in from a background thread (first paint previously blocked for up to ~26 seconds, with the handshake running twice).
- Manual refresh, the 10-minute auto refresh, and tray activation also fetch in the background, so the UI never freezes.
- The 5-second tick does far less UI-thread work: the Codex process check caches the matching PID, session-file scans cache per-file results by modification time, tail reads start at 256 KB instead of a fixed 4.7 MB, and the no-account-data fallback filters by date and reuses the cache.

## Fixes

- Fixed Paint handler registration by replacing `$form.Paint.Add(...)` with `$form.Add_Paint(...)`; all three paint callbacks were previously dead.
- Fixed the ambiguous `System.Drawing.Font` overload by passing a `[System.Drawing.FontStyle]` enum instead of a string.
- Startup no longer reports an empty-path error when no private artwork is installed.
- Startup failures are no longer silent: they are written to `%LOCALAPPDATA%\CodexQuotaWidget\startup-error.log` and surfaced in a dialog.
- Added a control-compilation probe, a real startup smoke test, and static assertions covering the defects above.

---

# v0.3.0 更新说明

> English release notes follow the Chinese section.

## 主要改进

- 适配 Codex 并入 ChatGPT 桌面应用后的运行进程，识别 `OpenAI.Codex` 包中的可见 `ChatGPT.exe` 主窗口。
- 总 Token、今日 Token 和连续使用天数改用官方 App Server `account/usage/read`。
- 额度数据支持 `rateLimitsByLimitId`，按窗口分钟数动态生成“5小时额度”“7天额度”等名称。
- 显示 `rateLimitResetCredits` 返回的可用完整重置次数。
- App Server 通信从实验性本地 WebSocket 改为官方默认 `stdio`，并补全 `initialize` / `initialized` 生命周期。
- 小窗口不再直接读取 Codex access token，也不再调用私有个人资料后台接口。
- 保留手动刷新、每 10 分钟刷新、单实例、窗口拖动、本机私有素材和 session 降级数据。

## 本机验证

- Codex CLI `0.144.2` 可返回账户统计、单个 7 天额度窗口和完整重置次数。
- 当前窗口会显示真实账户总 Token，并将 `10080` 分钟窗口标为“7天额度”。

# v0.3.0 Release Notes

## Highlights

- Detects the visible ChatGPT desktop process hosted by the `OpenAI.Codex` package.
- Uses official App Server `account/usage/read` for lifetime tokens, daily tokens, and streak days.
- Supports `rateLimitsByLimitId`, duration-derived quota labels, and reset-credit counts.
- Replaces experimental WebSocket transport with the default stdio lifecycle.
- Removes direct access-token reads and the private profile backend request.

---

# v0.2.0 更新说明

> English release notes follow the Chinese section.

## 主要改进

- 在 README 顶部增加安全与隐私说明。
- 明确 access token 只用于请求 `chatgpt.com` 官方域名，不输出、不保存、不记录、不发送到第三方。
- 移除公开仓库中的授权不明确角色素材，改用原创通用图标。
- 支持 `%LOCALAPPDATA%\CodexQuotaWidget\assets` 本机私有自定义素材目录。
- 增加 MIT License、公开预览、三步快速开始和 FAQ。
- 增加 PowerShell `ExecutionPolicy Bypass` 的用途说明和 `RemoteSigned` 替代方案。
- 优化未登录、网络失败、无统计、未找到 Codex 和 app-server 失败时的提示。
- 精简窗口顶部，移除头像 Logo 和模式徽标。
- 新增一键创建快捷方式的 `Install-DesktopShortcut.cmd`。
- 保留额度读取、10 分钟自动刷新、手动刷新、单实例和 Codex 状态联动。

## 安装

1. 解压到 `%USERPROFILE%\plugins\codex-quota-widget`。
2. 双击 `scripts\Install-DesktopShortcut.cmd`。
3. 打开并登录 Codex，再双击桌面快捷方式。

## 已知限制

- 本项目不是 OpenAI 官方产品。
- 个人资料后台接口和 Codex app-server 方法可能随官方更新变化。
- 本版本不包含安装器，也不注册开机自启动。

# v0.2.0 Release Notes

## Highlights

- Added a prominent security and privacy notice.
- Removed unverified third-party character artwork from the public package.
- Added original default artwork and local-only custom asset support.
- Added MIT License, preview, three-step quick start, FAQ, and PowerShell policy guidance.
- Improved actionable messages for login, network, profile, Codex executable, and app-server failures.
- Simplified the header by removing the avatar logo and mode badge.
- Fixed dragging reliability by replacing the failed native-drag attempt with screen-coordinate dragging and light movement throttling.
- Preserved quota retrieval, manual and 10-minute refresh, single-instance behavior, and Codex-aware visibility.
