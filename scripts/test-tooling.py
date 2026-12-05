#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""不需要模拟器的构建辅助脚本测试。"""
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("simulator_selector", ROOT / "select-simulator.py")
selector = importlib.util.module_from_spec(spec)
spec.loader.exec_module(selector)


class ToolingTests(unittest.TestCase):
    def test_prefers_booted_iphone_17_pro(self):
        inventory = {"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-26-5": [
            {"name": "iPhone 17 Pro", "udid": "preferred", "isAvailable": True, "state": "Booted"},
            {"name": "iPhone 17e", "udid": "other", "isAvailable": True, "state": "Booted"},
        ]}}
        self.assertEqual(selector.choose_device(inventory), "preferred")

    def test_preferred_model_is_stable_when_other_device_is_booted(self):
        inventory = {"devices": {
            "com.apple.CoreSimulator.SimRuntime.iOS-26-5": [
                {"name": "iPhone 17 Pro", "udid": "preferred", "isAvailable": True, "state": "Shutdown"}],
            "com.apple.CoreSimulator.SimRuntime.iOS-26-0": [
                {"name": "iPhone 17e", "udid": "other", "isAvailable": True, "state": "Booted"}],
        }}
        self.assertEqual(selector.choose_device(inventory), "preferred")

    def test_rejects_old_unavailable_and_ipad(self):
        inventory = {"devices": {
            "com.apple.CoreSimulator.SimRuntime.iOS-18-0": [
                {"name": "iPhone 16", "udid": "old", "isAvailable": True}],
            "com.apple.CoreSimulator.SimRuntime.iOS-26-0": [
                {"name": "iPad Pro", "udid": "ipad", "isAvailable": True},
                {"name": "iPhone 17", "udid": "missing", "isAvailable": False}],
        }}
        with self.assertRaises(ValueError):
            selector.choose_device(inventory)

    def test_selects_available_shutdown_device(self):
        inventory = {"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-26-0": [
            {"name": "iPhone 17", "udid": "ready", "isAvailable": True, "state": "Shutdown"}]}}
        self.assertEqual(selector.choose_device(inventory), "ready")

    def test_bundle_checker_requires_app(self):
        result = subprocess.run(
            ["python3", "-I", str(ROOT / "check-public-bundle.py"), "/missing"],
            capture_output=True, text=True
        )
        self.assertEqual(result.returncode, 2, result.stderr)

    def test_bundle_checker_detects_nested_private_config(self):
        with tempfile.TemporaryDirectory() as directory:
            app = Path(directory) / "Demo.app"
            nested = app / "PlugIns" / "Widget.appex"
            nested.mkdir(parents=True)
            command = ["python3", "-I", str(ROOT / "check-public-bundle.py"), str(app)]
            self.assertEqual(subprocess.run(command).returncode, 0)
            (nested / "LocalAIConfig.plist").write_text("synthetic-config")
            self.assertEqual(subprocess.run(command).returncode, 1)


if __name__ == "__main__":
    unittest.main()
