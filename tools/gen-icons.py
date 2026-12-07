"""Hiyori 아이콘 테마 생성기.

실행: python -X utf8 tools/gen-icons.py <dalbit-os 저장소 경로>  (저장소 루트에서)
※ 앱 아이콘은 2026-12부터 tools/gen-app-icons.py가 그립니다. 이 스크립트를 다시 돌렸다면 그 뒤에 gen-app-icons.py도 돌리세요.

dalbit-os의 아이콘(둥근 사각 바탕 + 가는 선 그림)에서 그림 부분만 가져와 Hiyori 방식으로 다시 그립니다.

Hiyori 아이콘의 원칙
- 꼴은 하나: 로고(日)와 같은 둥근 사각형 바탕 위에 굵기가 같은 가는 선.
- 색을 파일에 박아 넣지 않습니다. KDE가 현재 색 구성표의 색으로 칠하므로(ColorScheme-* 클래스)
  밝은 테마와 어두운 테마, 다섯 가지 분위기에 아이콘 하나가 모두 맞춰집니다.
  - 앱 아이콘: 바탕 = 창 배경색, 선 = 글자색
  - 폴더: 그 분위기의 강조색
"""
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "system_files" / "usr" / "share" / "icons" / "hiyori"

STYLE = ('<defs><style id="current-color-scheme" type="text/css">'
         '.ColorScheme-Text { color: #232629; } '
         '.ColorScheme-Background { color: #ffffff; } '
         '.ColorScheme-Highlight { color: #2f7fe0; }'
         '</style></defs>')
HEAD = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">\n  ' + STYLE + '\n'

GLYPH_GROUP = ('<g class="ColorScheme-Text" transform="translate(12 12) scale(1.6667)" fill="none" '
               'stroke="currentColor" stroke-width="1.45" stroke-linecap="round" stroke-linejoin="round">')


def app_icon(glyph):
    """둥근 사각 바탕 + 선 그림. glyph는 24×24 좌표계의 SVG 요소들."""
    return (HEAD +
            '  <rect class="ColorScheme-Background" x="2" y="2" width="60" height="60" rx="17" fill="currentColor"/>\n'
            '  <rect class="ColorScheme-Text" x="2.5" y="2.5" width="59" height="59" rx="16.5" fill="none" '
            'stroke="currentColor" stroke-opacity="0.14"/>\n'
            f'  {GLYPH_GROUP}{glyph}</g>\n</svg>\n')


