import importlib.util
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location('export_source', ROOT / 'scripts/export-source.py')
export_source = importlib.util.module_from_spec(spec)
spec.loader.exec_module(export_source)


class WorkflowTests(unittest.TestCase):
    def test_nonempty_configuration_directory_is_preserved(self):
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)
            marker = directory / 'keep.txt'
            marker.write_text('original')
            result = subprocess.run([ROOT / 'scripts/configure-iso.sh', directory],
                                    capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertEqual(marker.read_text(), 'original')
            self.assertIn('Refusing to overwrite', result.stderr)

    @unittest.skipUnless(shutil.which('lb'), 'actual live-build is not installed')
    def test_actual_live_build_configuration_generation(self):
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)
            subprocess.run([ROOT / 'scripts/configure-iso.sh', directory], check=True,
                           stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
            expected = {'bootstrap': ['LB_DISTRIBUTION="trixie"'],
                        'binary': ['LB_BOOTLOADERS="syslinux grub-efi"', 'LB_DEBIAN_INSTALLER="none"',
                                   'keyboard-layouts=us keyboard-options=korean:ralt_hangul'],
                        'chroot': ['LB_SECURITY="true"', 'LB_UPDATES="true"'],
                        'common': ['LB_APT_RECOMMENDS="false"', 'LB_APT_SECURE="true"']}
            for name, values in expected.items():
                generated = (directory / 'config' / name).read_text()
                for value in values:
                    self.assertIn(value, generated)
            for relative in ('etc/skel/.config/lxqt/panel.conf',
                             'usr/share/sddm/themes/hiyori/Main.qml'):
                self.assertEqual((directory / 'config/includes.chroot' / relative).read_bytes(),
                                 (ROOT / 'live-build/config/includes.chroot' / relative).read_bytes())
            fcitx_xcb = directory / 'config/includes.chroot/etc/skel/.config/fcitx5/conf/xcb.conf'
            self.assertIn('Allow Overriding System XKB Settings=False', fcitx_xcb.read_text())
            self.assertIn('LB_ARCHIVE_AREAS="main"', (directory / 'config/bootstrap').read_text())
            self.assertFalse((directory / 'config/package-lists/x600.list.chroot').exists())

    @unittest.skipUnless(shutil.which('lb'), 'actual live-build is not installed')
    def test_x600_build_is_opt_in_with_signed_efi_and_explicit_firmware(self):
        with tempfile.TemporaryDirectory() as temp:
            directory = Path(temp)
            subprocess.run([ROOT / 'scripts/configure-iso.sh', '--x600', directory], check=True,
                           stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
            config = directory / 'config'
            generated = '\n'.join((config / name).read_text() for name in ('bootstrap', 'binary', 'chroot'))
            for setting in ('LB_ARCHIVE_AREAS="main non-free-firmware"',
                            'LB_PARENT_ARCHIVE_AREAS="main non-free-firmware"',
                            'LB_FIRMWARE_CHROOT="false"', 'LB_FIRMWARE_BINARY="false"',
                            'LB_UEFI_SECURE_BOOT="enable"', 'LB_DEBIAN_INSTALLER="none"'):
                self.assertIn(setting, generated)
            packages = (config / 'package-lists/x600.list.chroot').read_text().splitlines()
            self.assertEqual({name for name in packages if name.startswith('firmware-')},
                             {'firmware-amd-graphics', 'firmware-realtek', 'firmware-linux-free',
                              'firmware-ath9k-htc', 'firmware-carl9170', 'firmware-iwlwifi', 'firmware-mediatek'})
            self.assertTrue({'bluez', 'iw'} <= set(packages))
            for name in ('collect-live-hardware.sh', 'measure-idle.py'):
                script = config / 'includes.chroot/usr/local/lib/hiyori-live-qa' / name
                self.assertEqual(script.read_bytes(), (ROOT / 'scripts' / name).read_bytes())
                self.assertTrue(os.access(script, os.X_OK))

    def make_repository(self, path):
        path.mkdir()
        subprocess.run(['git', 'init', '-q', '-b', 'test', path], check=True)
        (path / 'source.txt').write_text('preserve me\n')
        subprocess.run(['git', '-C', path, 'add', 'source.txt'], check=True)
        subprocess.run(['git', '-C', path, '-c', 'user.name=Export Test',
                        '-c', 'user.email=test@example.invalid', 'commit', '-qm', 'fixture'], check=True)

    def test_backup_roundtrip_contains_history_and_source(self):
        with tempfile.TemporaryDirectory() as temp:
            parent = Path(temp)
            root = parent / 'repo'
            self.make_repository(root)
            head = export_source.export(root, parent / 'export')
            self.assertEqual(len(head), 40)
            subprocess.run(['sha256sum', '-c', 'SHA256SUMS'], cwd=parent / 'export',
                           check=True, stdout=subprocess.DEVNULL)
            self.assertTrue((parent / 'export/hiyori.bundle').is_file())
            with self.assertRaises(FileExistsError):
                export_source.export(root, parent / 'export')

    def test_backup_refuses_dirty_tree_and_internal_destination(self):
        with tempfile.TemporaryDirectory() as temp:
            parent = Path(temp)
            root = parent / 'repo'
            self.make_repository(root)
            marker = root / 'untracked.txt'
            marker.write_text('keep this')
            with self.assertRaises(ValueError):
                export_source.export(root, parent / 'export')
            with self.assertRaises(ValueError):
                export_source.export(root, root / 'export')
            self.assertEqual(marker.read_text(), 'keep this')
            self.assertFalse((parent / 'export').exists())

    def test_performance_sampler_rejects_invalid_parameters(self):
        for arguments in (['--samples', '0'], ['--interval', '-1']):
            result = subprocess.run(['python3', ROOT / 'scripts/measure-idle.py',
                                     '--label', 'test-host', *arguments], capture_output=True)
            self.assertEqual(result.returncode, 2)

    def run_fake_builder(self, parent, build_status):
        # Only error-handling tests: no package installation, mount or real lb build.
        root = parent / 'repo'
        self.make_repository(root)
        scripts = root / 'scripts'
        scripts.mkdir()
        shutil.copy2(ROOT / 'scripts/build-iso.sh', scripts / 'build-iso.sh')
        for name in ('test-config', 'preflight', 'check-packages', 'configure-iso'):
            stub = scripts / f'{name}.sh'
            stub.write_text('#!/bin/sh\nexit 0\n')
            stub.chmod(0o755)
        bin_dir = root / 'bin'
        bin_dir.mkdir()
        lb = bin_dir / 'lb'
        lb.write_text('#!/bin/sh\nif [ "$1" = --version ]; then echo fixture-only; '
                      f'exit 0; fi\nexit {build_status}\n')
        lb.chmod(0o755)
        result = subprocess.run([scripts / 'build-iso.sh'], cwd=root,
                                env=os.environ | {'PATH': str(bin_dir) + ':' + os.environ['PATH']},
                                capture_output=True, text=True)
        return root, result

    def test_build_failure_status_survives_tee(self):
        with tempfile.TemporaryDirectory() as temp:
            root, result = self.run_fake_builder(Path(temp), 37)
            self.assertEqual(result.returncode, 37)
            self.assertIn('exit 37', result.stderr)
            self.assertEqual(len(list((root / 'artifacts').glob('*.log'))), 1)
            self.assertFalse(list((root / 'artifacts').glob('*.iso')))

    def test_successful_command_without_iso_is_not_reported_as_iso(self):
        with tempfile.TemporaryDirectory() as temp:
            root, result = self.run_fake_builder(Path(temp), 0)
            self.assertEqual(result.returncode, 1)
            self.assertIn('Expected ISO missing', result.stdout)
            self.assertFalse(list((root / 'artifacts').glob('*.sha256')))
