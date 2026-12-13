"""Render installed Plasma dock frames with KSvg before publishing the image."""

import json
from pathlib import Path
import tempfile

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView


def check(root):
    app = QGuiApplication([])
    background = (0, 255, 0)
    cases = []
    qml = ["import QtQuick", "import org.kde.ksvg as KSvg",
           'Rectangle { width: 620; height: 1024; color: "#00ff00"']
    for style in ("light", "dark", "light-opaque", "dark-opaque"):
        for selector in ("", "solid", "opaque", "translucent"):
            svg = root / ("hiyori-miyabi-" + style) / selector / "widgets/panel-background.svg"
            if not svg.is_file():
                raise FileNotFoundError(svg)
            for prefix, x, w in (("", 0, 212), ("floating", 220, 396)):
                y, h = len(cases) // 2 * 64, 52
                cases.append((style, selector, prefix, x, y, w, h))
                qml.append(f'KSvg.FrameSvgItem {{ x: {x}; y: {y}; width: {w}; height: {h}; '
                           f'imagePath: {json.dumps(svg.as_posix())}; prefix: "{prefix}" }}')
    qml.append("}")
    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp) / "DockCheck.qml"
        path.write_text("\n".join(qml), encoding="utf-8")
        view = QQuickView()
        view.setSource(QUrl.fromLocalFile(str(path)))
        if view.status() != QQuickView.Status.Ready:
            raise RuntimeError([error.toString() for error in view.errors()])
        view.show()
        for _ in range(4):
            app.processEvents()
        image = view.grabWindow()
        view.close()
    if image.isNull():
        raise RuntimeError("Empty Qt Quick render")
    scale = image.width() / 620

    def pixel(x, y):
        return image.pixelColor(int((x + .5) * scale), int((y + .5) * scale)).getRgb()[:3]

    def similar(a, b):
        return max(abs(u - v) for u, v in zip(a, b)) <= 6

    for style, selector, prefix, x, y, w, h in cases:
        center = pixel(x + w // 2, y + h // 2)
        desc = f"{style}/{selector}/{prefix} center={center}"
        if (min(center) < 180 if style.startswith("light") else max(center) > 125):
            raise RuntimeError(f"Wrong fill: {desc}")
        for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            # Fully outside, inside the quarter circle, and across both tile joins.
            for dx, dy in ((1, 1), (8, 8), (5, 13), (13, 5), (15, 9), (16, 9), (9, 15), (9, 16)):
                px = x + (dx if sx == 1 else w - 1 - dx)
                py = y + (dy if sy == 1 else h - 1 - dy)
                observed = pixel(px, py)
                if not similar(observed, background if dx == 1 else center):
                    raise RuntimeError(f"Broken corner: {desc} at {(px, py)} got {observed}")
    print(f"KSvg dock check passed: {len(cases)} frames, {4 * len(cases)} corners at {scale:g}x")


if __name__ == "__main__":
    check(Path("/usr/share/plasma/desktoptheme"))
