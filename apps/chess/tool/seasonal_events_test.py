"""Exercise the operator CLI against a temporary config with no network."""

from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).with_name("seasonal_events.py")


class SeasonalEventsTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / "config.json"
        self.path.write_text('{"ads":{"banner":false},"app":{"secretReset":false}}', encoding="utf-8")

    def invoke(self, *args, check=True):
        return subprocess.run(
            [sys.executable, str(SCRIPT), "--config", str(self.path), *args],
            check=check,
            capture_output=True,
            text=True,
        )

    def config(self):
        return json.loads(self.path.read_text(encoding="utf-8"))

    def active_on(self, day, event):
        self.assertIn(f"Active on {day}: {event}", self.invoke("status", "--on", day).stdout)

    def test_legacy_defaults_and_inclusive_windows(self):
        self.active_on("2026-10-28", "none")
        self.active_on("2026-12-20", "newyear")
        self.invoke("window", "newyear", "2026-12-25", "2027-01-05")
        self.active_on("2026-12-24", "none")
        self.active_on("2026-12-25", "newyear")
        self.active_on("2027-01-05", "newyear")
        self.active_on("2027-01-06", "none")

    def test_select_switch_off_and_preserve_unrelated_data(self):
        original = self.config()
        original.update({"opaque": ["текст"], "version": 1})
        original["app"]["events"] = {"halloween": {"opaque": "keep"}, "future": ["keep"]}
        self.path.write_text(json.dumps(original), encoding="utf-8")
        for event in ("halloween", "newyear"):
            self.invoke("window", event, "2026-12-25", "2027-01-05")
        self.active_on("2026-12-25", "halloween")
        for event in ("newyear", "halloween", "newyear", "none"):
            self.invoke("off") if event == "none" else self.invoke("select", event)
            self.active_on("2026-12-25", event)
        updated = self.config()
        for event in ("newyear", "halloween"):
            self.assertTrue(updated["app"]["events"][event]["off"])
            self.assertEqual(updated["app"]["events"][event]["from"], "2026-12-25")
            self.assertEqual(updated["app"]["events"][event]["to"], "2027-01-05")
        self.assertEqual(updated["app"]["events"]["halloween"]["opaque"], "keep")
        self.assertEqual(updated["app"]["events"]["future"], ["keep"])
        del updated["app"]["events"]
        del original["app"]["events"]
        self.assertEqual(updated, original)

    def test_reject_invalid_inputs_without_replacing_config(self):
        for args in (
            ("window", "newyear", "2027-02-29", "2027-03-10"),
            ("window", "newyear", "2027-03-10", "2027-03-09"),
            ("window", "newyear", "2027-3-01", "2027-03-09"),
            ("select", "summer"),
        ):
            old = self.path.read_bytes()
            self.assertNotEqual(self.invoke(*args, check=False).returncode, 0)
            self.assertEqual(self.path.read_bytes(), old)
        for bad in (b"oops", b"[]", b'{"version":2}', b'{"app":{"events":[]}}', b'{"ads":NaN}'):
            self.path.write_bytes(bad)
            self.assertNotEqual(self.invoke("off", check=False).returncode, 0)
            self.assertEqual(self.path.read_bytes(), bad)

    def test_concurrent_writers_preserve_both_windows(self):
        old_inode = self.path.stat().st_ino
        self.path.chmod(0o640)
        with ThreadPoolExecutor(max_workers=3) as pool:
            jobs = [
                pool.submit(self.invoke, "window", "halloween", "2027-10-01", "2027-10-02"),
                pool.submit(self.invoke, "window", "newyear", "2027-12-01", "2027-12-02"),
                pool.submit(self.invoke, "off"),
            ]
            for job in jobs:
                job.result()
        self.assertNotEqual(self.path.stat().st_ino, old_inode)
        self.assertEqual(self.path.stat().st_mode & 0o777, 0o640)
        self.assertEqual(
            self.config()["app"]["events"],
            {
                "halloween": {"off": True, "from": "2027-10-01", "to": "2027-10-02"},
                "newyear": {"off": True, "from": "2027-12-01", "to": "2027-12-02"},
            },
        )


if __name__ == "__main__":
    unittest.main()
