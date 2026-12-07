"""Hiyori 창 장식(Aurorae) 생성기.

실행: python -X utf8 tools/gen-decorations.py  (저장소 루트에서)

분위기 6종 × 밝게/어둡게 = 12개 테마를 만듭니다 (HiyoriSky, HiyoriSkyDark, ...).

창 버튼의 생김새 (Hiyori 방식)
- 로고(日)와 같은 둥근 사각형 세 개. 오른쪽에 최소화 · 최대화 · 닫기 순서.
- 색은 하나만 씁니다: 닫기만 그 분위기의 강조색, 나머지 둘은 옅은 중립색.
- 마우스를 올리면 −, □, × 기호가 나타납니다.
- 포커스가 없는 창은 세 버튼 모두 옅은 중립색.

구조 (Aurorae = SVG를 9조각으로 잘라 창 둘레에 늘려 붙이는 방식, dalbit-os의 생성기에서 가져옴)
- decoration.svg: 그림자 + 둥근 제목 표시줄. 조각 크기가 곧 자르는 기준이므로
  왼쪽·오른쪽·아래 조각은 창 안쪽으로 OVER 만큼 겹쳐 그림 (그 부분은 창 내용에 가려짐).
- close/minimize/maximize/restore.svg: 버튼.
- 버튼 위치·순서는 테마가 아니라 kwinrc(ButtonsOnLeft/Right)로 정함 → build.sh
"""
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "system_files" / "usr" / "share" / "aurorae" / "themes"

PAD = 22      # 그림자 폭
RADIUS = 10   # 제목 표시줄 위 모서리 둥글기
TITLE = 36    # 제목 표시줄 높이
OVER = 12     # 창 안쪽으로 겹쳐 그리는 폭 (창 내용에 가려짐)
STRETCH = 8   # 늘어나는 조각의 기본 길이
BTN_W = 24    # 버튼 칸 너비
BTN = 12      # 버튼(둥근 사각형) 한 변. 칸 안에서 정수 좌표에 놓이도록 짝수
BTN_R = 4     # 버튼 모서리 둥글기

# 분위기별 강조색 (밝은 테마용, 어두운 테마용). build_files/themes.sh의 표와 같은 값.
MOODS = {
    "Sky": ("맑은 날", "#2F7FE0", "#569CF0"),
    "Sakura": ("벚꽃", "#DD5A80", "#E87096"),
    "Mist": ("새벽 안개", "#5F7388", "#8298B0"),
    "Matcha": ("말차", "#2F8F5F", "#48AC78"),
    "Sunset": ("노을", "#DE6636", "#EC7C4C"),
    "Kokage": ("코카게", "#2F6DB8", "#5195E1"),
}

# 창 바탕색은 Breeze 색 구성표의 값 (Hiyori 색 구성표는 Breeze에서 강조색만 바꾼 것)
LIGHT = {
    "title": "#DEE0E2", "title_inactive": "#EFF0F1", "window": "#EFF0F1",
    "outline": ("#000000", 0.14), "outline_inactive": ("#000000", 0.10),
    "shadow": 0.22, "shadow_inactive": 0.12,
    "text": (30, 33, 39), "text_inactive": (107, 113, 124),
    "ink": "#1E2127", "rest": 0.24, "hover": 0.38, "off": 0.12, "glyph_op": 0.80,
}
DARK = {
    "title": "#292C30", "title_inactive": "#202326", "window": "#202326",
    "outline": ("#FFFFFF", 0.07), "outline_inactive": ("#FFFFFF", 0.05),
    "shadow": 0.50, "shadow_inactive": 0.32,
    "text": (236, 238, 242), "text_inactive": (149, 155, 166),
    "ink": "#ECEEF2", "rest": 0.26, "hover": 0.40, "off": 0.13, "glyph_op": 0.90,
}

# 분위기별로 창 바탕색까지 바꾸는 경우 (themes.sh의 TINT와 같은 값)
# 코카게: 형제 OS 코카게의 색 — 밝게는 옅은 하늘빛 회색, 어둡게는 남색이 도는 밤색
OVERRIDE = {
    "Kokage": (
        {"title": "#D8E4F1", "title_inactive": "#E9F1F9", "window": "#E9F1F9"},
        {"title": "#1A2440", "title_inactive": "#111829", "window": "#111829",
         "text": (228, 243, 253), "text_inactive": (140, 160, 190), "ink": "#E4F3FD"},
    ),
}

THEMES = {}
for mood_id, (mood_name, accent_light, accent_dark) in MOODS.items():
    ol, od = OVERRIDE.get(mood_id, ({}, {}))
    THEMES[f"Hiyori{mood_id}"] = dict(LIGHT, **ol, name=f"Hiyori {mood_id}", name_ko=f"Hiyori {mood_name}", accent=accent_light)
    THEMES[f"Hiyori{mood_id}Dark"] = dict(DARK, **od, name=f"Hiyori {mood_id} Dark", name_ko=f"Hiyori {mood_name} (어둡게)", accent=accent_dark)


