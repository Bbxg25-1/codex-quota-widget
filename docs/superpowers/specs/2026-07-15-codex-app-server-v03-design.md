# Codex App Server v0.3.0 Design

## Goal

Update the Windows quota widget for the Codex experience bundled in the ChatGPT desktop app. Account token statistics and quota windows must come from the current Codex App Server contract instead of a private ChatGPT profile endpoint.

## Architecture

The snapshot script owns Codex discovery, App Server transport, response parsing, caching, and local-session fallback. A single short-lived `codex app-server --stdio` process handles `initialize`, `initialized`, `account/usage/read`, and `account/rateLimits/read` during a forced refresh. Pure parser helpers convert App Server payloads into stable widget objects so they can be tested without launching Codex.

The UI consumes a `quotaWindows` array whose labels are derived from `windowDurationMins`. For compatibility, the snapshot continues exposing `rateLimits.primary` and `rateLimits.secondary`, but the interface no longer assumes that those positions mean five hours and seven days. When only one quota window exists, the second row displays available full-reset credits.

## Runtime Detection

Codex is considered open when either:

- a visible `ChatGPT.exe` process belongs to an `OpenAI.Codex_` package; or
- a legacy visible `Codex.exe` process is present.

Background `codex.exe` workers alone do not keep the widget visible. `ChatGPT Classic` is excluded by checking the executable path.

## Data Flow

1. Detect the current ChatGPT/Codex desktop window.
2. Start the locally installed Codex CLI in App Server stdio mode.
3. Complete the JSON-RPC lifecycle handshake.
4. Read account usage and rate limits in the same process.
5. Parse lifetime tokens, today's bucket, streak days, dynamic quota windows, plan type, and reset credits.
6. Fall back to local session files only when account usage is unavailable.
7. Cache successful results for ten minutes; manual refresh and first display bypass the cache.

## Error Handling

Missing CLI, missing account authentication, unsupported methods, malformed responses, and timeouts return explicit status values. No access token is read by the widget, printed, persisted, or sent manually. The App Server process is terminated in `finally` after stdout/stderr streams are closed.

## Testing

PowerShell tests cover ChatGPT/Codex process classification, account-usage parsing, dynamic quota labels, multi-limit parsing, reset-credit parsing, manifest metadata, removal of the private endpoint, and UI removal of hard-coded quota labels. A live snapshot against the locally installed Codex CLI is required before release.
