#!/usr/bin/bash
# 테마 6종을 밝게/어둡게 두 가지씩 생성합니다.
# 테마마다 만들어지는 것: 색 구성표 2개, 배경화면 1벌(밝은/어두운 그림), 전역 테마 2개.
# 색을 바꾸거나 테마를 추가하려면 아래 표만 고치면 됩니다.
set -ouex pipefail

# ID|이름|밝은 테마 강조색|어두운 테마 강조색|밝은 배경(색1 색2 색3 빛색 빛세기)|어두운 배경(같은 순서)
THEMES=(
    "Sky|맑은 날|47,127,224|86,156,240|#9fcdff #d9ecff #fff1dc #ffffff 0.85|#081430 #15305c #3b4f8a #78a0ff 0.35"
    "Sakura|벚꽃|221,90,128|232,112,150|#ffc9d9 #f3dcff #fff0e8 #ffffff 0.80|#231027 #4a1c44 #8a3d62 #ff82b4 0.30"
    "Mist|새벽 안개|95,115,136|130,152,176|#cfd7e0 #eef0f3 #c3ccd6 #ffffff 0.85|#121519 #252a31 #3c444e #96aac3 0.22"
    "Matcha|말차|47,143,95|72,172,120|#c4e3c9 #eef4dd #c2e0d4 #fffff0 0.85|#0b1c15 #163626 #33604a #6ec896 0.25"
    "Sunset|노을|222,102,54|236,124,76|#d6c6ff #ffc0c6 #ffd6ae #fff0c8 0.85|#170f2e #56214f #b9503d #ff965a 0.45"
    "Kokage|코카게|47,109,184|81,149,225|#ddeefb #f3f9fe #e4f3fd #ffffff 0.85|#0b1120 #111a30 #0a0f1c #5195e1 0.20"
)
# 기본 6종은 tools/render-wallpaper.cjs가 생성한 PNG를 사용합니다. 아래는 기존 SVG 생성 규칙입니다.
# 배경화면 그림이 따로 있으면(assets/themes/<id>-light.svg · -dark.svg) 위 색 대신 그 그림을 씀
#   코카게: tools/gen-kokage-wallpaper.py로 만든 나뭇잎 그늘 그림

# 창 · 버튼 바탕색까지 바꾸는 분위기 (Breeze 값 → 새 값). tools/gen-decorations.py의 OVERRIDE와 같은 색
#   코카게(형제 OS): 밝게는 옅은 하늘빛 회색, 어둡게는 남색이 도는 밤색
declare -A TINT=(
    [HiyoriKokageLight]="239,240,241=233,241,249 227,229,231=221,231,242"
    [HiyoriKokageDark]="32,35,38=17,24,41 20,22,24=11,16,30 29,31,34=15,21,38 41,44,48=24,33,56 49,54,59=32,43,70 42,46,50=22,30,52 161,169,177=150,170,196"
)

BREEZE_ACCENT="61,174,233"   # Breeze 색 구성표에서 강조색으로 쓰이는 값
SCHEMES=/usr/share/color-schemes
LNF=/usr/share/plasma/look-and-feel
WALLPAPERS=/usr/share/wallpapers

wallpaper_svg() { # 색1 색2 색3 빛색 빛세기
    cat <<EOF
<svg xmlns="http://www.w3.org/2000/svg" width="3840" height="2160" viewBox="0 0 3840 2160">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="$1"/>
      <stop offset="0.55" stop-color="$2"/>
      <stop offset="1" stop-color="$3"/>
    </linearGradient>
    <radialGradient id="g1" cx="0.27" cy="0.32" r="0.42">
      <stop offset="0" stop-color="$4" stop-opacity="$5"/>
      <stop offset="1" stop-color="$4" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="g2" cx="0.76" cy="0.66" r="0.34">
      <stop offset="0" stop-color="$4" stop-opacity="$5"/>
      <stop offset="1" stop-color="$4" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <rect width="3840" height="2160" fill="url(#bg)"/>
  <rect width="3840" height="2160" fill="url(#g1)"/>
  <rect width="3840" height="2160" fill="url(#g2)" opacity="0.7"/>
</svg>
EOF
}

render() { # SVG파일 출력폴더
    mkdir -p "$2"
    if command -v rsvg-convert >/dev/null; then
        rsvg-convert -w 3840 -h 2160 "$1" -o "$2/3840x2160.png"
    else
        cp "$1" "$2/3840x2160.svg"
    fi
}

make_wallpaper() { # 패키지ID 이름 밝은SVG 어두운SVG
    local dir="$WALLPAPERS/$1"
    mkdir -p "$dir/contents"
    local src="/ctx/wallpapers/$1/contents" sub res
    case "$1" in
        Hiyori-Sky|Hiyori-Sakura|Hiyori-Mist|Hiyori-Matcha|Hiyori-Sunset|Hiyori-Kokage)
            for sub in images images_dark; do
                mkdir -p "$dir/contents/$sub"
                for res in 2560x1600 3840x2160 5120x2880 5120x3200; do
                    install -m 0644 "$src/$sub/$res.png" "$dir/contents/$sub/$res.png"
                done
            done
            ;;
        *)
            render "$3" "$dir/contents/images"
            render "$4" "$dir/contents/images_dark"
            ;;
    esac
    cat > "$dir/metadata.json" <<EOF
{
    "KPackageStructure": "Wallpaper/Images",
    "KPlugin": { "Id": "$1", "Name": "$2", "License": "MIT" }
}
EOF
}

