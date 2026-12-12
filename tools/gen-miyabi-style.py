"""Generate the Plasma frames and Qt Quick/Python design values for Miyabi."""

import argparse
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


def surface_svg(surfaces, palette, opaque):
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64">']
    parts.append(f'<g id="hint-stretch-borders">{rect(0, 0, 1, 1, "#000")}</g>')
    for prefix, radius, alpha, margin in surfaces:
        parts.extend(frame(prefix, radius, palette["opaque" if opaque else "glass"], 1 if opaque else alpha,
                           margin, palette["edge"], palette["edgeOpacity"]))
        mask = f"mask-{prefix}" if prefix else "mask"
        parts.extend(frame(mask, radius, "#FFFFFF", 1, None))
    return "\n".join([*parts, "</svg>", ""])


def generate_themes(tokens, output):
    radius = tokens["radius"]
    tooltip = (("", radius["control"], 1, 7),)
    for scheme, palette in tokens["palette"].items():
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
                    "Version": f"{tokens['version']}.1",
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
                write(folder / "widgets/panel-background.svg", surface_svg(panel, palette, safe))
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
