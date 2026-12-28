<div align="center">

<h1>claudeline</h1>

**A two-line status line for Claude Code: context, Git, weekly pace, 5-hour usage and spend.**

[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)
[![Bash](https://img.shields.io/badge/bash-3.2+-4EAA25?logo=gnubash&logoColor=white)](https://www.gnu.org/software/bash/)
[![Claude Code](https://img.shields.io/badge/Claude_Code-status_line-000?logo=anthropic&logoColor=white)](https://claude.ai/)

<img src="docs/assets/claudeline-screenshot.png" alt="claudeline running in a terminal, with context, repo, model and thinking effort on line 1 and context size, weekly pace, 5-hour usage and session time on line 2" width="900">

</div>

- [What it shows](#what-it-shows)
- [Quick start](#quick-start)
- [Context bar](#context-bar)
- [Smart pace indicator](#smart-pace-indicator)
- [Burst indicator](#burst-indicator)
- [Spend indicator](#spend-indicator)
- [Performance](#performance)
- [Configuration](#configuration)
- [Privacy and network access](#privacy-and-network-access)
- [Requirements](#requirements)
- [Uninstall](#uninstall)

## What it shows

```
💭 ███░░░░░░░  ·  claudeline/main  ·  Claude Opus 5.5  ·  🧠high
    120K/400K  ·  ♨️→  ·  💥▃  ·  ⏱️ 45m
```

To hide a segment, list the ones you want to keep in [`segments`](#configuration). When the terminal is too narrow, segments drop from the end of each line.

| Segment | Example | What it tells you |
|---------|---------|-------------------|
| `context` | `💭 ███░░░░░░░` | How full the session is against its auto-compact window. [Tiers](#context-bar) |
| `git` | `api/main*+↑1↓2$` | Repo and branch. `*` unstaged, `+` staged, `↑` ahead, `↓` behind, `$` stash present |
| `model` | `Claude Opus 5.5` | Active model |
| `effort` | `🧠high` | Thinking level: `🌱low`, `💭med`, `🧠high`, `⚡xhi` or `🔥max`. `💭think` when thinking is on without one of those levels |
| `spend` | `💰 63%` | Share of a monthly spend limit used, when your account has one. [Details](#spend-indicator) |
| `tokens` | `120K/400K` | Tokens in context and the auto-compact window |
| `pace` | `♨️→` | Weekly usage against an even pace, and which way it's heading. [Details](#smart-pace-indicator) |
| `burst` | `💥▃` | 5-hour rate limit used. [Details](#burst-indicator) |
| `duration` | `⏱️ 45m` | Session time |
| `stale` | `🆕 →2.1.340` | A different Claude Code version is installed than the one running. Restart to pick it up |
| `cache` | `♻️ 4m` | Time left on the prompt cache. Yellow under two minutes, hidden once it expires |

## Quick start

```bash
curl -fsSL https://raw.githubusercontent.com/CodesWhat/claudeline/main/install.sh | bash
```

You can read the [install script](install.sh) first. It checks the SHA-256 hash of every file it downloads before installing anything.

Then restart Claude Code.

<details>
<summary>Optional: create a config file</summary>

Settings can live in `~/.claude/claudeline.conf`:

```bash
# ~/.claude/claudeline.conf
theme=nord
segments=context,spend,git,pace,burst,duration,tokens,effort,model,stale,cache
```

Env vars override config file values. All keys are optional.

Available keys: `theme`, `segments`, `no_color`, `debug`, `debug_log`, `trend_window`, `trend_history_max_age`, `spend`, `spend_icon`, `no_network`, `extra_usage_ttl`.

</details>

<details>
<summary>Manual installation</summary>

1. Download the runtime files:
   ```bash
   mkdir -p ~/.claude/lib
   curl -fsSL https://raw.githubusercontent.com/CodesWhat/claudeline/main/statusline.sh -o ~/.claude/statusline.sh
   curl -fsSL https://raw.githubusercontent.com/CodesWhat/claudeline/main/lib/statusline_themes.sh -o ~/.claude/lib/statusline_themes.sh
   curl -fsSL https://raw.githubusercontent.com/CodesWhat/claudeline/main/lib/statusline_display.sh -o ~/.claude/lib/statusline_display.sh
   curl -fsSL https://raw.githubusercontent.com/CodesWhat/claudeline/main/lib/statusline_usage.sh -o ~/.claude/lib/statusline_usage.sh
   chmod 700 ~/.claude/statusline.sh
   ```

2. Add to your `~/.claude/settings.json`:
   ```json
   {
     "statusLine": {
       "type": "command",
       "command": "~/.claude/statusline.sh",
       "padding": 0,
       "refreshInterval": 30
     }
   }
   ```

   `refreshInterval` re-runs the status line every 30 seconds, which keeps the duration and reset countdowns current while Claude Code is idle. The installer sets it for you and keeps your existing numeric interval if it's at least one second.

3. Restart Claude Code

</details>

## Context bar

The bar has eight tiers. It uses [Claude Code's reported context percentage](https://code.claude.com/docs/en/statusline#context-window-fields) on 2.1.336 and later. The tier changes at these thresholds. Color names are for the default theme. Nord and Gruvbox reuse some colors across tiers.

| Range | Color | Icon | Meaning |
|-------|-------|------|---------|
| 0-14% | Cyan | ✨ | Fresh |
| 15-29% | Lime | 🌱 | Growing |
| 30-49% | Yellow | 💭 | Thinking |
| 50-64% | Orange | 🧠 | Working hard |
| 65-74% | Coral | 🔥 | Hot |
| 75-84% | Red | 💾 | Compact zone |
| 85-94% | Hot pink | 🫠 | Past compact zone |
| 95%+ | Magenta | 💀 | Near hard wall |

<details>
<summary>How the window size is worked out</summary>

claudeline estimates the window under the bar from `CLAUDE_CODE_AUTO_COMPACT_WINDOW`, then per-model and top-level `autoCompactWindow` settings. The usual default on a 1M model is 400K starting with Claude Code 2.1.334. Earlier versions default to the full window. Without a version, claudeline assumes the 400K default on 1M models.

A launch flag or a resumed session can change the window without changing those files. If the reported percentage on 2.1.336+ differs from the estimate by more than one percentage point, you'll see the count and percentage together, like `400K · 40%`. Older builds report usage against the physical window, so claudeline calculates the bar from the count when a smaller cap applies. It also uses the count when the percentage is missing.

</details>

## Smart pace indicator

Compares your weekly usage with an even pace through the 7-day window.

There are two signals, and the worse one wins.

- **Burn rate** is how fast you're going: `(pct / days_elapsed) × 7 / 100`
- **Pressure** is how thin the rest of the week's budget is: `days_remaining / budget_remaining_in_days`

`effective = max(burn_rate, pressure)`

Above 1.0 is over pace and below 1.0 is under. Pressure climbs faster when little budget is left. At 91% on Monday 8pm with a Thursday 1pm reset, burn rate is 1.48 (🥵) but pressure is 4.29 (🚨), because 9% has to last 2.7 days.

Until you've used 10% of the week, burn rate can't raise a warning, because a percent or two early on says little.

The emoji is the pace and the arrow is the trend, so `👌→` is on pace and stable, and `🔥↑` is hot and getting hotter. At 100% it shows the time until reset: `🚨 -1.2d`.

<details>
<summary><strong>Pace emoji tiers</strong></summary>

| Effective rate | Emoji | State |
|-------|-------|-------|
| < 0.3 | ❄️ | Way under pace |
| 0.3-0.6 | 🧊 | Under pace |
| 0.6-0.85 | 🙂 | Comfortable |
| 0.85-1.15 | 👌 | On pace |
| 1.15-1.4 | ♨️ | Warming |
| 1.4-1.8 | 🥵 | Hot |
| 1.8-2.5 | 🔥 | Very hot |
| ≥ 2.5 | 🚨 | Critical |

</details>

<details>
<summary><strong>Trend arrows</strong></summary>

The arrow compares how fast your usage is rising with the rate that would use exactly 100% in 7 days, about 0.01% a minute.

| Velocity | Arrow | Meaning |
|----------|-------|---------|
| > 3x sustainable | ↑ | Heating fast |
| 1.5-3x sustainable | ↗ | Warming up |
| 0.5-1.5x sustainable | → | Stable |
| 0.1-0.5x sustainable | ↘ | Cooling down |
| < 0.1x sustainable | ↓ | Cooling fast |

Usage samples are kept about every 30 seconds for the last 15 minutes, then one per 4 hours up to 24 hours. Older ones are deleted.

</details>

## Burst indicator

A colored bar for the 5-hour rate limit, shown once usage is above 0%. It alternates with the raw percent (`💥25%`), about 70 seconds of bar and then 30 seconds of percent. The raw percent has no countdown.

| Range | Bar | Color |
|-------|-----|-------|
| 1-12% | ▁ | cyan |
| 13-24% | ▂ | teal |
| 25-37% | ▃ | green |
| 38-49% | ▄ | yellow |
| 50-62% | ▅ | orange |
| 63-74% | ▆ | red |
| 75-87% | ▇ -135m | magenta + countdown |
| 88-99% | █ -90m | bright magenta + countdown |
| 100%+ | 🤑 -45m | limit + countdown |

While the bar is showing, a dimmed countdown gives the minutes until the 5-hour window resets once usage reaches 75% or the reset is under an hour away.

## Spend indicator

Two sources feed this segment, checked in this order:

1. **Gateway spend limits, automatic.** Behind a Claude apps gateway, Claude Code puts `rate_limits.spend_limit` in the status line payload. When it's there, claudeline renders it without reading a credential or using the network. If the payload also carries `used_usd` and `limit_usd`, the dollar amounts follow the percentage, rounded to whole dollars (e.g. `💰 63% $314/$500`). Hide it with `CLAUDELINE_SEGMENTS` like any other segment.
2. **Opt-in OAuth `extra_usage`.** When the payload has no spend limit, claudeline can read the monthly limit from your Claude account. It skips that if the environment selects Bedrock, Vertex or Foundry, or sets `ANTHROPIC_API_KEY`, `ANTHROPIC_AUTH_TOKEN` or `ANTHROPIC_BASE_URL`.

**The OAuth source is off by default.** It's for enterprise usage-based seats, where a monthly spend cap replaces or sits beside the weekly and 5-hour limits. It shows the percentage of the monthly cap used:

```
💰 68%
```

An unlimited account (a null `monthly_limit`) shows `💰 ∞`. The percentage has its own color scale, one tier per 10%, and gets a 💀 once the spend limit is reached or usage hits 100% (e.g. `💰 103%💀`).

Color names are for the default theme. Nord and Gruvbox reuse some colors across tiers.

| Range | Color |
|-------|-------|
| 0-9% | cyan |
| 10-19% | teal |
| 20-29% | green |
| 30-39% | lime |
| 40-49% | yellow |
| 50-59% | orange |
| 60-69% | coral |
| 70-79% | red |
| 80-89% | hot pink |
| 90-99% | magenta |
| 100%+ | white-hot |

Both sources share the same icon, color scale, and 💀 behavior. Enable the OAuth source with `CLAUDELINE_SPEND=1` or `spend=1` in `claudeline.conf`. It's off by default because most accounts don't have `extra_usage`. The leading icon defaults to 💰 and can be changed with `CLAUDELINE_SPEND_ICON` or `spend_icon` in `claudeline.conf`.

## Performance

Each render runs `jq` once on the Claude Code payload and formats the lines in Bash. Inside a repository it also makes read-only Git calls that skip untracked files and take no optional locks. Rate limits come from the payload, so a default render makes no network calls.

The opt-in spend indicator reads its cache synchronously and refreshes stale data in the background. After the cache expires, the reading shows `(stale)` for up to one more cache interval, then disappears. By default that's ten minutes fresh and ten minutes stale. A failed refresh waits 60 seconds before retrying, or longer if a 429 or 503 response asks for it in `Retry-After`. See [Privacy and network access](#privacy-and-network-access) for that one optional request.

## Configuration

| Variable | Effect |
|----------|--------|
| `CLAUDELINE_CONF=/path` | Config file to read (default: `claudeline.conf` in `$CLAUDE_CONFIG_DIR`, or `~/.claude`) |
| `CLAUDELINE_THEME=nord` | Theme: `vibey` (default), `dark`, `light`, `nord`, `gruvbox` |
| `CLAUDELINE_SEGMENTS=context,git,pace` | Show only listed segments. Available: `context`, `spend`, `git`, `pace`, `burst`, `duration`, `tokens`, `effort`, `model`, `stale`, `cache` |
| `NO_COLOR=1` | Disables all color output ([spec](https://no-color.org)) |
| `CLAUDELINE_DEBUG=1` | Enables private debug logging under the active Claude config profile (`~/.claude/.claudeline/debug.log` by default) |
| `CLAUDELINE_DEBUG_LOG=/path` | Custom debug log path (requires `CLAUDELINE_DEBUG=1`) |
| `TREND_WINDOW=900` | Trend arrow sample window in seconds (default: 900) |
| `TREND_HISTORY_MAX_AGE=86400` | Max age for trend history entries in seconds (default: 86400) |
| `CLAUDELINE_SPEND=1` | Opt in to the OAuth `extra_usage` source of the [spend indicator](#spend-indicator) (default: off). Gateway spend limits in the payload show without it |
| `CLAUDELINE_SPEND_ICON=🪙` | Leading icon for the spend indicator (default: `💰`) |
| `CLAUDELINE_NO_NETWORK=1` | Never fetch spend, even with `CLAUDELINE_SPEND=1` |
| `EXTRA_USAGE_TTL=600` | Spend cache TTL in seconds (default: 600) |

**Local data stored** in `~/.claude-usage.d/` by default, or `$CLAUDE_CONFIG_DIR/.claude-usage.d/` for an explicit profile (created with `chmod 700`):

| File | Purpose |
|------|---------|
| `.usage-history` | Rolling 24h usage samples for trend arrows |
| `.extra-usage-cache` | Cached spend segment fields (only written when `CLAUDELINE_SPEND=1`) |
| `.extra-usage-cache.retry` | Short retry cooldown after a failed spend refresh |
| `.extra-usage-fetch.lock` | Lock that keeps several panes from refreshing spend at once |

## Privacy and network access

By default claudeline makes no network calls. Opting into the [spend indicator](#spend-indicator) (`CLAUDELINE_SPEND=1`) adds one API call to `https://api.anthropic.com/api/oauth/usage`. It's a `GET` with the credential, the `Accept`, beta and user-agent headers it needs, and no body. Nothing else in claudeline touches the network.

claudeline reads the OAuth token and never refreshes it or writes it back. A refresh can rotate the token, and racing Claude Code's own refresh could log you out. It looks in:

- **macOS:** the `Claude Code-credentials` entry in Keychain, via `security find-generic-password`. With `CLAUDE_CONFIG_DIR` set, the name gets a `-<first 8 hex of its SHA-256>` suffix
- **Fallback (all platforms):** `${CLAUDE_CONFIG_DIR:-~/.claude}/.credentials.json`

The fetch runs in the background behind a lock, so several panes don't all call the endpoint. It's skipped while the cached value is fresh (`EXTRA_USAGE_TTL`, default 600s), and a failed refresh waits before it retries.

| Variable | Effect |
|----------|--------|
| `CLAUDELINE_SPEND=1` | Turns the spend fetch on (default: off) |
| `CLAUDELINE_NO_NETWORK=1` | Disables the spend fetch even when `CLAUDELINE_SPEND=1` is set |
| `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` | Any nonempty value also disables the spend fetch. Eligible cached readings still expire normally |
| `CLAUDELINE_DEBUG=1` | Enables private debug logging under the active Claude config profile |

## Requirements

The installer needs [`jq`](https://jqlang.github.io/jq/), `git`, `curl` and `perl`. After that, claudeline needs Bash 3.2 or later, `jq` and `git`. The opt-in [spend indicator](#spend-indicator) also needs `curl`, plus `perl` for the Keychain read on macOS.

## Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/CodesWhat/claudeline/main/uninstall.sh | bash
```

The helper honors an exported `CLAUDE_CONFIG_DIR`, preserves absolute or relative `settings.json` links, and leaves unrelated settings and cached history intact. Then restart Claude Code.

## License

[MIT](LICENSE)
