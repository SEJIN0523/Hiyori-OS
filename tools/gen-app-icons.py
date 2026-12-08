"""Hiyori 앱 아이콘 (3판: 타일 없이 그림만, 앱마다 고유 색 — 2026-12-08 사용자 선택 "B").

실행: python3 tools/gen-app-icons.py            → apps/scalable 앱 아이콘을 다시 씀
      python3 tools/gen-app-icons.py --preview  → /tmp/hiyori-icons-preview/ 에 테마별 미리보기 SVG

원칙
- 타일(네모 바탕) 없음. 그림이 곧 아이콘.
- 그림 = 가는 선(글자색) + 핵심 부분 하나만 그 앱의 고유 색으로 채움. 고유 색 면에는 옅은 광택.
- 고유 색(COLORS)은 분위기(테마)와 상관없이 늘 같음. 선만 KDE의 ColorScheme-Text를 따라
  밝게/어둡게에서 모두 보임.

그림 좌표는 24×24. 조각 종류:
  line  글자색 선            acc   고유 색 면(+광택)       tint  고유 색 옅은 면
  aline 고유 색 선           wline 흰 선(고유 색 면 위)   wfill 흰 면(고유 색 면 위)
  ink   글자색 면            bline 바탕색 선(ink 면 위)   dark  늘 어두운 면
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "system_files" / "usr" / "share" / "icons" / "hiyori" / "apps" / "scalable"

STYLE = ('<style id="current-color-scheme" type="text/css">'
         '.ColorScheme-Text { color: #232629; } '
         '.ColorScheme-Background { color: #ffffff; }'
         '</style>')

DEFS = (
    # 타일 그늘: 아래로 갈수록 아주 조금 어둡게 (밝은/어두운 테마 모두 자연스러움)
    '<linearGradient id="shade" x1="0" y1="0" x2="0" y2="1">'
    '<stop offset="0.45" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.07"/>'
    '</linearGradient>'
    # 타일 위쪽 안쪽 빛 테두리
    '<linearGradient id="rim" x1="0" y1="0" x2="0" y2="1">'
    '<stop offset="0" stop-color="#fff" stop-opacity="0.45"/><stop offset="0.3" stop-color="#fff" stop-opacity="0"/>'
    '</linearGradient>'
    # 강조색 면의 광택 (그림 좌표 24 기준)
    '<linearGradient id="gloss" x1="0" y1="0" x2="0" y2="1">'
    '<stop offset="0" stop-color="#fff" stop-opacity="0.32"/><stop offset="0.6" stop-color="#fff" stop-opacity="0"/>'
    '</linearGradient>'
)

# (2판의 타일. 3판에서는 쓰지 않음)
_OLD_TILE = ('<rect class="ColorScheme-Background" x="2" y="2" width="60" height="60" rx="17" fill="currentColor"/>'
        '<rect x="2" y="2" width="60" height="60" rx="17" fill="url(#shade)"/>'
        '<rect x="3.25" y="3.25" width="57.5" height="57.5" rx="15.8" fill="none" stroke="url(#rim)" stroke-width="1.2"/>'
        '<rect class="ColorScheme-Text" x="2.5" y="2.5" width="59" height="59" rx="16.5" fill="none" '
        'stroke="currentColor" stroke-opacity="0.13"/>')

SW = 1.5   # 선 굵기 (그림 좌표)


def el(kind, shape, color="#3E8CE6"):
    """shape: SVG 요소 문자열(속성 없이 모양만). kind에 맞는 칠/선을 붙임. color = 그 앱의 고유 색."""
    def put(attrs):
        return re.sub(r"^<(\w+)", lambda m: f"<{m.group(1)} {attrs}", shape)
    line = f'fill="none" stroke="currentColor" stroke-width="{SW}" stroke-linecap="round" stroke-linejoin="round"'
    if kind == "line":
        return put(f'class="ColorScheme-Text" {line}')
    if kind == "aline":
        return put(line.replace('stroke="currentColor"', f'stroke="{color}"').replace(str(SW), "1.9"))
    if kind == "bline":
        return put(f'class="ColorScheme-Background" {line.replace(str(SW), "1.7")}')
    if kind == "wline":
        return put(f'fill="none" stroke="#fff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"')
    if kind == "wfill":
        return put('fill="#fff"')
    if kind == "tint":
        return put(f'fill="{color}" fill-opacity="0.22"')
    if kind == "ink":
        return put('class="ColorScheme-Text" fill="currentColor"')
    if kind == "dark":   # 밝기와 상관없이 늘 어두운 면 (터미널 화면) + 어두운 테마에서 보이게 옅은 테두리
        return put('fill="#1f2329"') + put('class="ColorScheme-Text" fill="none" stroke="currentColor" stroke-opacity="0.25" stroke-width="0.8"')
    if kind == "acc":
        return put(f'fill="{color}"') + put('fill="url(#gloss)"')
    raise ValueError(kind)


def icon(parts, color="#3E8CE6"):
    body = "".join(el(k, s, color) for k, s in parts)
    # 그림(24×24)을 64칸의 거의 전체(58)로 키움
    return ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">\n'
            f'  <defs>{STYLE}{DEFS}</defs>\n'
            f'  <g transform="translate(3 3) scale(2.4167)">{body}</g>\n</svg>\n')


G = {
    # 탐색기: 뒤판(옅은 강조) + 앞판(강조)
    "folder": [("tint", '<path d="M3 16V6.5a2 2 0 0 1 2-2h3.7a2 2 0 0 1 1.4.6l1.4 1.4H19a2 2 0 0 1 2 2V16z"/>'),
               ("acc", '<path d="M3 10.5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>'),
               ("wline", '<path d="M9.5 15.5h5"/>')],
    # 내 컴퓨터: 테두리 + 강조색 화면
    "computer": [("line", '<rect x="3" y="4.5" width="18" height="12.5" rx="2.5"/>'),
                 ("acc", '<rect x="5.2" y="6.7" width="13.6" height="8.1" rx="1.2"/>'),
                 ("line", '<path d="M9 20.5h6M12 17v3.5"/>')],
    # 관리: 조절 막대 + 강조색 손잡이
    "control": [("line", '<path d="M4 8.5h8.2M17.8 8.5H20M4 15.5h2.2M11.8 15.5H20"/>'),
                ("acc", '<circle cx="15" cy="8.5" r="2.8"/>'), ("acc", '<circle cx="9" cy="15.5" r="2.8"/>')],
    # 밝게/어둡게
    "theme": [("line", '<circle cx="12" cy="12" r="7.6"/>'),
              ("acc", '<path d="M12 4.4a7.6 7.6 0 0 1 0 15.2z"/>')],
    # 자원 위젯: 고리 게이지 + 맥박선
    "gauge": [("tint", '<path d="M12 3.6a8.4 8.4 0 1 0 0.01 0zM12 6a6 6 0 1 1-0.01 0z" fill-rule="evenodd"/>'),
              ("acc", '<path d="M12 3.6a8.4 8.4 0 0 1 8.4 8.4h-2.4A6 6 0 0 0 12 6zM20.4 12a8.4 8.4 0 0 1-12.34 7.42l1.13-2.12A6 6 0 0 0 18 12z"/>'),
              ("line", '<path d="M8.6 12.5h1.5l1-2 1.8 4 1-2h1.5"/>')],
    # 메모장: 종이 + 강조색 머리띠 + 글줄
    "notepad": [("line", '<rect x="5" y="3.5" width="14" height="17" rx="2.5"/>'),
                ("acc", '<path d="M5 6a2.5 2.5 0 0 1 2.5-2.5h9A2.5 2.5 0 0 1 19 6v1.8H5z"/>'),
                ("line", '<path d="M8.5 11.5h7M8.5 14.5h7M8.5 17.5h4"/>')],
    # 메모 위젯: 강조색 포스트잇 + 접힌 귀
    "sticky": [("acc", '<path d="M6.5 4h11A2.5 2.5 0 0 1 20 6.5v8.3L14.8 20H6.5A2.5 2.5 0 0 1 4 17.5v-11A2.5 2.5 0 0 1 6.5 4z"/>'),
               ("wfill", '<path d="M20 14.8L14.8 20v-3.3a1.9 1.9 0 0 1 1.9-1.9z" fill-opacity="0.55"/>'),
               ("wline", '<path d="M7.8 9h8.4M7.8 12.2h5.5"/>')],
    # 압축: 강조색 뚜껑 + 상자
    "archive": [("acc", '<rect x="3" y="4" width="18" height="5" rx="1.6"/>'),
                ("line", '<path d="M4.5 9v9a2 2 0 0 0 2 2h11a2 2 0 0 0 2-2V9"/>'),
                ("line", '<path d="M10 12.8h4"/>')],
    # 앱 가게: 강조색 가방
    "bag": [("line", '<path d="M8.8 9V7.2a3.2 3.2 0 0 1 6.4 0V9"/>'),
            ("acc", '<path d="M4.8 9h14.4l-1.1 10a1.8 1.8 0 0 1-1.8 1.6H7.7A1.8 1.8 0 0 1 5.9 19z"/>'),
            ("wline", '<path d="M9.5 13a2.5 2.5 0 0 0 5 0"/>')],
    # 웹: 강조색 지구 + 흰 경선
    "globe": [("acc", '<circle cx="12" cy="12" r="8.6"/>'),
              ("wline", '<path d="M3.6 12h16.8M12 3.4c2.3 2.4 3.4 5.3 3.4 8.6s-1.1 6.2-3.4 8.6c-2.3-2.4-3.4-5.3-3.4-8.6s1.1-6.2 3.4-8.6z"/>')],
    # 사진: 틀 + 강조색 산과 해
    "image": [("line", '<rect x="3" y="4.5" width="18" height="15" rx="2.5"/>'),
              ("acc", '<path d="M4.6 18.2l4.6-5.4 3.4 3.7 2.6-2.6 4.3 4.3z"/>'),
              ("acc", '<circle cx="15.6" cy="9" r="1.8"/>')],
    # 동영상: 강조색 화면 + 흰 재생 삼각형
    "video": [("acc", '<rect x="3" y="5.5" width="18" height="13" rx="3"/>'),
              ("wfill", '<path d="M10.2 9.4v5.2a.6.6 0 0 0 .9.5l4.2-2.6a.6.6 0 0 0 0-1l-4.2-2.6a.6.6 0 0 0-.9.5z"/>')],
    # 터미널: 글자색 화면 + 강조색 프롬프트
    "terminal": [("dark", '<rect x="3" y="4.5" width="18" height="15" rx="3"/>'),
                 ("aline", '<path d="M7 9.5l2.8 2.5L7 14.5"/>'),
                 ("wline", '<path d="M12.5 14.5h4.5"/>')],
    # 시스템 감시: 틀 + 강조색 맥박
    "pulse": [("line", '<rect x="3" y="4.5" width="18" height="15" rx="3"/>'),
              ("aline", '<path d="M5.8 12.5h2.8l1.7-3.8 3.2 7.6 1.7-3.8h3"/>')],
    # 설정: 맑은 날의 해 (히요리)
    "sun": [("acc", '<circle cx="12" cy="12" r="3.9"/>'),
            ("line", '<path d="M12 3.2v2M12 18.8v2M3.2 12h2M18.8 12h2M5.8 5.8l1.4 1.4M16.8 16.8l1.4 1.4M5.8 18.2l1.4-1.4M16.8 7.2l1.4-1.4"/>')],
    # 화면 찍기: 사진기 + 강조색 렌즈
    "camera": [("line", '<path d="M4.5 8h2.8l1.5-2.2a1.5 1.5 0 0 1 1.2-.6h4a1.5 1.5 0 0 1 1.2.6L16.7 8h2.8A1.5 1.5 0 0 1 21 9.5v8.5a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 18V9.5A1.5 1.5 0 0 1 4.5 8z"/>'),
               ("acc", '<circle cx="12" cy="13.5" r="3.6"/>'), ("wfill", '<circle cx="13.1" cy="12.4" r="1" fill-opacity="0.8"/>')],
    # 권한(Flatseal): 강조색 방패 + 흰 체크
    "shield": [("acc", '<path d="M12 3.2l7 2.6v5.4c0 4.3-2.9 7.6-7 9.4-4.1-1.8-7-5.1-7-9.4V5.8z"/>'),
               ("wline", '<path d="M8.8 12.2l2.2 2.2 4.2-4.4"/>')],
    # 폰 연결: 폰 + 강조색 화면 + 신호
    "phone": [("line", '<rect x="5.5" y="3" width="10" height="18" rx="2.5"/>'),
              ("acc", '<rect x="7.2" y="5.3" width="6.6" height="10.6" rx="1"/>'),
              ("line", '<path d="M9.5 18.4h2"/>'),
              ("aline", '<path d="M18.2 8.5a5 5 0 0 1 0 7"/>')],
    # 문서 보기(Okular): 종이 + 강조색 돋보기
    "docsearch": [("line", '<path d="M14 3H7.5A2.5 2.5 0 0 0 5 5.5v13A2.5 2.5 0 0 0 7.5 21h4M14 3l5 5M14 3v3.5A1.5 1.5 0 0 0 15.5 8H19v3"/>'),
                  ("acc", '<path d="M16 12a3.6 3.6 0 1 0 0.01 0zM16 13.7a1.9 1.9 0 1 1-0.01 0z" fill-rule="evenodd"/>'),
                  ("line", '<path d="M18.6 18.2l2 2"/>')],
    # 표 계산: 틀 + 강조색 머리줄
    "sheet": [("acc", '<path d="M3 6.5A2.5 2.5 0 0 1 5.5 4h13A2.5 2.5 0 0 1 21 6.5V9H3z"/>'),
              ("line", '<path d="M3 9v8.5A2.5 2.5 0 0 0 5.5 20h13a2.5 2.5 0 0 0 2.5-2.5V9M3 14.5h18M9.5 9v11"/>')],
    # 발표: 화면 + 강조색 막대 그래프
    "slides": [("line", '<rect x="3" y="4" width="18" height="12.5" rx="2.2"/><path d="M12 16.5v3M8.5 20.5h7"/>'),
               ("acc", '<rect x="7" y="10" width="2.4" height="4" rx=".6"/>'), ("acc", '<rect x="10.8" y="7.6" width="2.4" height="6.4" rx=".6"/>'),
               ("acc", '<rect x="14.6" y="9" width="2.4" height="5" rx=".6"/>')],
    # 문서: 종이 + 강조색 접힌 귀 + 글줄
    "doc": [("line", '<path d="M14 3H7.5A2.5 2.5 0 0 0 5 5.5v13A2.5 2.5 0 0 0 7.5 21h9a2.5 2.5 0 0 0 2.5-2.5V8"/>'),
            ("acc", '<path d="M14 3l5 5h-3.5A1.5 1.5 0 0 1 14 6.5z"/>'),
            ("line", '<path d="M8.5 11.5h7M8.5 14.5h7M8.5 17.5h4.5"/>')],
}

# 앱마다 고유 색 (테마와 상관없이 늘 같음)
COLORS = {
    "folder": "#3E8CE6", "computer": "#5B6B7F", "control": "#8A63D2", "theme": "#E9A23B",
    "gauge": "#22A06B", "notepad": "#E9A23B", "sticky": "#F0BE32", "archive": "#B07C4A",
    "bag": "#E0497A", "globe": "#F26B2A", "image": "#1FA9A0", "video": "#E5484D",
    "terminal": "#22A06B", "pulse": "#22A06B", "sun": "#6B7BD9", "camera": "#5B6B7F",
    "shield": "#2F9E62", "phone": "#3E8CE6", "docsearch": "#D9534F", "sheet": "#2F9E62",
    "slides": "#E8743D", "doc": "#3E8CE6",
}
NAMES = {
    "folder": ["hiyori-files", "org.kde.dolphin", "system-file-manager"],
    "computer": ["hiyori-computer"],
    "control": ["hiyori-control"],
    "theme": ["hiyori-theme"],
    "gauge": ["hiyori-monitor"],
    "notepad": ["hiyori-notepad"],
    "sticky": ["hiyori-notes"],
    "archive": ["ark", "org.kde.ark", "utilities-file-archiver"],
    "bag": ["org.kde.discover", "plasmadiscover"],
    # 기본 브라우저(Firefox)만. Chrome은 자기 아이콘을 씀 (같은 지구 그림이 둘이면 헷갈림)
    "globe": ["org.mozilla.firefox", "firefox", "web-browser"],
    "image": ["gwenview", "org.kde.gwenview"],
    "video": ["org.kde.haruna", "org.videolan.VLC", "vlc"],
    "terminal": ["org.kde.konsole", "utilities-terminal"],
    "pulse": ["org.kde.plasma-systemmonitor", "utilities-system-monitor"],
    "sun": ["preferences-system", "systemsettings"],
    "camera": ["accessories-screenshot", "org.kde.spectacle", "spectacle"],
    "shield": ["com.github.tchx84.Flatseal"],
    "phone": ["kdeconnect", "org.kde.kdeconnect.app"],
    "docsearch": ["okular", "org.kde.okular"],
    "sheet": ["org.libreoffice.LibreOffice.calc"],
    "slides": ["org.libreoffice.LibreOffice.impress"],
    "doc": ["org.libreoffice.LibreOffice", "org.libreoffice.LibreOffice.startcenter", "org.libreoffice.LibreOffice.writer"],
}

# 미리보기용 색 (themes.sh의 강조색 · Breeze 창 배경/글자색)
PREVIEW = {
    "sky-light": ("#232629", "#eff0f1", "#2f7fe0"), "sky-dark": ("#fcfcfc", "#202326", "#569cf0"),
    "sakura-light": ("#232629", "#eff0f1", "#dd5a80"), "matcha-dark": ("#fcfcfc", "#202326", "#48ac78"),
    "sunset-light": ("#232629", "#eff0f1", "#de6636"), "mist-dark": ("#fcfcfc", "#202326", "#8298b0"),
}


def main():
    if "--preview" in sys.argv:
        out = Path("/tmp/hiyori-icons-preview")
        out.mkdir(exist_ok=True)
        for theme, (text, bg, hl) in PREVIEW.items():
            for key, parts in G.items():
                s = icon(parts, COLORS[key]).replace("#232629", text).replace("#ffffff", bg)
                (out / f"{theme}--{key}.svg").write_text(s, encoding="utf-8")
        print(out)
        return
    n = 0
    for key, names in NAMES.items():
        for name in names:
            (OUT / f"{name}.svg").write_text(icon(G[key], COLORS[key]), encoding="utf-8", newline="\n")
            n += 1
    print(f"앱 아이콘 {n}개를 다시 그림 → {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