def svg(w, h, body, defs=""):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" '
            f'width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n<defs>\n{defs}</defs>\n{body}</svg>\n')


def gradients(sp, op):
    """그림자 그라데이션: 창 가장자리(진함) → 바깥(투명). 바깥쪽으로 빠르게 옅어지도록 3단계.
    sp = 상태 접두어(a-: 활성, i-: 비활성)."""
    def stops(start=0.0):
        k = 1 - start
        return (f'<stop offset="{start:.3f}" stop-color="#000" stop-opacity="{op:.3f}"/>'
                f'<stop offset="{start + 0.35 * k:.3f}" stop-color="#000" stop-opacity="{op * 0.45:.3f}"/>'
                '<stop offset="1" stop-color="#000" stop-opacity="0"/>')
    out = []
    # 직선 그림자: 각 방향 창 쪽 → 바깥쪽
    for k, (x1, y1, x2, y2) in {"t": (0, 1, 0, 0), "b": (0, 0, 0, 1), "l": (1, 0, 0, 0)}.items():
        out.append(f'<linearGradient id="{sp}sh-{k}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{stops()}</linearGradient>\n')
    # 위 모서리: 중심 = 둥근 모서리의 중심, 반지름 RADIUS까지는 진하게
    c = PAD + RADIUS
    out.append(f'<radialGradient id="{sp}sh-ct" gradientUnits="userSpaceOnUse" cx="{c}" cy="{c}" r="{c}">'
               f'{stops(RADIUS / c)}</radialGradient>\n')
    # 아래 모서리: 중심 = 창의 각진 꼭짓점
    out.append(f'<radialGradient id="{sp}sh-cb" gradientUnits="userSpaceOnUse" cx="{PAD}" cy="{OVER}" r="{PAD}">'
               f'{stops()}</radialGradient>\n')
    return "".join(out)


