"""Static invariants only: does not establish package availability or bootability."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]

class ConfigTests(unittest.TestCase):
    def test_desktop_and_input(self):
        packages = [line for line in (ROOT / 'live-build/config/package-lists/desktop.list.chroot').read_text().splitlines() if line and not line.startswith('#')]
        self.assertEqual(len(packages), len(set(packages)))
        self.assertTrue({'lxqt-core', 'sddm', 'openbox', 'network-manager', 'fcitx5-hangul', 'fonts-noto-cjk', 'firefox-esr', 'live-boot', 'live-config'} <= set(packages))
        self.assertNotIn('openssh-server', packages)

    def test_build_contract(self):
        script = '\n'.join((ROOT / f'scripts/{name}.sh').read_text() for name in ('build-iso', 'configure-iso', 'check-packages'))
        for value in ('--distribution trixie', '--architectures amd64', '--binary-images iso-hybrid', '--archive-areas main', '--debian-installer none', 'sha256sum', 'apt-get --simulate', 'mktemp -d'):
            self.assertIn(value, script)

    def test_live_account_is_created_only_by_debian_live_config(self):
        config = ROOT / 'live-build/config'
        packages = (config / 'package-lists/desktop.list.chroot').read_text().splitlines()
        self.assertIn('user-setup', packages, 'live-config skips account creation without user-setup')
        script = (ROOT / 'scripts/configure-iso.sh').read_text()
        self.assertIn('--apt-recommends false', script)
        self.assertIn('--debian-installer none', script)
        self.assertRegex(script, r"--bootappend-live 'boot=live components [^']*\busername=hiyori\b")
        for name in ('passwd', 'shadow', 'pam.d', 'sudoers', 'sudoers.d'):
            self.assertFalse((config / 'includes.chroot/etc' / name).exists(), name)

    def test_no_autologin_or_password_override(self):
        for path in (ROOT / 'live-build/config/includes.chroot').rglob('*'):
            if path.is_file():
                content = path.read_text().lower()
                self.assertNotIn('autologin', content)
                self.assertNotIn('password=', content)

    def test_ignore_artifacts(self):
        ignored = (ROOT / '.gitignore').read_text().splitlines()
        for pattern in ('/build/', '/artifacts/', '*.iso', '*.img', '*.log', '.env'):
            self.assertIn(pattern, ignored)

    def test_input_pair(self):
        profile = (ROOT / 'live-build/config/includes.chroot/etc/skel/.config/fcitx5/profile').read_text()
        self.assertIn('Name=keyboard-us', profile)
        self.assertIn('Name=hangul', profile)

if __name__ == '__main__':
    unittest.main(verbosity=2)
