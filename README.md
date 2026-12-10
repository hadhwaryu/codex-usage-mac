# Codex Usage for macOS

A native macOS menu bar app and desktop widget for keeping track of your Codex allowance. See which quota is closest to running out, when it resets, and how many tokens you've used.

## What it shows

- **Menu bar** · The quota window with the least allowance remaining, with warnings at 25% and 10% remaining.
- **Popover** · All reported quota windows, local reset times, today's tokens, a rolling seven-day total when available, and the last successful refresh. Refresh manually or let the app check every two minutes while it runs.
- **Desktop widget** · Small and medium layouts with remaining allowance, reset timing, and today's tokens. The menu bar app supplies the data and macOS controls when the widget redraws.

## Build and run

You'll need macOS 14 or later, Apple Command Line Tools with the macOS 14 SDK or newer, and a signed-in Codex CLI. The app uses the system Python 3 interpreter at `/usr/bin/python3`, supplied by Apple's developer tools.

```sh
git clone https://github.com/hadhwaryu/codex-usage-mac.git
cd codex-usage-mac
bash build.sh
open "build/Codex Usage.app"
```

The build compiles for your Mac's architecture and ad hoc signs the app and widget. To add the widget, launch the app once, then right-click the desktop, select **Edit Widgets**, and search for **Codex Usage**. Keep the menu bar app running for fresh data.

## How usage is collected

The app queries the signed-in Codex CLI's app server for quota windows and daily token buckets. It looks for the CLI on its PATH, at standard Homebrew locations, and inside the ChatGPT app bundle. If usage is unavailable, check that Codex is signed in and try a manual refresh.

The app saves the latest usage snapshot to `~/Library/Application Support/Codex Usage Monitor/usage.json`. The sandboxed widget has read-only access to that file. Quota data is marked stale after ten minutes or after a reported reset passes. Missing token buckets are treated as unknown, so the seven-day total requires all seven daily buckets.

## Run the model checks

```sh
swiftc UsageSnapshot.swift Tests/main.swift -o /tmp/codex-usage-tests
/tmp/codex-usage-tests
```

These checks cover quota ordering, warning thresholds, token aggregation, and stale data. This is an independent project.
