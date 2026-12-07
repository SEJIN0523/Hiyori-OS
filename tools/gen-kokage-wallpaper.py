"""코카게 분위기 배경화면 — 나뭇잎 그늘과 그 사이로 비치는 햇살(코모레비).

실행: python3 tools/gen-kokage-wallpaper.py   → assets/themes/kokage-light.svg, kokage-dark.svg
build_files/themes.sh가 이 파일이 있으면 기본 그라데이션 대신 씀.

- 오른쪽 위에서 늘어진 가지의 잎 그늘(렌즈 모양 = 코카게 로고의 잎과 같은 꼴)
- 잎 사이로 떨어지는 둥근 빛 얼룩
- 왼쪽 아래는 비워 둠: 바탕화면 아이콘 · 창이 놓이는 자리
색: 코카게 블루 #5195E1, 하늘색 #A8D8F6, 옅은 하늘 #E4F3FD, 밤 #0C1222, 남색 #1C2747
"""
import math
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "themes"
W, H = 3840, 2160


def leaf(cx, cy, length, width, angle):
    """두 원호로 만든 잎(렌즈). length = 끝과 끝 거리, width = 가장 넓은 폭."""
    h, w = length / 2, width / 2
    r = (h * h + w * w) / (2 * w)          # 현의 반 h, 높이 w인 호의 반지름
    a = math.radians(angle)
    x1, y1 = cx - h * math.cos(a), cy - h * math.sin(a)
    x2, y2 = cx + h * math.cos(a), cy + h * math.sin(a)
    return f"M{x1:.0f} {y1:.0f}A{r:.0f} {r:.0f} 0 0 1 {x2:.0f} {y2:.0f}A{r:.0f} {r:.0f} 0 0 1 {x1:.0f} {y1:.0f}Z"


def scene(seed):
    rnd = random.Random(seed)
    leaves, spots = [], []
    # 가지 세 줄기: 오른쪽 위 바깥에서 안쪽 아래로 늘어짐
    for bx, by, ang, n in ((4100, -200, 150, 11), (3500, -300, 120, 9), (4200, 700, 175, 8)):
        a = math.radians(ang)
        for i in range(n):
            t = i / n
            px = bx + math.cos(a) * 2300 * t + rnd.uniform(-60, 60)
            py = by + math.sin(a) * 2300 * t + rnd.uniform(-60, 60)
            side = 1 if i % 2 else -1
            la = ang + side * rnd.uniform(35, 60) + rnd.uniform(-10, 10)
            size = rnd.uniform(380, 620) * (1 - 0.35 * t)
            off = size * 0.45
            cx = px + math.cos(math.radians(la)) * off
            cy = py + math.sin(math.radians(la)) * off
            leaves.append((leaf(cx, cy, size, size * rnd.uniform(0.36, 0.44), la), rnd.uniform(0.55, 1.0)))
    # 빛 얼룩: 잎이 있는 오른쪽 위에 몰리고 왼쪽 아래로 갈수록 드묾
    while len(spots) < 26:
        x, y = rnd.uniform(900, 3900), rnd.uniform(-100, 1700)
        if rnd.random() > (x / W) * 0.8 + (1 - y / H) * 0.4:
            continue
        spots.append((x, y, rnd.uniform(40, 150), rnd.uniform(0.5, 1.0)))
    return leaves, spots


def wallpaper(dark):
    leaves, spots = scene(7)
    if dark:
        bg = ("#0B1120", "#111A30", "#0A0F1C")
        glow, glow_op = "#5195E1", 0.20
        leaf_col, leaf_op = "#03060D", 0.38
        spot_col, spot_op = "#A8D8F6", 0.16
    else:
        bg = ("#DDEEFB", "#F3F9FE", "#E4F3FD")
        glow, glow_op = "#FFFFFF", 0.85
        leaf_col, leaf_op = "#2F6DB8", 0.085
        spot_col, spot_op = "#FFFFFF", 0.75
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">', "<defs>",
           f'<linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{bg[0]}"/>'
           f'<stop offset="0.55" stop-color="{bg[1]}"/><stop offset="1" stop-color="{bg[2]}"/></linearGradient>',
           f'<radialGradient id="glow" cx="0.72" cy="0.18" r="0.55"><stop offset="0" stop-color="{glow}" stop-opacity="{glow_op}"/>'
           f'<stop offset="1" stop-color="{glow}" stop-opacity="0"/></radialGradient>',
           f'<radialGradient id="spot"><stop offset="0" stop-color="{spot_col}" stop-opacity="{spot_op}"/>'
           f'<stop offset="0.55" stop-color="{spot_col}" stop-opacity="{spot_op * 0.45:.3f}"/>'
           f'<stop offset="1" stop-color="{spot_col}" stop-opacity="0"/></radialGradient>',
           # 그늘 가장자리를 살짝 흐리게 (실제 그림자처럼)
           '<filter id="soft" x="-5%" y="-5%" width="110%" height="110%"><feGaussianBlur stdDeviation="7"/></filter>',
           "</defs>",
           f'<rect width="{W}" height="{H}" fill="url(#bg)"/>',
           f'<rect width="{W}" height="{H}" fill="url(#glow)"/>',
           # 잎끼리 겹쳐도 더 진해지지 않게 묶음 전체에 투명도를 줌 → 한 덩어리 그늘
           f'<g fill="{leaf_col}" opacity="{leaf_op}" filter="url(#soft)">']
    for d, _ in leaves:
        out.append(f'<path d="{d}"/>')
    out.append("</g>")
    for x, y, r, k in spots:
        out.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{r:.0f}" fill="url(#spot)" opacity="{k:.2f}"/>')
    out.append("</svg>\n")
    return "\n".join(out)


OUT.mkdir(parents=True, exist_ok=True)
(OUT / "kokage-light.svg").write_text(wallpaper(False), encoding="utf-8")
(OUT / "kokage-dark.svg").write_text(wallpaper(True), encoding="utf-8")
print("assets/themes/kokage-light.svg, kokage-dark.svg")
