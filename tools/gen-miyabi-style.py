"""Generate the Plasma frames and Qt Quick/Python design values for Miyabi."""

import argparse
import gzip
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TOKENS = ROOT / "assets/miyabi/tokens.json"


def write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8", newline="\n")


def rect(x, y, w, h, color, opacity=1):
    return (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{color}"'
            f' fill-opacity="{opacity}"/>')


def frame(prefix, radius, color, alpha, margin, edge=None, edge_alpha=0):
    """Nine slices, with a separate alpha mask for the matching blur region."""
    r = max(radius, 1)
    m = r + 2
    far = m + 6
    cmd = f"M0 {r}A{r} {r} 0 0 1 {r} 0V{r}Z"
    # Keep the seam inside the slice so its stroke does not extend the SVG bounds.
    corner_edge = f"M0 {r}A{r} {r} 0 0 1 {r} 0V1A{r - 1} {r - 1} 0 0 0 1 {r}Z"
    edge_side = "bottom" if prefix == "north" else "top"
    prefix = f"{prefix}-" if prefix else ""
    tiles = {
        "center": (m, m, 4, 4),
        "top": (m, 0, 4, r),
        "bottom": (m, far, 4, r),
        "left": (0, m, r, 4),
        "right": (far, m, r, 4),
    }
    result = []
    for name, (x, y, width, height) in tiles.items():
        layer = rect(x, y, width, height, color, alpha)
        if name == edge_side and edge:
            layer += rect(x, y + height - 1 if edge_side == "bottom" else y, width, 1, edge, edge_alpha)
        result.append(f'<g id="{prefix}{name}">{layer}</g>')

    for name, x, y, sx, sy in (
        ("topleft", 0, 0, 1, 1), ("topright", far + r, 0, -1, 1),
        ("bottomleft", 0, far + r, 1, -1), ("bottomright", far + r, far + r, -1, -1),
    ):
        if radius:
            layer = f'<path d="{cmd}" fill="{color}" fill-opacity="{alpha}"/>'
            if edge and sy == 1:
                layer += f'<path d="{corner_edge}" fill="{edge}" fill-opacity="{edge_alpha}"/>'
        else:
            layer = rect(0, 0, 1, 1, color, alpha)
        result.append(f'<g id="{prefix}{name}" transform="translate({x} {y}) scale({sx} {sy})">{layer}</g>')

    if margin is not None:
        for direction in ("left", "right", "top", "bottom"):
            result.append(f'<g id="{prefix}hint-{direction}-margin">{rect(0, 0, margin, margin, "#000")}</g>')
    return result


def painted_dock(prefix, radius, color, alpha, margin):
    """Make every slice independently drawable, including the four native-size textures."""
    key = prefix + "-" if prefix else ""
    r = radius
    parts = []
    # Use the same explicit geometry for the paint and blur mask. No mirrored groups.
    k = round(r * (1 - 0.552284749831), 5)
    curves = {
        "topleft": f"M0 {r}C0 {k} {k} 0 {r} 0V{r}Z",
        "topright": f"M0 0C{r-k} 0 {r} {k} {r} {r}H0Z",
        "bottomleft": f"M0 0C0 {r-k} {k} {r} {r} {r}V0Z",
        "bottomright": f"M0 {r}C{r-k} {r} {r} {r-k} {r} 0H0Z",
    }
    mask = "mask-" + key
    for name, path in curves.items():
        parts.append(f'<path id="{key}{name}" d="{path}" fill="{color}" fill-opacity="{alpha}"/>')
        parts.append(f'<path id="{mask}{name}" d="{path}" fill="#fff"/>')
    for name in ("center", "top", "bottom", "left", "right"):
        w = r if name in ("left", "right") else 4
        h = r if name in ("top", "bottom") else 4
        parts.append(f'<g id="{key}{name}">{rect(0, 0, w, h, color, alpha)}</g>')
        parts.append(f'<rect id="{mask}{name}" width="{w}" height="{h}" fill="#fff"/>')
        if name != "center":
            parts.append(f'<rect id="{key}hint-{name}-margin" width="{margin}" height="{margin}"/>')
    return parts


def surface_svg(surfaces, palette, opaque, *, panel=False, light_dock=False):
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64">']
    parts.append(f'<g id="hint-stretch-borders">{rect(0, 0, 1, 1, "#000")}</g>')
    for prefix, radius, alpha, margin in surfaces:
        if panel and light_dock and prefix in ("", "floating"):
            parts.extend(painted_dock(prefix, radius, palette["opaque" if opaque else "glass"],
                                      1 if opaque else alpha, margin))
            continue
        # The old dock highlight stopped abruptly halfway around each corner.
        edge = None if panel and prefix in ("", "floating") else palette["edge"]
        parts.extend(frame(prefix, radius, palette["opaque" if opaque else "glass"], 1 if opaque else alpha,
                           margin, edge, palette["edgeOpacity"]))
        mask = f"mask-{prefix}" if prefix else "mask"
        parts.extend(frame(mask, radius, "#FFFFFF", 1, None))
    return "\n".join([*parts, "</svg>", ""])


