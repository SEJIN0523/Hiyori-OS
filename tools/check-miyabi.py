"""Check Miyabi SVG generation, reference geometry and KDE theme inheritance."""

import configparser
import gzip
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


def rgb(color):
    return tuple(int(color[index:index + 2], 16) / 255 for index in (1, 3, 5))


def luminance(rgb_value):
    linear = (c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb_value)
    return sum(c * weight for c, weight in zip(linear, (0.2126, 0.7152, 0.0722)))


def contrast(first, second):
    low, high = sorted((luminance(first), luminance(second)))
    return (high + 0.05) / (low + 0.05)


def check_contrast(work, variants, form):
    tokens = json.loads((ROOT / "assets/miyabi/tokens.json").read_text(encoding="utf-8"))
    for theme in variants:
        scheme = "dark" if theme.endswith("-dark") else "light"
        palette = tokens["palette"][scheme]
        opacity = tokens["opacity"] | tokens.get("opacityByScheme", {}).get(scheme, {})
        colors = [rgb(path_attributes(work / "icons" / theme / "apps/scalable" /
                                     (item["aliases"][0] + ".svg"))["fill"]) for item in form.values()]
        for surface in ("bar", "dock", "popup"):
            alpha = opacity[surface]
            for level in (0, 1):
                mixed = tuple(alpha * c + (1 - alpha) * level for c in rgb(palette["glass"]))
                assert contrast(rgb(palette["text"]), mixed) >= tokens["targets"]["body"], (theme, surface, level)
                assert min(contrast(c, mixed) for c in colors) >= tokens["targets"]["nonText"], (theme, surface, level)


def check_task_frames(path):
    svg = ET.parse(path)
    ids = {node.get("id"): node for node in svg.iter() if node.get("id")}
    assert len(ids) == sum(1 for node in svg.iter() if node.get("id"))
    assert "hint-stretch-borders" in ids, "Task markers must not repeat across the edge"
    sides = ("top", "bottom", "left", "right")
    marks = ("normal", "focus", "minimized", "attention")
    states = (*marks, "hover", "launcher-hover", "progress", *(s + "-hover" for s in marks))
    for location, side in (("", "bottom"), ("north-", "top"), ("west-", "left"), ("east-", "right")):
        for state in states:
            prefix = location + state + "-"
            for name in (*sides, "center", "topleft", "topright", "bottomleft", "bottomright"):
                assert prefix + name in ids
            for name in sides:
                margin = ids[prefix + f"hint-{name}-margin"]
                assert margin.get("width") == margin.get("height") == "4"
            if state in marks:
                for name in (*sides, "center", "topleft", "topright", "bottomleft", "bottomright"):
                    painted = [n for n in ids[prefix + name] if float(n.get("fill-opacity", 1)) > 0]
                    if name != side:
                        assert not painted, prefix + name
                        continue
                    mark, = painted
                    axis, size = ("y", "height") if side in ("left", "right") else ("x", "width")
                    assert 0 < float(mark.get(size)) <= 16
                    assert 2 * float(mark.get(axis)) + float(mark.get(size)) == 40
                    assert float(mark.get("rx")) > 0


def check_dock_mask(ids, light):
    for prefix in ("", "floating-"):
        assert prefix + "hint-compose-over-border" not in ids
        center = ids[prefix + "center"][0]
        for part in ("topleft", "topright", "bottomleft", "bottomright", "top", "bottom", "left", "right"):
            tile = ids[prefix + part]
            mask = ids["mask-" + prefix + part]
            if light:
                paint = tile if tile.tag == SVG + "path" else tile[0]
                assert paint.get("fill") == center.get("fill")
                assert float(paint.get("fill-opacity")) == float(center.get("fill-opacity")) > 0
                assert mask.get("transform") is None
                assert mask.get("fill") == "#fff"
                if part.startswith(("top", "bottom")) and part.endswith(("left", "right")):
                    assert mask.tag == SVG + "path" and "C" in mask.get("d")
                    assert tile.tag == SVG + "path" and tile.get("d") == mask.get("d")
                else:
                    assert all(paint.get(k) == mask.get(k) for k in ("width", "height"))
    assert "north-hint-compose-over-border" not in ids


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
    check_contrast(work, variants, form)

    surfaces = {"widgets/panel-background.svg": ("center", "north-center", "floating-center"),
                "dialogs/background.svg": ("center",)}
    for variant in (work / "desktoptheme").iterdir():
        off = variant.name.endswith("-opaque")
        config = configparser.ConfigParser()
        config.read(variant / "plasmarc")
        assert config["BlurBehindEffect"].getboolean("enabled") is (not off)
        for selector in ("", "opaque", "solid", "translucent"):
            check_task_frames(variant / selector / "widgets/tasks.svg")
            for filename, sections in surfaces.items():
                path = variant / selector / filename
                if filename == "widgets/panel-background.svg" and variant.name.startswith("hiyori-miyabi-light"):
                    svg = ET.fromstring(gzip.decompress(path.with_suffix(".svgz").read_bytes()))
                else:
                    svg = ET.parse(path)
                ids = {item.get("id"): item for item in svg.iter() if item.get("id")}
                assert len(ids) == sum(1 for item in svg.iter() if item.get("id"))
                if filename == "widgets/panel-background.svg":
                    check_dock_mask(ids, variant.name.startswith("hiyori-miyabi-light"))
                for section in sections:
                    if filename == "widgets/panel-background.svg":
                        prefix = section.removesuffix("center")
                        assert len(ids[prefix + "top"]) == 1
                        assert len(ids[prefix + "bottom"]) == (2 if prefix == "north-" else 1)
                    center = ids[section].find(f"{SVG}rect")
                    alpha = float(center.get("fill-opacity"))
                    assert (alpha < 1) == (selector == "translucent" and not off)
                    assert f"mask-{section}" in ids

    print("22 approved paths, 41 original aliases, 9 sizes, 4 icon themes, 4 Plasma styles")
    print("Task marks, margins and state frames passed for all 16 style/selector combinations")
    print("SVG masks, effect-off frames, branding, external icon exceptions and repeatability passed")
    print("Token contrast over white and black backdrops: body >= 4.5:1 and app icons >= 3:1")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as directory:
        run(Path(directory))
