#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""从本机可用的 iOS 26+ iPhone 中选择测试目标，不创建或修改设备。"""
import json
import re
import subprocess
import sys


def choose_device(inventory):
    candidates = []
    for runtime, devices in inventory.get("devices", {}).items():
        version = re.search(r"\.iOS-(\d+)(?:-(\d+))?", runtime)
        if not version or int(version[1]) < 26:
            continue
        for device in devices:
            if device.get("isAvailable") and device.get("name", "").startswith("iPhone"):
                rank = (
                    device["name"] == "iPhone 17 Pro",
                    int(version[1]),
                    int(version[2] or 0),
                    device.get("state") == "Booted",
                    device["name"],
                )
                candidates.append((rank, device["udid"]))
    if not candidates:
        raise ValueError("未找到可用的 iOS 26+ iPhone 模拟器；请先在 Xcode 安装 runtime，或显式设置 YOYU_DESTINATION")
    return max(candidates)[1]


def main():
    try:
        output = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "--json"])
        print(choose_device(json.loads(output)))
    except (OSError, subprocess.CalledProcessError, ValueError, KeyError) as error:
        print(f"模拟器选择失败：{error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
