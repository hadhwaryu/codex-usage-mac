# Codex Usage for macOS

Track your weekly Codex allowance from the macOS menu bar or desktop. Both surfaces show the percentage remaining in a colored ring. Click the menu bar badge for more detail or check the widget for the reset time and seven-day token total.

[Build and run](#build-and-run) · [Add the widget](#add-the-desktop-widget) · [Understand the colors](#low-and-critical-allowance)

![Three small Codex Usage widgets showing green at 96%, orange at 18%, and red at 7%, with reset time and seven-day tokens below.](docs/images/widget-quota-colors.png)

*Rendered from the widget using sample allowance, reset, and token values.*

## Where it shows up

| Where | What you see | How to open it |
| --- | --- | --- |
| **macOS menu bar** | One colored ring with the weekly percentage remaining inside it. Hover for the status or a stale-data notice. | Launch **Codex Usage** and look near the clock. |
| **Menu bar popover** | All reported allowance windows, local reset times, today's tokens, the rolling seven-day total when available, and the last successful refresh. | Click the ring. Use the circular-arrow button to refresh. |
| **Desktop widget** | Weekly allowance remaining, the next reset in local time, and tokens used over the past seven days when available. | Add **Codex Usage** in **Edit Widgets** and choose Small or Medium. |

### Sample popover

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

The filled arc and the number both show how much weekly allowance remains. The menu bar and desktop widget use the same thresholds.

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
flowchart TD
    CLI["Signed-in Codex CLI"] -->|Quota windows and daily token counts| App["Codex Usage menu bar app"]
    App --> Badge["Menu bar ring and popover"]
    App -->|Saves latest successful data| Cache["Local usage snapshot"]
    Cache --> Widget["Small or medium desktop widget"]
    App -->|Requests timeline reload| Widget
```

1. The app queries the Codex CLI on launch and every two minutes while running. You can also refresh from the popover.
2. The app updates the badge and popover, saves the snapshot to `~/Library/Application Support/Codex Usage Monitor/usage.json`, and asks macOS to reload the widget timeline.
3. The widget reads the saved snapshot. macOS controls when the widget redraws.

The snapshot contains reported quota windows, token counts, and refresh times. It stays on disk in your user Library, where the sandboxed widget has read-only access. The menu bar app delegates account access to the signed-in Codex CLI.

## Troubleshooting

| What you see | What it means |
| --- | --- |
| **Allowance unavailable** | The widget has no reported weekly allowance. Open the menu bar badge and refresh. If allowance data is still missing, check that the Codex CLI is signed in. The app looks on its PATH, in standard Homebrew locations, and inside the ChatGPT app bundle. |
| **Quota data is stale** | The last quota refresh was at least ten minutes ago or the reported reset passed after that refresh. Keep the menu bar app running and refresh it from the popover. macOS schedules the widget redraw. |
| **7-day tokens · Unavailable** | The rolling total needs a token count for each of the seven days including today. Weekly allowance can still be visible while token history is incomplete. |

## Run the model checks

```sh
swiftc UsageSnapshot.swift Tests/main.swift -o /tmp/codex-usage-tests
/tmp/codex-usage-tests
```

The checks cover quota ordering, warning thresholds, token aggregation, and stale data.

Codex Usage for macOS is an independent project.