make_scheme() { # 기반(BreezeLight|BreezeDark) ID 이름 강조색
    sed -e '/^Name\[/d' \
        -e "s|^Name=.*|Name=$3|" \
        -e "s|^ColorScheme=.*|ColorScheme=$2|" \
        -e "s|${BREEZE_ACCENT}|$4|g" \
        "$SCHEMES/$1.colors" > "$SCHEMES/$2.colors"
    local pair
    for pair in ${TINT[$2]:-}; do
        sed -i -E "s/(^|[=,])${pair%%=*}(\$|[^0-9])/\1${pair#*=}\2/" "$SCHEMES/$2.colors"
    done
    # 머리글(도구 막대) 바탕을 창 바탕과 같게.
    # Breeze 색은 선택된 창의 도구 막대를 진하게 칠하는데, 앱이 도구 막대 양옆에 3px씩 창 바탕색을 남겨서
    # 그 띠가 창 가장자리에서 위로 삐져나온 회색선처럼 보였음 (2026-12-01 실제 PC 스크린샷에서 확인).
    local f="$SCHEMES/$2.colors" bg
    bg=$(kreadconfig6 --file "$f" --group "Colors:Window" --key BackgroundNormal)
    [[ -n "$bg" ]] || { echo "창 바탕색을 읽지 못했습니다: $f"; exit 1; }
    for key in BackgroundNormal BackgroundAlternate; do
        kwriteconfig6 --file "$f" --group "Colors:Header" --key "$key" "$bg"
        kwriteconfig6 --file "$f" --group "Colors:Header" --group "Inactive" --key "$key" "$bg"
    done
}

make_lnf() { # 패키지ID 이름 색구성표 아이콘테마 배경화면 (6번째 인자: 예전 Aurorae 창장식, 지금은 Breeze 사용)
    local dir="$LNF/$1"
    mkdir -p "$dir/contents/layouts"
    cat > "$dir/metadata.json" <<EOF
{
    "KPackageStructure": "Plasma/LookAndFeel",
    "KPlugin": {
        "Id": "$1",
        "Name": "$2",
        "Description": "Hiyori OS 테마",
        "Version": "1.0",
        "License": "MIT"
    },
    "X-Plasma-APIVersion": "2"
}
EOF
    cat > "$dir/contents/defaults" <<EOF
[kdeglobals][KDE]
widgetStyle=Breeze

[kdeglobals][General]
ColorScheme=$3

[kdeglobals][Icons]
Theme=$4

[plasmarc][Theme]
name=hiyori-miyabi-${1##*.}

[Wallpaper]
Image=$5

[kcminputrc][Mouse]
cursorTheme=breeze_cursors

[kwinrc][org.kde.kdecoration2]
library=org.kde.breeze
theme=Breeze

[KSplash]
Theme=org.kde.breeze.desktop
EOF
    # 새 사용자의 기본 배치는 "독" (위쪽 막대는 hiyori-layout으로 바꿈)
    cat /ctx/layouts/common.js /ctx/layouts/dock.js /ctx/layouts/desktop.js \
        | sed "s/@BROWSER@/${HIYORI_BROWSER:?}/g" > "$dir/contents/layouts/org.kde.plasma.desktop-layout.js"
}

for f in BreezeLight BreezeDark; do
    [[ -f "$SCHEMES/$f.colors" ]] || { echo "기반 색 구성표가 없습니다: $f"; exit 1; }
done

for row in "${THEMES[@]}"; do
    IFS='|' read -r id name accent_light accent_dark wall_light wall_dark <<< "$row"

    # shellcheck disable=SC2086  # 색 목록을 인자 여러 개로 나누기 위해 따옴표를 쓰지 않습니다
    wallpaper_svg $wall_light > "/tmp/$id-light.svg"
    # shellcheck disable=SC2086
    wallpaper_svg $wall_dark > "/tmp/$id-dark.svg"
    for m in light dark; do
        if [[ -f "/ctx/assets/themes/${id,,}-$m.svg" ]]; then cp "/ctx/assets/themes/${id,,}-$m.svg" "/tmp/$id-$m.svg"; fi
    done
    make_wallpaper "Hiyori-$id" "Hiyori $name" "/tmp/$id-light.svg" "/tmp/$id-dark.svg"

    make_scheme BreezeLight "Hiyori${id}Light" "Hiyori $name (밝게)"   "$accent_light"
    make_scheme BreezeDark  "Hiyori${id}Dark"  "Hiyori $name (어둡게)" "$accent_dark"

    make_lnf "org.hiyori.${id,,}.light" "Hiyori $name (밝게)"   "Hiyori${id}Light" hiyori "Hiyori-$id" "Hiyori${id}"
    make_lnf "org.hiyori.${id,,}.dark"  "Hiyori $name (어둡게)" "Hiyori${id}Dark" hiyori-dark "Hiyori-$id" "Hiyori${id}Dark"
done

# 이전 Hiyori OS에서 쓰던 배경화면도 선택할 수 있게 넣습니다.
make_wallpaper "Hiyori-Dawn" "Hiyori Soft Dawn / Midnight Flow" \
    /ctx/assets/legacy/soft-dawn-light.svg /ctx/assets/legacy/midnight-flow-dark.svg
