"""Fetch quota windows and daily usage through the signed-in Codex app server."""
import json
import os
from pathlib import Path
import queue
import shutil
import subprocess
import sys
import threading
import time


def read_usage(executable):
    with subprocess.Popen(
        [executable, "app-server", "--listen", "stdio://"],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
        text=True, cwd=Path.home(),
    ) as server:
        messages = queue.Queue()

        def receive():
            try:
                for line in server.stdout:
                    try:
                        messages.put(json.loads(line))
                    except json.JSONDecodeError:
                        continue
            finally:
                messages.put(None)

        def send(method, request_id=None, params=None):
            message = {"method": method}
            if request_id is not None:
                message["id"] = request_id
            if params is not None:
                message["params"] = params
            server.stdin.write(json.dumps(message) + "\n")
            server.stdin.flush()

        def receive_until(pending, deadline):
            replies = {}
            while pending:
                timeout = deadline - time.monotonic()
                if timeout <= 0:
                    break
                try:
                    message = messages.get(timeout=timeout)
                except queue.Empty:
                    break
                if message is None:
                    break
                if isinstance(message, dict) and message.get("id") in pending:
                    request_id = message["id"]
                    replies[request_id] = message.get("result")
                    pending.remove(request_id)
            return replies

        threading.Thread(target=receive, daemon=True).start()
        try:
            deadline = time.monotonic() + 15
            send("initialize", 1, {"clientInfo": {"name": "mac_usage_monitor", "version": "1.0.0"}})
            if receive_until({1}, deadline).get(1) is None:
                return {}
            send("initialized")
            send("account/rateLimits/read", 2)
            send("account/usage/read", 3)
            replies = receive_until({2, 3}, deadline)
            result = {}
            limits = replies.get(2)
            if limits is not None and "rateLimits" in limits:
                meters = limits.get("rateLimitsByLimitId") or {"codex": limits["rateLimits"]}
                result["quotas"] = []
                for key, meter in sorted(meters.items(), key=lambda item: (item[0] != "codex", item[0])):
                    for slot in ("primary", "secondary"):
                        if window := meter.get(slot):
                            result["quotas"].append({
                                "usedPercent": window["usedPercent"],
                                "windowDurationMins": window.get("windowDurationMins"),
                                "resetsAt": window.get("resetsAt"),
                                "meter": (meter.get("limitName") or key) if key != "codex" else None,
                            })
            usage = replies.get(3)
            if usage is not None and isinstance(usage.get("dailyUsageBuckets"), list):
                result["buckets"] = usage["dailyUsageBuckets"]
            return result
        finally:
            if server.poll() is None:
                server.kill()


if __name__ == "__main__":
    bundled = "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex"
    common = ("/opt/homebrew/bin/codex", "/usr/local/bin/codex", bundled)
    executable = shutil.which("codex") or next((path for path in common if os.access(path, os.X_OK)), None)
    try:
        result = read_usage(executable) if executable else {}
    except (OSError, ValueError, KeyError, TypeError):
        result = {}
    json.dump(result, sys.stdout)