def task_svg(scheme, palette):
    """Plasma task frames. Stretch one centred marker instead of tiling a rule."""
    ink = palette["text"]
    focus, attention, progress = (("#235DA8", "#AD4C10", "#14734F") if scheme == "light"
                                  else ("#A1CFFF", "#FFC185", "#75DAB1"))
    # Marker width, height and alpha in a 40-unit edge. Hover keeps the base state.
    states = {
        "normal": (ink, 7, 3, .68),
        "minimized": (ink, 5, 2, .55),
        "focus": (focus, 14, 3, 1),
        "attention": (attention, 10, 4, 1),
        "progress": (progress, 0, 0, 0),
        "hover": (ink, 0, 0, 0),
        "launcher-hover": (ink, 0, 0, 0),
    }
    for state in ("normal", "minimized", "focus", "attention"):
        states[state + "-hover"] = states[state]
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="56" height="56">',
             '<rect id="hint-stretch-borders" width="1" height="1"/>']
    for location, side in (("", "bottom"), ("north-", "top"), ("west-", "left"), ("east-", "right")):
        for state, (color, width, height, opacity) in states.items():
            prefix = location + state + "-"
            wash = .22 if state == "progress" else .09 if state.endswith("hover") else 0
            fill = color if state == "progress" else ink
            parts.append(f'<g id="{prefix}center">{rect(8, 8, 40, 40, fill, wash)}</g>')
            for name in ("top", "bottom", "left", "right"):
                # Same content margins in every state, independent of the painted border.
                parts.append(f'<rect id="{prefix}hint-{name}-margin" width="4" height="4"/>')
                vertical = name in ("left", "right")
                w, h = (8, 40) if vertical else (40, 8)
                # Invisible bounds keep KSvg from scaling the small mark to a full stripe.
                layer = rect(0, 0, w, h, fill, 0)
                if wash:
                    layer += rect(int(name == "left"), int(name == "top"),
                                  w - int(vertical), h - int(not vertical), fill, wash)
                if name == side and width:
                    mw, mh = (height, width) if vertical else (width, height)
                    layer += (f'<rect x="{(w-mw)/2}" y="{(h-mh)/2}" width="{mw}" height="{mh}" '
                              f'rx="{height/2}" fill="{color}" fill-opacity="{opacity}"/>')
                parts.append(f'<g id="{prefix}{name}">{layer}</g>')
            for corner, x, y, sx, sy in (
                ("topleft", 0, 0, 1, 1), ("topright", 8, 0, -1, 1),
                ("bottomleft", 0, 8, 1, -1), ("bottomright", 8, 8, -1, -1),
            ):
                layer = rect(0, 0, 8, 8, fill, 0)
                if wash:
                    layer += f'<path d="M1 8A7 7 0 0 1 8 1V8Z" fill="{fill}" fill-opacity="{wash}"/>'
                parts.append(f'<g id="{prefix}{corner}" transform="translate({x} {y}) scale({sx} {sy})">{layer}</g>')
    return "\n".join([*parts, "</svg>", ""])


def generate_themes(tokens, output):
    radius = tokens["radius"]
    tooltip = (("", radius["control"], 1, 7),)
    for scheme, palette in tokens["palette"].items():
        tasks = task_svg(scheme, palette)
        opacity = tokens["opacity"] | tokens.get("opacityByScheme", {}).get(scheme, {})
        panel = (("", radius["dock"], opacity["dock"], 6), ("north", 0, opacity["bar"], 2),
                 ("floating", radius["dock"], opacity["dock"], 8))
        dialog = (("", radius["panel"], opacity["popup"], 6),)
        for mode in tokens["transparencyModes"]:
            name = f"hiyori-miyabi-{scheme}" + ("-opaque" if mode == "off" else "")
            target = output / name
            opaque = mode == "off"
            metadata = {
                "X-Plasma-API": "5.0",
                "KPlugin": {
                    "Id": name,
                    "Name": f"Hiyori Miyabi ({scheme}{', opaque' if opaque else ''})",
                    "Version": f"{tokens['version']}.4" if scheme == "light" else f"{tokens['version']}.2",
                    "License": "MIT",
                },
            }
            write(target / "metadata.json", json.dumps(metadata, ensure_ascii=False, indent=2) + "\n")
            write(target / "plasmarc", "[Settings]\nFallbackTheme=default\n\n[ContrastEffect]\nenabled=false\n"
                                      f"\n[AdaptiveTransparency]\nenabled={'false' if opaque else 'true'}\n"
                                      f"\n[BlurBehindEffect]\nenabled={'false' if opaque else 'true'}\n")
            for selector in ("", "opaque", "solid", "translucent"):
                safe = opaque or selector != "translucent"
                folder = target / selector
                write(folder / "widgets/tasks.svg", tasks)
                panel_svg = surface_svg(panel, palette, safe, panel=True, light_dock=scheme == "light")
                panel_path = folder / "widgets/panel-background.svg"
                if scheme == "light":
                    # KSvg resolves .svgz first. A new path avoids old per-element cache entries.
                    panel_path.with_suffix(".svgz").write_bytes(gzip.compress(panel_svg.encode(), mtime=0))
                else:
                    write(panel_path, panel_svg)
                write(folder / "dialogs/background.svg", surface_svg(dialog, palette, safe))
                write(folder / "widgets/tooltip.svg", surface_svg(tooltip, palette, True))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tokens", type=Path, default=TOKENS)
    parser.add_argument("--desktop-themes", type=Path, required=True)
    parser.add_argument("--app-data", type=Path, required=True)
    args = parser.parse_args()
    tokens = json.loads(args.tokens.read_text(encoding="utf-8"))
    generate_themes(tokens, args.desktop_themes)
    write(args.app_data / "miyabi-tokens.json", json.dumps(tokens, indent=2) + "\n")


if __name__ == "__main__":
    main()