def decoration(t):
    """decoration.svg: 활성/비활성 9조각 + 최대화용 가운데 조각.
    각 조각의 내용은 반드시 자기 크기 안에만 그림 (조각 크기 = 자르는 기준)."""
    side = PAD + OVER          # 왼쪽·오른쪽 조각 너비, 아래 조각 높이
    top = PAD + TITLE          # 위 조각 높이
    cw = STRETCH
    r = RADIUS
    c = PAD + r
    X = [0, side + 10, side + 10 + cw + 10]
    Yoff = [0, top + 10, top + 10 + cw + 10]
    block_h = Yoff[2] + side + 20
    defs, body = [], []

    def piece(prefix, sp, y0, title_col, outline, shadow_op):
        defs.append(gradients(sp, shadow_op))
        oc, oo = outline
        Y = [y0 + v for v in Yoff]

        def el(name, x, y, w, h, inner):
            body.append(f'<g id="{prefix}-{name}" transform="translate({x} {y})">'
                        f'<rect width="{w}" height="{h}" fill="#000" fill-opacity="0"/>{inner}</g>\n')

        # 위-왼쪽: 모서리 그림자 + 둥근 제목 표시줄 시작
        tl = (f'<rect width="{c}" height="{c}" fill="url(#{sp}sh-ct)"/>'
              f'<rect x="{c}" width="{side - c}" height="{PAD}" fill="url(#{sp}sh-t)"/>'
              f'<rect y="{c}" width="{PAD}" height="{top - c}" fill="url(#{sp}sh-l)"/>'
              f'<path d="M{PAD} {top} V{c} A{r} {r} 0 0 1 {c} {PAD} H{side} V{top} Z" fill="{title_col}"/>'
              # 테두리 선: 조각 가장자리에 닿는 직선은 획이 아니라 사각형으로 그림.
              # 획은 Qt가 경계를 선 굵기의 절반만큼 넓게 계산해 조각이 0.5px 커지고,
              # 그 결과 조각 전체가 살짝 축소되어 조각 사이에 가는 줄이 보임 (가상머신 캡처에서 확인).
              f'<rect x="{PAD}" y="{c}" width="1" height="{top - c}" fill="{oc}" fill-opacity="{oo}"/>'
              f'<path d="M{PAD + 0.5} {c} A{r - 0.5} {r - 0.5} 0 0 1 {c} {PAD + 0.5}" '
              f'fill="none" stroke="{oc}" stroke-opacity="{oo}"/>'
              f'<rect x="{c}" y="{PAD}" width="{side - c}" height="1" fill="{oc}" fill-opacity="{oo}"/>')
        el("topleft", X[0], Y[0], side, top, tl)
        tp = (f'<rect width="{cw}" height="{PAD}" fill="url(#{sp}sh-t)"/>'
              f'<rect y="{PAD}" width="{cw}" height="{TITLE}" fill="{title_col}"/>'
              f'<rect y="{PAD}" width="{cw}" height="1" fill="{oc}" fill-opacity="{oo}"/>')
        el("top", X[1], Y[0], cw, top, tp)
        el("topright", X[2], Y[0], side, top, f'<g transform="translate({side} 0) scale(-1 1)">{tl}</g>')
        # 왼쪽 / 오른쪽: 그림자 + (창 내용에 가려지는) 창 바탕
        lf = (f'<rect width="{PAD}" height="{cw}" fill="url(#{sp}sh-l)"/>'
              f'<rect x="{PAD}" width="{OVER}" height="{cw}" fill="{t["window"]}"/>'
              f'<rect x="{PAD}" width="1" height="{cw}" fill="{oc}" fill-opacity="{oo}"/>')
        el("left", X[0], Y[1], side, cw, lf)
        el("center", X[1], Y[1], cw, cw, f'<rect width="{cw}" height="{cw}" fill="{t["window"]}"/>')
        el("right", X[2], Y[1], side, cw, f'<g transform="translate({side} 0) scale(-1 1)">{lf}</g>')
        # 아래: 창 내용이 각져 있으므로 아래 모서리는 각지게
        bl = (f'<rect width="{PAD}" height="{OVER}" fill="url(#{sp}sh-l)"/>'
              f'<rect y="{OVER}" width="{PAD}" height="{PAD}" fill="url(#{sp}sh-cb)"/>'
              f'<rect x="{PAD}" width="{OVER}" height="{OVER}" fill="{t["window"]}"/>'
              f'<rect x="{PAD}" y="{OVER}" width="{OVER}" height="{PAD}" fill="url(#{sp}sh-b)"/>'
              f'<rect x="{PAD}" width="1" height="{OVER}" fill="{oc}" fill-opacity="{oo}"/>'
              f'<rect x="{PAD + 1}" y="{OVER - 1}" width="{OVER - 1}" height="1" fill="{oc}" fill-opacity="{oo}"/>')
        el("bottomleft", X[0], Y[2], side, side, bl)
        bt = (f'<rect width="{cw}" height="{OVER}" fill="{t["window"]}"/>'
              f'<rect y="{OVER}" width="{cw}" height="{PAD}" fill="url(#{sp}sh-b)"/>'
              f'<rect y="{OVER - 1}" width="{cw}" height="1" fill="{oc}" fill-opacity="{oo}"/>')
        el("bottom", X[1], Y[2], cw, side, bt)
        el("bottomright", X[2], Y[2], side, side, f'<g transform="translate({side} 0) scale(-1 1)">{bl}</g>')

    piece("decoration", "a-", 0, t["title"], t["outline"], t["shadow"])
    piece("decoration-inactive", "i-", block_h, t["title_inactive"], t["outline_inactive"], t["shadow_inactive"])
    # 최대화: 그림자·둥근 모서리 없이 제목 표시줄만 (가운데 조각만 사용됨)
    y = block_h * 2
    for name, col in (("decoration-maximized-center", t["title"]),
                      ("decoration-maximized-inactive-center", t["title_inactive"])):
        body.append(f'<rect id="{name}" x="0" y="{y}" width="{cw}" height="{cw}" fill="{col}"/>\n')
        y += cw + 10
    return svg(X[2] + side, y + 10, "".join(body), "".join(defs))


GLYPHS = {
    "close": lambda cx, cy: f'M{cx-2.3} {cy-2.3}L{cx+2.3} {cy+2.3}M{cx+2.3} {cy-2.3}L{cx-2.3} {cy+2.3}',
    "minimize": lambda cx, cy: f'M{cx-2.7} {cy}H{cx+2.7}',
    # 최대화: 작은 둥근 사각형 (로고와 같은 꼴)
    "maximize": lambda cx, cy: (f'M{cx-1.4} {cy-2.6}H{cx+1.4}A1.2 1.2 0 0 1 {cx+2.6} {cy-1.4}V{cy+1.4}'
                                f'A1.2 1.2 0 0 1 {cx+1.4} {cy+2.6}H{cx-1.4}A1.2 1.2 0 0 1 {cx-2.6} {cy+1.4}'
                                f'V{cy-1.4}A1.2 1.2 0 0 1 {cx-1.4} {cy-2.6}Z'),
    # 이전 크기로: 안쪽을 향한 두 화살촉
    "restore": lambda cx, cy: f'M{cx-0.6} {cy-2.8}V{cy-0.6}H{cx-2.8}M{cx+0.6} {cy+2.8}V{cy+0.6}H{cx+2.8}',
}


