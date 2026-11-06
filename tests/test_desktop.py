"""Validate packaged UI paths, formats and security boundaries, not boot behavior."""
import configparser
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
INCLUDES = ROOT / 'live-build/config/includes.chroot'


def ini(path, ungrouped=False):
    parser = configparser.ConfigParser(interpolation=None)
    parser.optionxform = str
    content = path.read_text()
    parser.read_string(('[General]\n' if ungrouped else '') + content)
    return parser


class DesktopTests(unittest.TestCase):
    def test_panel_plugins_have_unique_definitions(self):
        panel = ini(INCLUDES / 'etc/skel/.config/lxqt/panel.conf', ungrouped=True)
        plugins = panel['panel1']['plugins'].split(',')
        self.assertEqual(len(plugins), len(set(plugins)))
        self.assertTrue({'fancymenu', 'taskbar', 'statusnotifier', 'volume'} <= set(plugins))
        for plugin in plugins:
            self.assertEqual(panel[plugin]['type'], plugin)
        self.assertEqual(panel['panel1']['position'], 'Bottom')
        self.assertTrue(panel['fancymenu'].getboolean('ownIcon'))
        self.assertTrue((INCLUDES / panel['fancymenu']['icon'].lstrip('/')).is_file())

    def test_default_assets_exist_and_palettes_agree(self):
        config = ini(INCLUDES / 'etc/skel/.config/lxqt/lxqt.conf')
        theme = config['General']['theme']
        self.assertTrue((INCLUDES / 'usr/share/lxqt/themes' / theme / 'lxqt-panel.qss').is_file())
        palette = ini(INCLUDES / 'usr/share/lxqt/palettes/Hiyori-Light')
        self.assertEqual(dict(config['Palette']), dict(palette['Palette']))
        file_manager = ini(INCLUDES / 'etc/skel/.config/pcmanfm-qt/lxqt/settings.conf')
        wallpaper = file_manager['Desktop']['Wallpaper']
        self.assertTrue((INCLUDES / wallpaper.lstrip('/')).is_file())
        self.assertFalse(file_manager['Volume'].getboolean('AutoRun'))

    def test_both_variants_are_complete(self):
        for variant in ('light', 'dark'):
            theme = INCLUDES / 'usr/share/lxqt/themes' / f'hiyori-{variant}'
            for qss in ('lxqt-panel', 'lxqt-runner', 'lxqt-notificationd'):
                style = (theme / f'{qss}.qss').read_text()
                self.assertEqual(style.count('{'), style.count('}'))
                self.assertNotIn('url(http', style)
            palette = ini(INCLUDES / f'usr/share/lxqt/palettes/Hiyori-{variant.title()}')
            self.assertEqual(len(palette['Palette']), 10)
            for color in palette['Palette'].values():
                self.assertRegex(color, r'^#[0-9a-fA-F]{6}$')
            ob_theme = INCLUDES / f'usr/share/themes/Hiyori-{variant.title()}/openbox-3/themerc'
            self.assertTrue(ob_theme.is_file())

    def test_svg_has_no_external_or_active_content(self):
        for path in INCLUDES.rglob('*.svg'):
            document = ET.fromstring(path.read_text())
            self.assertEqual(document.tag, '{http://www.w3.org/2000/svg}svg')
            for node in document.iter():
                self.assertNotIn(node.tag.split('}')[-1], ['script', 'image', 'foreignObject'])
                self.assertFalse(any(key.startswith('on') or 'href' in key for key in node.attrib))

    def test_sddm_theme_is_integrated_without_auth_overrides(self):
        settings = ini(INCLUDES / 'etc/sddm.conf.d/10-hiyori.conf')
        self.assertEqual(settings['General']['DisplayServer'], 'x11')
        theme = INCLUDES / 'usr/share/sddm/themes' / settings['Theme']['Current']
        metadata = ini(theme / 'metadata.desktop')['SddmGreeterTheme']
        self.assertEqual(metadata['QtVersion'], '6')
        self.assertTrue((theme / metadata['MainScript']).is_file())
        self.assertTrue((theme / metadata['ConfigFile']).is_file())
        self.assertNotIn('Autologin', settings)
        self.assertFalse((INCLUDES / 'etc/pam.d').exists())
        qml = (theme / 'Login.qml').read_text()
        self.assertNotRegex(qml, r'console\.(log|debug)|XMLHttpRequest|Process\s*\{')

    def test_required_session_dependencies_are_explicit(self):
        packages = set((ROOT / 'live-build/config/package-lists/desktop.list.chroot').read_text().splitlines())
        self.assertTrue({'libpam-systemd', 'dbus-user-session', 'polkitd', 'lxqt-sudo', 'wpasupplicant',
                         'qml6-module-qtquick-controls', 'qml6-module-qtquick-layouts',
                         'qml6-module-qtquick-templates', 'breeze-icon-theme', 'qt6-svg-plugins',
                         'pipewire-audio', 'wireplumber', 'gvfs'} <= packages)
        self.assertFalse((INCLUDES / 'etc/polkit-1/rules.d').exists())
        self.assertFalse(any('compton' in p or 'picom' in p for p in packages))
        self.assertFalse((INCLUDES / 'etc/skel/.config/autostart').exists())

    def test_generated_configuration_is_integrated(self):
        script = (ROOT / 'scripts/configure-iso.sh').read_text()
        for option in ('--apt-secure true', '--security true', '--updates true', '--apt-recommends false'):
            self.assertIn(option, script)
        self.assertNotIn('--debian-installer false', script)
        hook = ROOT / 'live-build/config/hooks/normal/0100-hiyori-openbox.hook.chroot'
        self.assertTrue(hook.stat().st_mode & 0o111)
