"""Shared Miyabi values for the stock PySide6 and Qt Quick apps."""

import json
from functools import lru_cache
from pathlib import Path

from PySide6.QtGui import QColor, QPalette


@lru_cache(maxsize=1)
def tokens():
    here = Path(__file__).resolve()
    installed = here.with_name("miyabi-tokens.json")
    path = installed if installed.exists() else here.parents[4] / "assets/miyabi/tokens.json"
    return json.loads(path.read_text(encoding="utf-8"))


def window_surface(palette):
    window = palette.color(QPalette.Window)
    foreground = palette.color(QPalette.WindowText)
    dark = window.lightnessF() < foreground.lightnessF()
    return QColor(tokens()["palette"]["dark" if dark else "light"]["opaque"])