def button(t, kind):
    """버튼 한 종류의 여덟 가지 상태. 닫기만 강조색, 나머지는 중립색."""
    is_close = kind == "close"
    w, h = BTN_W, TITLE
    cx, cy = w / 2, h / 2
    x0, y0 = cx - BTN / 2, cy - BTN / 2

    def tile(color, opacity):
        return (f'<rect x="{x0}" y="{y0}" width="{BTN}" height="{BTN}" rx="{BTN_R}" '
                f'fill="{color}" fill-opacity="{opacity}"/>')

    def glyph(color, opacity):
        return (f'<path d="{GLYPHS[kind](cx, cy)}" fill="none" stroke="{color}" stroke-opacity="{opacity}" '
                f'stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round"/>')

    if is_close:
        rest = tile(t["accent"], 1)
        hover = tile(t["accent"], 1) + glyph("#FFFFFF", 0.95)
        pressed = tile(t["accent"], 1) + tile("#000000", 0.18) + glyph("#FFFFFF", 0.95)
    else:
        rest = tile(t["ink"], t["rest"])
        hover = tile(t["ink"], t["hover"]) + glyph(t["ink"], t["glyph_op"])
        pressed = tile(t["ink"], t["hover"] + 0.12) + glyph(t["ink"], t["glyph_op"])
    off = tile(t["ink"], t["off"])
    states = [
        ("active", rest), ("hover", hover), ("pressed", pressed),
        ("inactive", off), ("hover-inactive", hover), ("pressed-inactive", pressed),
        ("deactivated", tile(t["ink"], t["off"] * 0.6)), ("deactivated-inactive", tile(t["ink"], t["off"] * 0.5)),
    ]
    body = []
    for i, (name, inner) in enumerate(states):
        x = i * (w + 4)
        body.append(f'<g id="{name}-center" transform="translate({x} 0)">'
                    f'<rect width="{w}" height="{h}" fill="#000" fill-opacity="0"/>{inner}</g>\n')
    return svg(len(states) * (w + 4), h, "".join(body))


def rc(t):
    c = lambda rgb: ",".join(str(v) for v in rgb) + ",255"
    return f"""[General]
TitleAlignment=Center
TitleVerticalAlignment=Center
Animation=120
ActiveTextColor={c(t['text'])}
InactiveTextColor={c(t['text_inactive'])}
UseTextShadow=false
Shadow=true
LeftButtons=
RightButtons=IAX

[Layout]
BorderLeft=0
BorderRight=0
BorderBottom=0
TitleEdgeTop=0
TitleEdgeBottom=0
TitleEdgeLeft=10
TitleEdgeRight=8
TitleEdgeTopMaximized=0
TitleEdgeBottomMaximized=0
TitleEdgeLeftMaximized=10
TitleEdgeRightMaximized=8
TitleBorderLeft=8
TitleBorderRight=8
TitleHeight={TITLE}
ButtonWidth={BTN_W}
ButtonHeight={TITLE}
ButtonSpacing=0
ButtonMarginTop=0
ExplicitButtonSpacer=10
PaddingTop={PAD}
PaddingBottom={PAD}
PaddingLeft={PAD}
PaddingRight={PAD}
"""


def write(path, text):
    path.write_text(text, encoding="utf-8", newline="\n")


# 이전 이름의 테마(HiyoriRound 등)가 남지 않도록 Hiyori 테마 폴더를 비우고 다시 만듦
for old in OUT.glob("Hiyori*"):
    shutil.rmtree(old)

for theme_id, t in THEMES.items():
    d = OUT / theme_id
    d.mkdir(parents=True, exist_ok=True)
    write(d / "decoration.svg", decoration(t))
    for kind in ("close", "minimize", "maximize", "restore"):
        write(d / f"{kind}.svg", button(t, kind))
    write(d / f"{theme_id}rc", rc(t))
    write(d / "metadata.desktop",
          "[Desktop Entry]\n"
          f"Name={t['name']}\nName[ko]={t['name_ko']}\n"
          "Comment=Hiyori OS window decoration\n"
          "Comment[ko]=Hiyori OS 창 장식\n"
          "X-KDE-PluginInfo-Author=SEJIN0523\n"
          f"X-KDE-PluginInfo-Name={theme_id}\n"
          "X-KDE-PluginInfo-Version=2.0\n"
          "X-KDE-PluginInfo-License=GPL-2.0-or-later\n")
    write(d / "metadata.json", json.dumps({
        "KPlugin": {
            "Authors": [{"Name": "SEJIN0523"}],
            "Description": "Hiyori OS window decoration",
            "Description[ko]": "Hiyori OS 창 장식",
            "Id": theme_id,
            "License": "GPL-2.0-or-later",
            "Name": t["name"],
            "Name[ko]": t["name_ko"],
            "Version": "2.0",
        },
        "KPackageStructure": "KWin/Aurorae",
    }, ensure_ascii=False, indent=4) + "\n")
    print("생성:", d.relative_to(ROOT))
