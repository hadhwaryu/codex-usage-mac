# Codex Usage for macOS

See how much of your Codex allowance is left, when it resets, and how many tokens you've used. Codex Usage is a native macOS menu bar app with small and medium desktop widgets.

![Codex Usage menu bar badge in light and dark appearances, showing 97% remaining, Low at 18%, Critical at 10%, and a full 100% ring](codex-menu-badge-proof.png)

*Illustration of the menu bar badge in light and dark appearances. The number inside the ring is the percentage of your allowance remaining.*

## At a glance

| Where | What you see |
| --- | --- |
| **Menu bar** | The ring shows the quota window with the least allowance remaining. **Low** appears at 25% or less and **Critical** at 10% or less. |
| **Popover** | Click the badge to see all reported quota windows, their reset times in your local time zone, today's tokens, and a rolling seven-day token total when available. The popover also shows the last successful refresh and has a **Refresh** button. |
| **Desktop widget** | Small and medium layouts show side-by-side **Daily** and **Weekly** columns with allowance, reset times, and token totals for today and the past seven days when available. |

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

Launch the app at least once. Right-click your desktop, choose **Edit Widgets**, and search for **Codex Usage**. Pick the small or medium size and keep the menu bar app running so it can collect fresh data. macOS controls when the widget redraws. If today's token count is missing, the Daily column shows the latest earlier count with its date, when available.

## Where the numbers come from

The app queries the signed-in Codex CLI's app server for quota windows and daily token counts. It looks for the CLI on its PATH, in standard Homebrew locations, and inside the ChatGPT app bundle. If you see **Usage unavailable**, check that Codex is signed in and click **Refresh** in the popover.

The app checks every two minutes while it runs and saves the latest snapshot to `~/Library/Application Support/Codex Usage Monitor/usage.json`. The sandboxed widget reads that snapshot. Quota data is marked stale after ten minutes or once a reported reset passes. The seven-day token total appears when all seven daily counts are available.

## Run the model checks

```sh
swiftc UsageSnapshot.swift Tests/main.swift -o /tmp/codex-usage-tests
/tmp/codex-usage-tests
```

The checks cover quota ordering, warning thresholds, token aggregation, and stale data.

Codex Usage for macOS is an independent project.
