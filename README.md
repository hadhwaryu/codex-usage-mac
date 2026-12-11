# Codex Usage for macOS

See how much of your Codex allowance is left, when it resets, and how many tokens you've used. Codex Usage is a native macOS menu bar app with small and medium desktop widgets.

## Where it shows up

| Where | What you see | How to open it |
| --- | --- | --- |
| **macOS menu bar** | One colored ring with the weekly percentage remaining inside it. Hover for the status or a stale-data notice. | Launch **Codex Usage** and look near the clock. |
| **Menu bar popover** | All reported allowance windows, local reset times, today's tokens, the rolling seven-day total when available, and the last successful refresh. | Click the ring. Use the circular-arrow button to refresh. |
| **Desktop widget** | Weekly allowance remaining, the next reset in local time, and tokens used over the past seven days when available. | Add **Codex Usage** in **Edit Widgets** and choose Small or Medium. |

### Sample display

This example uses illustrative values. Your reset date and token count come from your account.

```text
Menu bar                  Desktop widget
   ╭────╮                 ╭──────────────────────────╮
   │ 96 │                 │ Codex usage              │
   ╰────╯                 │ Weekly allowance         │
  Green ring              │ 96% remaining            │
                          │ Resets Thu, Dec 17        │
                          │ at 10:33 AM              │
                          │ Tokens · Past 7 days     │
                          │ 868,000                  │
                          ╰──────────────────────────╯
```

Click the menu bar badge to open a popover with today's usage and a manual refresh button.

```text
Codex usage                          ↻ Refresh
Weekly                               96% left
Resets Thu, Dec 17 at 10:33 AM
Tokens today                           124,000
Last 7 days                            868,000
Last successful refresh     Dec 10 at 11:57 AM
```

### Low and critical allowance

The menu bar and widget both use a colored ring with matching digits. The filled arc shows how much weekly allowance remains.

```text
100% ───────────────────── 26%   25% ─────── 10%   9% ────── 0%
             GREEN                     ORANGE           RED
```

| Weekly allowance left | Ring and number | Example |
| --- | --- | --- |
| 26%–100% | Green | **96** |
| 10%–25% | Orange | **18** |
| 0%–9% | Red | **7** |

The low-water mark is **25% remaining** and the critical range starts **below 10%**. There is no settings control for these cutoffs. To customize a local build, update the threshold checks in [UsageSnapshot.swift](UsageSnapshot.swift) and the matching popover tint checks in [QuotaRing.swift](QuotaRing.swift), then rebuild and relaunch the app.

## Build and run

You'll need macOS 14 or later, Apple's Command Line Tools with the macOS 14 SDK or newer, and a signed-in Codex CLI. The app uses `/usr/bin/python3` from Apple's developer tools.

```sh
git clone https://github.com/hadhwaryu/codex-usage-mac.git
cd codex-usage-mac
bash build.sh
open "build/Codex Usage.app"
```

The build compiles for your Mac's architecture and ad hoc signs the app and widget.

### Add the desktop widget

Launch the app at least once. Right-click your desktop, choose **Edit Widgets**, and search for **Codex Usage**. Pick the small or medium size and keep the menu bar app running so it can collect fresh data. macOS controls when the widget redraws.

## How usage data flows

```mermaid
flowchart LR
    CLI["Signed-in Codex CLI"] -->|Quota windows and daily token counts| App["Codex Usage menu bar app"]
    App --> Badge["Menu bar ring and popover"]
    App -->|Saves latest successful data| Cache["Local usage snapshot"]
    Cache --> Widget["Small or medium desktop widget"]
    App -->|Requests timeline reload| Widget
```

1. The app queries the Codex CLI on launch and every two minutes while running. You can also refresh from the popover.
2. The app updates the badge and popover, saves the snapshot to `~/Library/Application Support/Codex Usage Monitor/usage.json`, and asks macOS to reload the widget timeline.
3. The widget reads the saved snapshot. macOS controls when the widget redraws.

A quota is marked stale after ten minutes or when its reported reset passes. The seven-day token total requires a count for each of the past seven days, including today. If a count is missing, the widget shows **Unavailable** for tokens. The weekly allowance and token total can update independently.

If the allowance is missing, open the popover and click **Refresh**. Check that the Codex CLI is signed in if the refresh still returns no data. The app looks for the CLI on its PATH, in standard Homebrew locations, and inside the ChatGPT app bundle.

## Run the model checks

```sh
swiftc UsageSnapshot.swift Tests/main.swift -o /tmp/codex-usage-tests
/tmp/codex-usage-tests
```

The checks cover quota ordering, warning thresholds, token aggregation, and stale data.

Codex Usage for macOS is an independent project.
