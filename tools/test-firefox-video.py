#!/usr/bin/env python3
"""Test hardware/codec branches and runtime-only preferences."""
import importlib.machinery
import importlib.util
from pathlib import Path
import tempfile
import unittest

script = Path(__file__).resolve().parents[1] / "system_files/usr/bin/hiyori-firefox-video"
loader = importlib.machinery.SourceFileLoader("video", str(script))
spec = importlib.util.spec_from_loader(loader.name, loader)
video = importlib.util.module_from_spec(spec)
loader.exec_module(video)

H264 = " VAProfileH264High : VAEntrypointVLD\n"
VP9 = " VAProfileVP9Profile0 : VAEntrypointVLD\n"
AV1 = " VAProfileAV1Profile0 : VAEntrypointVLD\n"


class Tests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.sys = self.root / "sys"
        self.disabled = self.root / "disabled"
        self.device = self.sys / "bus/pci/devices/0000:00:02.0"
        for path, value in {
            self.sys / "class/dmi/id/sys_vendor": "Apple Inc.\n",
            self.sys / "class/dmi/id/product_name": "MacBookPro12,1\n",
            self.device / "class": "0x030000",
            self.device / "vendor": "0x8086",
            self.device / "device": "0x162b",
        }.items():
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(value)

    def test_legacy(self):
        self.assertTrue(video.eligible(self.sys))
        out = video.render(self.sys, self.disabled, lambda: H264)
        self.assertIn('pref("media.av1.enabled", false);', out)
        self.assertIn('pref("media.mediasource.vp9.enabled", false);', out)
        self.assertNotIn("lockPref", out)
        self.assertNotIn("force-enabled", out)
        self.assertNotIn("webm", out)

    def test_unknown_no_change(self):
        for data in ("", VP9, "VAProfileH264High : VAEntrypointEncSlice\n"):
            self.assertEqual(video.defaults(data), video.COMMENT)

    def test_supported_codecs_preserved(self):
        self.assertEqual(video.defaults(H264 + VP9 + AV1), video.COMMENT)
        self.assertNotIn("vp9", video.defaults(H264 + VP9))
        self.assertNotIn("av1", video.defaults(H264 + AV1))

    def test_modern_or_other_model_never_probed(self):
        def fail():
            self.fail("must not probe unrelated GPU")
        (self.device / "device").write_text("0x9a49")
        self.assertEqual(video.render(self.sys, self.disabled, fail), video.COMMENT)
        (self.device / "device").write_text("0x162b")
        (self.sys / "class/dmi/id/product_name").write_text("MacBookPro15,2")
        self.assertEqual(video.render(self.sys, self.disabled, fail), video.COMMENT)

    def test_multi_gpu_and_opt_out(self):
        def fail():
            self.fail("must not probe")
        second = self.device.parent / "0000:01:00.0"
        second.mkdir()
        (second / "class").write_text("0x030200")
        self.assertEqual(video.render(self.sys, self.disabled, fail), video.COMMENT)
        (second / "class").unlink()
        self.disabled.touch()
        self.assertEqual(video.render(self.sys, self.disabled, fail), video.COMMENT)

    def test_runtime_replace_and_reset(self):
        path = self.root / "defaults.js"
        video.write_runtime(path, video.defaults(H264))
        self.assertEqual(path.stat().st_mode & 0o777, 0o644)
        self.assertIn("media.av1.enabled", path.read_text())
        video.write_runtime(path, video.COMMENT)
        self.assertEqual(path.read_text(), video.COMMENT)
        self.assertEqual(list(self.root.glob(".defaults-*")), [])


if __name__ == "__main__":
    unittest.main()
