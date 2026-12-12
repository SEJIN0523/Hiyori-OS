"""Generate Miyabi A Form icons from the approved 64-unit vector paths."""

import argparse
import json
from pathlib import Path
from tempfile import gettempdir

ROOT = Path(__file__).resolve().parents[1]
ICON_ROOT = ROOT / "system_files/usr/share/icons"
INPUT = ROOT / "assets/miyabi/form.json"
SIZES = (16, 18, 22, 24, 32, 36, 44, 48, 64)
EXTRA_ALIASES = {
    "folder": ("dolphin", "org.hiyori.files", "org.hiyori.extract"),
    "terminal": ("konsole",),
    "video": ("haruna",),
    "sun": ("org.kde.systemsettings",),
    "control": ("org.hiyori.control",),
    "theme": ("org.hiyori.theme", "org.hiyori.theme-toggle"),
    "gauge": ("org.hiyori.monitor",),
    "notepad": ("org.hiyori.notepad",),
    "sticky": ("org.hiyori.notes",),
}
SMALL_PATHS = {
    "folder": "M5 20V15Q5 8 12 8H22Q25 8 27 11L30 15H52Q59 15 59 20Z"
              "M5 25H59V49Q59 56 52 56H12Q5 56 5 49Z",
    "globe": "M29 6V11Q32 15 35 11V6H43Q58 6 58 21V29H53Q49 32 53 35H58V43"
             "Q58 58 43 58H35V53Q32 49 29 53V58H21Q6 58 6 43V35H11Q15 32 11 29H6V21"
             "Q6 6 21 6ZM48 16L39 39L16 48L25 25ZM28.5 32a3.5 3.5 0 1 0 7 0a3.5 3.5 0 1 0 -7 0Z",
    "notepad": "M18 5H46Q54 5 54 13V41H44Q36 41 36 49V59H18Q10 59 10 51V13Q10 5 18 5Z"
               "M41 57V49Q41 46 44 46H52ZM18 16h28v5H18ZM18 26h28v5H18ZM18 36h15v5H18Z",
    "terminal": "M17 7h30a10 10 0 0 1 10 10v30a10 10 0 0 1 -10 10h-30a10 10 0 0 1 -10 -10"
                "v-30a10 10 0 0 1 10 -10ZM15 21Q16 18 20 20L33 30Q35 32 33 34L20 44Q15 47 15 40"
                "L26 32L15 24ZM35 37h13a2.5 2.5 0 0 1 2.5 2.5v1a2.5 2.5 0 0 1 -2.5 2.5h-13"
                "a2.5 2.5 0 0 1 -2.5 -2.5v-1a2.5 2.5 0 0 1 2.5 -2.5Z",
}
THEMES = {
    "hiyori": ("Hiyori", "light"),
    "hiyori-dark": ("Hiyori Dark", "white"),
    "hiyori-mono": ("Hiyori Mono", "ink"),
    "hiyori-color-dark": ("Hiyori Color Dark", "bright"),
}
DOCUMENT = "M6 3h8l4 4v14H6zM14 3v5h4"
SYMBOLS = {
    "hiyori-file-text": DOCUMENT + "M9 12h6M9 15h6M9 18h4",
    "hiyori-file-pdf": DOCUMENT + "M9 17c3-6 3-8 4-5 1 3 3 4 2 5-1 1-3-1-6 0Z",
    "hiyori-file-image": "M3 5h18v14H3zM4 16l5-5 3 3 3-4 5 6M8 8h.1",
    "hiyori-file-video": "M4 5h16v14H4zM10 9l5 3-5 3z",
    "hiyori-file-audio": "M10 17V6l8-2v11M10 17a2.5 2 0 1 1-2.5-2c1.4 0 2.5.9 2.5 2Z"
                         "M18 15a2.5 2 0 1 1-2.5-2c1.4 0 2.5.9 2.5 2Z",
    "hiyori-file-archive": "M4 8h16v12H4zM3 4h18v4H3zM10 12h4",
    "hiyori-file-office": DOCUMENT + "M9 11h6v6H9zM9 14h6M12 11v6",
    "hiyori-file-code": DOCUMENT + "M10 12l-2 2 2 2M14 12l2 2-2 2",
    "hiyori-file-unknown": DOCUMENT + "M10 12a2 2 0 1 1 3 2l-1 1v1M12 18h.1",
    "hiyori-transparency": "M3 8l9-4 9 4-9 4zM3 12l9 4 9-4M3 16l9 4 9-4",
    "hiyori-icon-mode": "M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM17 14l3 6h-6z",
}


