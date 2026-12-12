"""Check Miyabi SVG generation, reference geometry and KDE theme inheritance."""

import configparser
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "system_files/usr/share/icons/hiyori"
SVG = "{http://www.w3.org/2000/svg}"
SIZES = (16, 18, 22, 24, 32, 36, 44, 48, 64)


def generate(work):
    icons = work / "icons"
    subprocess.run([sys.executable, ROOT / "tools/gen-app-icons.py", "--install", "--output", icons], check=True)
    subprocess.run([sys.executable, ROOT / "tools/gen-miyabi-style.py", "--desktop-themes", work / "desktoptheme",
                    "--app-data", work / "hiyori"], check=True)


def fingerprint(work):
    return {path.relative_to(work): hashlib.sha256(path.read_bytes()).digest()
            for path in work.rglob("*") if path.is_file()}


def path_attributes(icon):
    root = ET.parse(icon).getroot()
    assert root.get("viewBox") == "0 0 64 64", icon
    (path,) = root.findall(f"{SVG}path")
    assert path.get("fill-rule") == "evenodd", icon
    return path.attrib


def run(work):
    shutil.copytree(SOURCE, work / "icons/hiyori")
    generate(work)
    before = fingerprint(work)
    generate(work)
    assert before == fingerprint(work), "Miyabi generation is not repeatable"

    form = json.loads((ROOT / "assets/miyabi/form.json").read_text(encoding="utf-8"))
    variants = {
        "hiyori": None,
        "hiyori-dark": "#FFFFFF",
        "hiyori-mono": "#101C2C",
        "hiyori-color-dark": None,
    }
    for theme, color in variants.items():
        directory = work / "icons" / theme
        config = configparser.ConfigParser()
        config.read(directory / "index.theme", encoding="utf-8")
        parents = config["Icon Theme"]["Inherits"].split(",")
        assert parents == (["breeze", "hicolor"] if theme == "hiyori" else ["hiyori", "breeze", "hicolor"])
        for size in SIZES:
            assert f"apps/{size}" in config["Icon Theme"]["Directories"].split(",")
            assert config[f"apps/{size}"].getint("Size") == size
        for item in form.values():
            for name in item["aliases"]:
                svg = directory / "apps/scalable" / f"{name}.svg"
                attrs = path_attributes(svg)
                assert attrs["d"] == item["path"], name
                if theme == "hiyori-color-dark":
                    assert attrs["fill"] not in (item["light"], "#FFFFFF"), name
                else:
                    assert attrs["fill"] == (color or item["light"]), name
                for size in SIZES:
                    path_attributes(directory / f"apps/{size}" / f"{name}.svg")
                if theme == "hiyori":
                    assert svg.read_bytes() == (SOURCE / "apps/scalable" / svg.name).read_bytes()
        for original in ("google-chrome", "com.google.Chrome", "steam", "com.valvesoftware.Steam"):
            assert not (directory / "apps/scalable" / f"{original}.svg").exists()
    for name in ("hiyori-blank", "hiyori-blank-full", "start-here", "distributor-logo"):
        rel = f"apps/scalable/{name}.svg"
        assert (SOURCE / rel).read_bytes() == (work / "icons/hiyori" / rel).read_bytes()

    surfaces = {"widgets/panel-background.svg": ("center", "north-center", "floating-center"),
                "dialogs/background.svg": ("center",)}
    for variant in (work / "desktoptheme").iterdir():
        off = variant.name.endswith("-opaque")
        config = configparser.ConfigParser()
        config.read(variant / "plasmarc")
        assert config["BlurBehindEffect"].getboolean("enabled") is (not off)
        for selector in ("", "opaque", "solid", "translucent"):
            for filename, sections in surfaces.items():
                svg = ET.parse(variant / selector / filename)
                ids = {item.get("id"): item for item in svg.iter() if item.get("id")}
                assert len(ids) == sum(1 for item in svg.iter() if item.get("id"))
                for section in sections:
                    center = ids[section].find(f"{SVG}rect")
                    alpha = float(center.get("fill-opacity"))
                    assert (alpha < 1) == (selector == "translucent" and not off)
                    assert f"mask-{section}" in ids

    print("22 approved paths, 41 original aliases, 9 sizes, 4 icon themes, 4 Plasma styles")
    print("SVG masks, effect-off frames, branding, external icon exceptions and repeatability passed")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        run(Path(directory))
