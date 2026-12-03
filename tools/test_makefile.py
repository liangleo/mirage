#!/usr/bin/env python3
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
PASS_REPORT = "OHOS_REPORT_RESULT: stream=Tests run: 1, Failure: 0, Error: 0"

MOCK_HDC = '''#!/usr/bin/env python3
import json
import os
import sys

args = sys.argv[1:]
with open(os.environ["HDC_CALLS"], "a") as output:
    output.write(json.dumps(args) + "\\n")
if args == ["list", "targets"]:
    print(os.environ["HDC_TARGETS"])
    sys.exit(0)
command = args[2:] if args[:1] == ["-t"] else args
if command[:1] == ["install"]:
    sys.exit(int(os.environ.get("INSTALL_STATUS", "0")))
if command[:1] == ["shell"]:
    print(os.environ["TEST_REPORT"])
    sys.exit(int(os.environ.get("TEST_STATUS", "0")))
if command[:1] == ["rport"]:
    sys.exit(0)
sys.exit(99)
'''


class HarmonyMakefileTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="mirage-make-")
        self.addCleanup(self.temp.cleanup)
        directory = Path(self.temp.name)
        self.hdc = directory / "hdc"
        self.hdc.write_text(MOCK_HDC)
        self.hdc.chmod(0o755)
        self.hvigor = directory / "hvigorw"
        self.hvigor.write_text('#!/bin/sh\nexit "${BUILD_STATUS:-0}"\n')
        self.hvigor.chmod(0o755)
        self.calls = directory / "calls.jsonl"

    def run_make(self, target="test.harmony", device=None, targets="[Empty]", **environment):
        self.calls.write_text("")
        env = os.environ.copy()
        for name in ("HDC", "HDC_DEVICE", "HDC_TARGET", "HDC_T", "MAKEFLAGS", "MFLAGS"):
            env.pop(name, None)
        env.update(HDC_CALLS=str(self.calls), HDC_TARGETS=targets, TEST_REPORT=PASS_REPORT)
        env.update(environment)
        command = ["make", "--no-print-directory", target, f"HDC={self.hdc}", f"HVIGORW={self.hvigor}"]
        if device is not None:
            command.append(f"HDC_DEVICE={device}")
        result = subprocess.run(command, cwd=ROOT, env=env, capture_output=True, text=True, timeout=10)
        calls = [json.loads(line) for line in self.calls.read_text().splitlines()]
        return result, calls

    def test_no_device_skips_all_device_commands(self):
        for targets in ("[Empty]", "", "\n  \n[Empty]\n", "[Fail] hdc is unavailable"):
            with self.subTest(targets=targets):
                result, calls = self.run_make(targets=targets)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertIn("跳过单测运行", result.stdout)
                self.assertEqual(calls, [["list", "targets"]])

    def test_explicit_empty_device_does_not_auto_select(self):
        for device in ("", "[Empty]", "   "):
            with self.subTest(device=device):
                result, calls = self.run_make(device=device, targets="real-device")
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertIn("跳过单测运行", result.stdout)
                self.assertEqual(calls, [])

    def test_discovery_selects_one_real_device_once(self):
        for device in ("emulator-device", "[::1]:8710"):
            with self.subTest(device=device):
                result, calls = self.run_make(targets=f"[Empty]\n[Info] discovery\n  {device}  \nother-device")
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertEqual(calls[0], ["list", "targets"])
                self.assertEqual(len(calls), 3)
                self.assertEqual(calls[1][:3], ["-t", device, "install"])
                self.assertEqual(calls[2][:3], ["-t", device, "shell"])

    def test_explicit_device_is_used_for_install_and_tests(self):
        result, calls = self.run_make(device="selected-device", targets="other-device")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(len(calls), 2)
        self.assertEqual(calls[0][:3], ["-t", "selected-device", "install"])
        self.assertEqual(calls[1][:3], ["-t", "selected-device", "shell"])

    def test_install_failure_stops_before_test_execution(self):
        result, calls = self.run_make(device="selected-device", INSTALL_STATUS="9")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(len(calls), 1)
        self.assertEqual(calls[0][:3], ["-t", "selected-device", "install"])

    def test_failed_test_command_cannot_be_masked_by_success_text(self):
        result, calls = self.run_make(device="selected-device", TEST_STATUS="7")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(PASS_REPORT, result.stdout)
        self.assertEqual(len(calls), 2)

    def test_failure_report_or_missing_summary_fails(self):
        for report in ("Tests run: 1, Failure: 1, Error: 0", "runner terminated"):
            with self.subTest(report=report):
                result, _ = self.run_make(device="selected-device", TEST_REPORT=report)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("鸿蒙单测失败", result.stdout)

    def test_build_failure_stops_before_device_operations(self):
        result, calls = self.run_make(device="selected-device", BUILD_STATUS="6")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(calls, [])

    def test_hap_install_also_skips_without_device(self):
        result, calls = self.run_make(target="install.hap")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("跳过 HAP 安装", result.stdout)
        self.assertEqual(calls, [["list", "targets"]])

    def test_connect_requires_device(self):
        result, calls = self.run_make(target="connect.harmony")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("hdc 未发现设备", result.stdout)
        self.assertEqual(calls, [["list", "targets"]])


if __name__ == "__main__":
    unittest.main()