def fill_for(mode, light):
    if mode == "white":
        return "#FFFFFF"
    if mode == "ink":
        return "#101C2C"
    if mode == "bright":
        rgb = (int(light[i:i + 2], 16) for i in (1, 3, 5))
        return "#" + "".join(f"{round(value * 0.45 + 255 * 0.55):02X}" for value in rgb)
    return light


def svg(path, fill, size):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" viewBox="0 0 64 64">\n'
            f'  <path fill="{fill}" fill-rule="evenodd" d="{path}"/>\n'
            '</svg>\n')


def write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8", newline="\n")


def generate_symbols(output):
    for name, path in SYMBOLS.items():
        write(output / "hiyori/apps/scalable" / f"{name}-symbolic.svg",
              '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24">\n'
              '  <style id="current-color-scheme" type="text/css">.ColorScheme-Text { color: #101C2C; }</style>\n'
              f'  <path class="ColorScheme-Text" d="{path}" fill="none" stroke="currentColor"'
              ' stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round"/>\n</svg>\n')


def generate_icons(form, theme, output, sizes=()):
    _, mode = THEMES[theme]
    for key, item in form.items():
        color = fill_for(mode, item["light"])
        names = [*item["aliases"], *EXTRA_ALIASES.get(key, ())]
        for size in (None, *sizes):
            path = SMALL_PATHS.get(key, item["path"]) if size in (16, 18, 22) else item["path"]
            content = svg(path, color, size or 64)
            directory = output / theme / "apps" / (str(size) if size else "scalable")
            for name in names:
                write(directory / f"{name}.svg", content)


def theme_index(path, theme):
    name, _ = THEMES[theme]
    sizes = ",".join(f"apps/{size}" for size in SIZES)
    if theme == "hiyori":
        # Keep the parent theme's place, logo and symbolic icon definitions.
        current = path.read_text(encoding="utf-8")
        base = current.split("\n[apps/16]", maxsplit=1)[0].rstrip()
        index = "\n".join(
            line + "," + sizes if line.startswith("Directories=") and "apps/16" not in line else line
            for line in base.splitlines()
        )
    else:
        index = (f"[Icon Theme]\nName={name}\nComment=Hiyori Miyabi app icons\n"
                 f"Inherits=hiyori,breeze,hicolor\nFollowsColorScheme=true\nDirectories=apps/scalable,{sizes}")
        index += "\n\n[apps/scalable]\nSize=64\nMinSize=16\nMaxSize=512\nType=Scalable\nContext=Applications"
    for size in SIZES:
        index += f"\n\n[apps/{size}]\nSize={size}\nType=Fixed\nContext=Applications"
    write(path, index + "\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=INPUT)
    parser.add_argument("--output", type=Path, default=ICON_ROOT)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--install", action="store_true", help="generate installed themes and size variants")
    mode.add_argument("--preview", action="store_true", help="export original-size icons by shape and mode")
    parser.add_argument("--preview-dir", type=Path, default=Path(gettempdir()) / "hiyori-icons-preview")
    args = parser.parse_args()
    form = json.loads(args.input.read_text(encoding="utf-8"))
    aliases = [name for item in form.values() for name in item["aliases"]]
    if len(form) != 22 or len(aliases) != 41 or len(set(aliases)) != len(aliases):
        parser.error("Miyabi Form requires 22 shapes and 41 distinct reference names")

    if args.preview:
        for theme, (_, mode) in THEMES.items():
            for key, item in form.items():
                write(args.preview_dir / f"{theme}--{key}.svg", svg(item["path"], fill_for(mode, item["light"]), 64))
        print(args.preview_dir)
    elif args.install:
        generate_symbols(args.output)
        for theme in THEMES:
            generate_icons(form, theme, args.output, SIZES)
            theme_index(args.output / theme / "index.theme", theme)
    else:
        generate_symbols(args.output)
        generate_icons(form, "hiyori", args.output)


if __name__ == "__main__":
    main()
