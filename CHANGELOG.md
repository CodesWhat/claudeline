# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

## [2.2.6] - 2026-12-27

### Fixed
- Using 1% or 2% in the first hours of a week no longer sets off the 🚨 or 🥵 weekly pace warning. Pace warnings now start at 10% used.

## [2.2.5] - 2026-12-24

### Fixed
- The installer prints its errors to stderr, so they still show when you redirect its output.
- The installer and uninstaller skip color codes when their output is piped or `NO_COLOR` is set.

### Changed
- The README starts with what each segment means. The context bar has its own section.

## [2.2.4] - 2026-12-24

### Fixed
- Lines now stay four columns inside the terminal, so Claude Code doesn't cut them off with an ellipsis.
- Very narrow terminals show a context percentage in place of the bar. Under about 12 columns that can still get clipped.
- The installer and docs use the CodesWhat/claudeline URLs.

## [2.2.3] - 2026-12-18

### Fixed
- Claude Code could report 40% context usage while claudeline showed a full bar. On 2.1.336 and later the bar follows Claude Code’s percentage. The count shows that percentage when the local window estimate disagrees.
- The window estimate now reads per-model settings and handles the 400K default introduced in 2.1.334.
- Sessions using another provider could show spend from a saved Claude account. Claudeline now skips that fallback for explicit provider, API key, auth header and base URL settings.
- Cached spend now shows `(stale)` after one cache interval and disappears after two. Refreshes respect `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` and longer `Retry-After` delays on 429 and 503 responses.
- The installer resets refresh intervals below one second to the 30-second default.

## [2.2.2] - 2026-11-27

### Removed
- The `pr`, `worktree` and `agent` segments added in 2.2.0.

## [2.2.1] - 2026-11-27

### Removed
- The `lines` segment added in 2.2.0.

## [2.2.0] - 2026-11-27

### Added
- Four line-2 segments read from the status line payload: `pr` (`#123 ✓ approved`, `changes requested`, `pending`, `draft`), `worktree` (`🌳 name`, with `:branch` when it differs from the git branch shown), `agent` (`🤖 name` for `claude --agent` sessions), and `lines` (`+156 −23`, hidden when both counts are zero). Each is on by default, can be toggled through `segments`, hides when Claude Code doesn't send its field, and drops before the cache segment on narrow terminals

## [2.1.0] - 2026-11-02

### Added
- A `cache` segment on line 2 shows a prompt-cache countdown (`♻️ 4m`, `<1m`, `1h`) from the `prompt_cache` payload field while the cache is warm, turns yellow under two minutes, and drops first on narrow terminals
- The spend segment now renders from `rate_limits.spend_limit` in the status line payload (Claude apps gateway) with no opt-in, credential, cache, or network work, and appends whole-dollar `used_usd/limit_usd` when the payload carries both
- The installer sets `refreshInterval: 30` on the status line so duration and reset countdowns stay current while idle, and keeps a positive value you already set

### Removed
- The model-name guess for a 1M context window. The status line now trusts `context_window_size` from Claude Code; the "1M context" suffix is still stripped from the displayed model name

### Fixed
- The Keychain lookup now asks for the item whose account is `$USER` first, so an old account-less or legacy "unknown" item can no longer shadow the live credential, and it uses the `Claude Code-credentials-<sha256 prefix>` service name Claude Code writes when `CLAUDE_CONFIG_DIR` is set instead of always reading the default profile's item

### Changed
- Context tokens come from `context_window.total_input_tokens` when Claude Code sends it, falling back to summing `current_usage`

### Performance
- Stash presence is read from `git status --show-stash`, dropping one git process per render on git 2.35 and later; older git keeps the `refs/stash` probe

## [2.0.0] - 2026-08-27

### Changed
- Focused the status line on context, Git state, weekly pace, burst usage, duration, model, effort, stale-build detection, and the opt-in enterprise spend signal
- Removed the legacy cost, environmental-metric, pricing-manifest, and JSONL accounting pipeline
- Moved theme values into data-driven palettes and made the layout responsive to terminal width
- Scoped spend caches, locks, retry state, and debug logs to explicit `CLAUDE_CONFIG_DIR` profiles

### Added
- Five built-in themes with `NO_COLOR` support
- Config-file and environment-based segment selection
- Auto-compact-window awareness and stale Claude Code build detection
- Opt-in enterprise spend usage with non-blocking refresh, cache, retry cooldown, and profile isolation
- Bash 3.2-compatible terminal-cell measurement for CJK, emoji, combining marks, variation selectors, flags, and joined emoji
- Transactional installation with custom profile support, symlink-preserving settings updates, rollback, and complete regression coverage

### Fixed
- Locale-dependent parsing of JSON decimal percentages
- Invalid numeric settings aborting or changing meaning through octal arithmetic
- Git branch and dirty-state parsing for unborn, detached, conflicted, type-changed, colored, and localized repositories
- Empty responsive layouts when only a later-priority segment is enabled
- Cache-directory failures aborting or leaking errors into otherwise usable renders
- Incorrect sub-hour reset countdowns and malformed spend output
- Keychain credential fallback, compact hexadecimal decoding, cache validation, and refresh-lock ownership races
- Installer destination handling, quoted custom-profile commands, settings symlink preservation, and activation rollback
- Vacuous hot-path regression guards and incomplete theme/runtime coverage

### Security
- Kept OAuth credentials out of process arguments and disabled ambient curl configuration for authenticated requests
- Moved default debug logs out of shared temporary paths and enforced private permissions
- Added end-to-end terminal-control sanitization coverage
- Ignored the complete `.claude/` local-state directory

### Performance
- Disabled untracked-file enumeration and optional Git index locks for status probes
- Reworked trend history maintenance to avoid repeated full-string copying and unchanged rewrites
- Added failed-refresh cooldowns to prevent repeated credential and network work

## [1.0.0] - 2026-04-05

### Added
- 10-tier context bar with auto-compact awareness (168K/200K scaling)
- Smart pace indicator with dual-signal math (burn rate + pressure) and trend arrows
- 8-level burst indicator with colored bar and reset countdown
- Credit indicator for overage tracking (triggers at 100% usage)
- Rotating environmental metrics: water, power, data, 34 fun cost items, 7 absurd items
- All-time usage tracking from JSONL files with incremental per-file state
- Hybrid cold scan: fast streaming pipeline (~6s) for first run
- External pricing manifest (`anthropic_pricing.json`) for per-model cost calculation
- `CLAUDELINE_NO_NETWORK=1` kill switch to disable all network access
- `CLAUDELINE_DEBUG=1` for debug logging
- SHA-256 verified installer with staged downloads
- GitHub Actions CI (ubuntu + macos)
- 42 test suites

### Architecture
- Pure bash integer math (no `bc` dependency)
- `$REPLY` return pattern to eliminate subshells in hot path
- Rate limit data from Claude Code status line JSON (no API call needed)
- `lib/` module split: `statusline_display.sh`, `statusline_usage.sh`, `jsonl_parser.pl`
- `set -euo pipefail` with comprehensive input validation