def folder_icon(emblem):
    """강조색 폴더. 뒤판은 같은 색을 조금 어둡게, 안의 표시는 흰 선."""
    back = "M6 14a4 4 0 0 1 4-4h14l5 5h25a4 4 0 0 1 4 4v29a4 4 0 0 1-4 4H10a4 4 0 0 1-4-4z"
    front = "M6 22a3 3 0 0 1 3-3h46a3 3 0 0 1 3 3v25a4 4 0 0 1-4 4H10a4 4 0 0 1-4-4z"
    mark = (f'  <g fill="none" stroke="#ffffff" stroke-opacity="0.9" stroke-width="2.2" stroke-linecap="round" '
            f'stroke-linejoin="round">{emblem}</g>\n') if emblem else ""
    return (HEAD +
            f'  <path class="ColorScheme-Highlight" fill="currentColor" d="{back}"/>\n'
            f'  <path fill="#000000" fill-opacity="0.2" d="{back}"/>\n'
            f'  <path class="ColorScheme-Highlight" fill="currentColor" d="{front}"/>\n'
            f'{mark}</svg>\n')


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    src = Path(sys.argv[1]) / "system_files" / "usr" / "share" / "icons" / "dalbit-dark"
    if not src.is_dir():
        sys.exit(f"dalbit-os 아이콘 폴더가 없습니다: {src}")
    if OUT.exists():
        shutil.rmtree(OUT)

    count = 0
    # 앱 아이콘: 선 그림 묶음(<g transform=...>...</g>)의 안쪽만 가져옴
    # Steam은 원래 아이콘을 씁니다 (사용자 요청).
    skip = re.compile(r"^(dalbit|distributor-logo|start-here|steam\.|com\.valvesoftware\.Steam\.)")
    for f in sorted((src / "apps" / "scalable").glob("*.svg")):
        if skip.match(f.name):
            continue
        m = re.search(r'<g transform="translate\(12 12\) scale\(1\.6667\)"[^>]*>(.*?)</g>', f.read_text(encoding="utf-8"), re.S)
        if not m:
            print("건너뜀 (형식이 다름):", f.name)
            continue
        write(OUT / "apps" / "scalable" / f.name, app_icon(m.group(1)))
        count += 1

    # 미디어 플레이어 Haruna는 VLC와 같은 재생 그림을 씀 (2026-11-30 기본 플레이어를 Haruna로 바꿈)
    vlc = OUT / "apps" / "scalable" / "org.videolan.VLC.svg"
    if vlc.exists():
        write(OUT / "apps" / "scalable" / "org.kde.haruna.svg", vlc.read_text(encoding="utf-8"))
        count += 1

    # Hiyori 탐색기 (org.hiyori.files): 폴더 그림
    write(OUT / "apps" / "scalable" / "hiyori-files.svg", app_icon(
        '<path d="M3 7.5a2 2 0 0 1 2-2h4.2l2 2H19a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><path d="M3 10.5h18"/>'))
    count += 1

    # 내 컴퓨터 (탐색기 왼쪽 목록의 "내 컴퓨터"): 모니터 그림
    write(OUT / "apps" / "scalable" / "hiyori-computer.svg", app_icon(
        '<rect x="3" y="4.5" width="18" height="12" rx="2.5"/><path d="M9 20h6M12 16.5V20"/>'))
    count += 1

    # 파일 탐색기 왼쪽 목록을 글자만 보이게 하는 빈 아이콘 (/usr/libexec/hiyori/places가 사용)
    blank = ('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16">\n'
             '  <!-- 파일 탐색기 왼쪽 목록을 글자만 보이게 하는 빈 아이콘 (보이지 않는 사각형 하나) -->\n'
             '  <rect width="16" height="16" fill="#000000" fill-opacity="0"/>\n</svg>\n')
    for name in ("hiyori-blank", "hiyori-blank-full"):
        write(OUT / "apps" / "scalable" / f"{name}.svg", blank)
        count += 1

    # 폴더: 안의 표시(마지막 <g>...</g>)만 가져옴
    for f in sorted((src / "places" / "scalable").glob("*.svg")):
        m = re.search(r'<g fill="none"[^>]*>(.*?)</g>', f.read_text(encoding="utf-8"), re.S)
        write(OUT / "places" / "scalable" / f.name, folder_icon(m.group(1) if m else ""))
        count += 1
    # 파일 탐색기는 "공개" 폴더에 folder-public 이름을 씀 (없으면 표시 없는 폴더로 나옴)
    publicshare = OUT / "places" / "scalable" / "folder-publicshare.svg"
    if publicshare.exists():
        write(OUT / "places" / "scalable" / "folder-public.svg", publicshare.read_text(encoding="utf-8"))
        count += 1

    # Hiyori 고유 아이콘 (24×24 좌표계의 선 그림)
    own = {
        # 밝게/어둡게: 반이 채워진 원
        "hiyori-theme": '<circle cx="12" cy="12" r="7.6"/><path d="M12 4.400a7.600 7.600 0 0 1 0 15.200z" fill="currentColor" stroke="none"/>',
        # 관리: 조절 막대 두 줄
        "hiyori-control": ('<path d="M4 8.500h8.500M17.500 8.500H20M4 15.500h2.500M11.500 15.500H20"/>'
                           '<circle cx="15" cy="8.500" r="2.500"/><circle cx="9" cy="15.500" r="2.500"/>'),
    }
    for name, glyph in own.items():
        write(OUT / "apps" / "scalable" / f"{name}.svg", app_icon(glyph))
        count += 1
    # 독의 트레이 옆에 놓이는 관리 버튼은 바탕 없이 선만 (다른 트레이 아이콘과 같은 방식)
    write(OUT / "apps" / "scalable" / "hiyori-control-symbolic.svg",
          HEAD + f"  {GLYPH_GROUP}{own['hiyori-control']}</g>\n</svg>\n")
    mark = (ROOT / "assets" / "logo" / "hiyori-symbolic.svg").read_text(encoding="utf-8")
    for name in ("start-here", "start-here-symbolic", "start-here-kde", "start-here-kde-symbolic",
                 "start-here-kde-plasma", "start-here-kde-plasma-symbolic",
                 "distributor-logo", "distributor-logo-symbolic"):
        write(OUT / "apps" / "scalable" / f"{name}.svg", mark)
        count += 1

    write(OUT / "index.theme", """[Icon Theme]
Name=Hiyori
Comment=Hiyori OS icons: one rounded-square shape, thin lines, colors from the current color scheme
Comment[ko]=Hiyori OS 아이콘: 둥근 사각형 하나의 꼴, 가는 선, 색은 현재 색 구성표를 따름
Inherits=breeze,hicolor
FollowsColorScheme=true
Directories=places/16,places/22,places/scalable,apps/scalable

# 작은 크기(파일 탐색기 왼쪽 목록 등)에서는 색 폴더 대신 Breeze의 선 아이콘을 씁니다.
# places/16, places/22는 이미지를 빌드할 때 build.sh가 Breeze에서 같은 이름의 아이콘을 복사해 채웁니다.
[places/16]
Size=16
Type=Fixed
Context=Places

[places/22]
Size=22
Type=Fixed
Context=Places

[places/scalable]
Size=64
MinSize=32
MaxSize=512
Type=Scalable
Context=Places

[apps/scalable]
Size=64
MinSize=16
MaxSize=512
Type=Scalable
Context=Applications
""")
    print(f"생성: {OUT.relative_to(ROOT)} (아이콘 {count + 1}개)")


main()
