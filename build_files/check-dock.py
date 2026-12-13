"""Render installed Plasma dock frames with KSvg before publishing the image."""

import json
import os
from pathlib import Path
import tempfile

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQuick import QQuickView, QSGRendererInterface


def opposite(style):
    return style.replace("light", "dark") if style.startswith("light") else style.replace("dark", "light")


def panel_path(root, style, selector):
    name = "panel-background.svgz" if style.startswith("light") else "panel-background.svg"
    svg = root / ("hiyori-miyabi-" + style) / selector / "widgets" / name
    if not svg.is_file():
        raise FileNotFoundError(svg)
    return json.dumps(svg.as_posix())


def check(root):
    app = QGuiApplication([])
    cases = []
    qml = ["import QtQuick", "import org.kde.ksvg as KSvg",
           'Rectangle { id: page; property bool swapped: false; width: 620; height: 1024; color: "#00ff00"']
    for style in ("light", "dark", "light-opaque", "dark-opaque"):
        for selector in ("", "solid", "opaque", "translucent"):
            svg = panel_path(root, style, selector)
            alternate = panel_path(root, opposite(style), selector)
            for prefix, x, w in (("", 0, 212), ("floating", 220, 396)):
                y, h = len(cases) // 2 * 64, 52
                cases.append((style, selector, prefix, x, y, w, h))
                qml.append(f'KSvg.FrameSvgItem {{ x: {x}; y: {y}; width: {w}; height: {h}; '
                           f'imagePath: page.swapped ? {alternate} : {svg}; prefix: "{prefix}" }}')
    qml.append("}")
    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp) / "DockCheck.qml"
        path.write_text("\n".join(qml), encoding="utf-8")
        view = QQuickView()
        view.setSource(QUrl.fromLocalFile(str(path)))
        if view.status() != QQuickView.Status.Ready:
            raise RuntimeError([error.toString() for error in view.errors()])
        view.show()
        for swapped in (False, True, False):
            view.rootObject().setProperty("swapped", swapped)
            for _ in range(4):
                app.processEvents()
            image = view.grabWindow()
            api = view.rendererInterface().graphicsApi()
            if os.environ.get("QSG_RHI_BACKEND") == "opengl" and api != QSGRendererInterface.GraphicsApi.OpenGL:
                raise RuntimeError(f"Expected OpenGL, got {api}")
            verify(image, cases, swapped)
        print(f"Dock {api.name} passed: {len(cases)} frames x 3 theme states at {image.width()/620:g}x")
        view.close()


def verify(image, cases, swapped):
    background = (0, 255, 0)
    if image.isNull():
        raise RuntimeError("Empty Qt Quick render")
    scale = image.width() / 620

    def pixel(x, y):
        return image.pixelColor(int((x + .5) * scale), int((y + .5) * scale)).getRgb()[:3]

    def similar(a, b):
        return max(abs(u - v) for u, v in zip(a, b)) <= 6

    for style, selector, prefix, x, y, w, h in cases:
        if swapped:
            style = opposite(style)
        center = pixel(x + w // 2, y + h // 2)
        desc = f"{style}/{selector}/{prefix} center={center}"
        if (min(center) < 180 if style.startswith("light") else max(center) > 125):
            raise RuntimeError(f"Wrong fill: {desc}")
        # Catch a single center stripe even if all four corner samples are intact.
        for dx, dy in ((2, h//2), (w-3, h//2), (w//2, 2), (w//2, h-3)):
            if not similar(pixel(x + dx, y + dy), center):
                raise RuntimeError(f"Missing edge: {desc} at {(dx, dy)}")
        for sx, sy in ((1, 1), (-1, 1), (1, -1), (-1, -1)):
            # Fully outside, inside the quarter circle, and across both tile joins.
            for dx, dy in ((1, 1), (8, 8), (5, 13), (13, 5), (15, 9), (16, 9), (9, 15), (9, 16)):
                px = x + (dx if sx == 1 else w - 1 - dx)
                py = y + (dy if sy == 1 else h - 1 - dy)
                observed = pixel(px, py)
                if not similar(observed, background if dx == 1 else center):
                    raise RuntimeError(f"Broken corner: {desc} at {(px, py)} got {observed}")


if __name__ == "__main__":
    check(Path("/usr/share/plasma/desktoptheme"))
