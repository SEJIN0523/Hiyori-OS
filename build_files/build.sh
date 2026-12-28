#!/usr/bin/bash
# Hiyori OS 이미지 빌드 스크립트 (Containerfile 안에서 실행됨)
# "Dalbit 검증"이라고 적힌 부분은 dalbit-os에서 실제 빌드와 노트북 사용으로 확인된 방식입니다.
set -ouex pipefail

source /ctx/branding.env
echo "기반: $(. /etc/os-release && echo "$PRETTY_NAME")"

### 1. 패키지 -----------------------------------------------------------
PACKAGES=(
    # 한글
    fcitx5 fcitx5-hangul fcitx5-configtool kcm-fcitx5
    google-noto-sans-cjk-fonts google-noto-serif-cjk-fonts
    langpacks-ko glibc-langpack-ko
    # 부팅 화면(Plymouth) script 테마 실행용
    plymouth-plugin-script
    # 동그란 창 버튼 (SVG 창 장식 엔진)
    aurorae
    # 기본 브라우저 (기반 이미지에 들어 있지만 확실히 해 둠)
    firefox
    # 위쪽 막대의 소리 조절 (pactl, PipeWire와 함께 동작)
    pulseaudio-utils
    # 휴대폰 연동 (파일 전송, 알림, 클립보드 공유)
    kde-connect
    # 작업 관리자 (Ctrl+Shift+Esc)
    plasma-systemmonitor
    # 테마 고르는 창(hiyori-theme)
    kdialog
    # 점검 도구(hiyori-check)와 업데이트 알림이 쓰는 도구
    libva-utils
    jq
    # 무선 랜 펌웨어: Intel 7265 및 MacBook Pro A1502 Early 2015의 Broadcom BCM43602
    # (BCM43602는 커널 brcmfmac 드라이버 사용; Fedora 공식 펌웨어 패키지)
    iwlwifi-mvm-firmware
    brcmfmac-firmware
    # Hiyori 탐색기 (화면 QML + 동작 파이썬). 시스템 Qt를 그대로 쓰는 페도라 PySide6
    python3-pyside6
    # 게임 화면 위 성능 표시 (Flatpak이 아닌 게임용. Steam은 Flatpak 확장을 따로 씀)
    mangohud
)

# 저장소에 없는 패키지가 있으면 어떤 것인지 로그에 남기고 실패 (Dalbit 검증)
missing=()
for p in "${PACKAGES[@]}"; do
    dnf5 repoquery --quiet --available "$p" | grep -q . || rpm -q "$p" >/dev/null 2>&1 || missing+=("$p")
done
if (( ${#missing[@]} )); then
    echo "저장소에서 찾을 수 없는 패키지: ${missing[*]}"
    exit 1
fi
dnf5 install -y "${PACKAGES[@]}"

# MacBook Pro A1502 (Early 2015)의 BCM43602가 brcmfmac에 필요한 펌웨어가 이미지에 있는지 확인
rpm -q brcmfmac-firmware
test -f /usr/lib/firmware/brcm/brcmfmac43602-pcie.bin.xz || {
    echo "BCM43602 펌웨어 파일이 없습니다"
    exit 1
}

# MacBookPro12,1의 순정 AirPort에서만 시간대 기반 국가 코드 추정을 생략한다.
# 이미 펌웨어에 전달된 국가 코드는 brcmfmac이 '00' 요청을 무시하므로 되돌릴 수 없다.
# 명시적인 지역 설정은 우선하며, 전역 iw reg set 명령은 실행하지 않는다.
python3 - <<'PY'
from pathlib import Path

rules = Path('/usr/lib/udev/rules.d/85-regulatory.rules')
fedora = 'SUBSYSTEM=="ieee80211", ACTION=="add", RUN+="/usr/sbin/setregdomain"'
original = rules.read_text()
if original.splitlines().count(fedora) != 1:
    raise SystemExit('Fedora 85-regulatory.rules 변경 감지: 무선 지역 설정 규칙 확인 필요')
guard = r'''SUBSYSTEM=="ieee80211", ACTION=="add", TEST!="/etc/sysconfig/regdomain", \
  SUBSYSTEMS=="pci", DRIVERS=="brcmfmac", ATTRS{vendor}=="0x14e4", ATTRS{device}=="0x43ba", \
  ATTRS{subsystem_vendor}=="0x106b", ATTRS{subsystem_device}=="0x0133", \
  PROGRAM=="/usr/bin/grep -Fxq MacBookPro12,1 /sys/class/dmi/id/product_name", \
  PROGRAM=="/usr/bin/test /etc/localtime -ef /usr/share/zoneinfo/Asia/Seoul", \
  GOTO="hiyori_airport_end"'''
lines = original.splitlines()
idx = lines.index(fedora)
lines[idx:idx+1] = [guard, fedora, 'LABEL="hiyori_airport_end"']
rules.write_text('\n'.join(lines) + '\n')
PY

# 빌드 중에만 필요한 도구 (기반 이미지에 없던 것만 설치했다가 마지막에 제거)
TEMP_PKGS=()
for p in librsvg2-tools unzip gettext xorg-x11-server-Xvfb; do
    rpm -q "$p" >/dev/null 2>&1 || TEMP_PKGS+=("$p")
done
if (( ${#TEMP_PKGS[@]} )); then dnf5 install -y "${TEMP_PKGS[@]}"; fi

### 2. 글꼴: Pretendard(화면), D2Coding(터미널) — 버전과 체크섬 고정 (Dalbit 검증)
FONT_TMP=$(mktemp -d)
curl -fsSL --retry 3 -o "$FONT_TMP/pretendard.zip" \
    https://github.com/orioncactus/pretendard/releases/download/v1.3.9/Pretendard-1.3.9.zip
echo "04be351a74d6bf7d60c480a3087e51d185485d35a52023142af1df19eb8c428a  $FONT_TMP/pretendard.zip" | sha256sum -c -
curl -fsSL --retry 3 -o "$FONT_TMP/d2coding.zip" \
    https://github.com/naver/d2codingfont/releases/download/VER1.4.0/D2Coding-Ver1.4.0-20261003.zip
echo "17e2da5e2879006eb725b87943f7988736ef8b6c9f8b84bc8e3bdbcb8dd46744  $FONT_TMP/d2coding.zip" | sha256sum -c -
unzip -q "$FONT_TMP/pretendard.zip" -d "$FONT_TMP/p"
unzip -q "$FONT_TMP/d2coding.zip" -d "$FONT_TMP/d"
install -Dm644 -t /usr/share/fonts/pretendard "$FONT_TMP"/p/public/static/Pretendard-*.otf
install -Dm644 -t /usr/share/fonts/d2coding \
    "$FONT_TMP/d/D2Coding/D2Coding-Ver1.4.0-20261003.ttf" \
    "$FONT_TMP/d/D2Coding/D2CodingBold-Ver1.4.0-20261003.ttf"
mkdir -p /usr/share/licenses/pretendard /usr/share/licenses/d2coding
find "$FONT_TMP/p" -maxdepth 2 -iname 'LICENSE*' -exec cp {} /usr/share/licenses/pretendard/ \;
find "$FONT_TMP/d" -maxdepth 2 -iname '*LICENSE*' -exec cp {} /usr/share/licenses/d2coding/ \;
rm -rf "$FONT_TMP"
fc-cache -f /usr/share/fonts
fc-list : family > /tmp/fc-families.txt
grep -q 'Pretendard' /tmp/fc-families.txt
grep -q 'D2Coding' /tmp/fc-families.txt

### 3. 이름과 로고 ------------------------------------------------------
# ID 등 호환성 관련 값은 유지하고 표시 이름만 변경 (Dalbit 검증)
OSR=/usr/lib/os-release
BASE_VER=$(. "$OSR" && echo "$VERSION_ID")
sed -i -E \
    -e "s/^NAME=.*/NAME=\"${OS_NAME}\"/" \
    -e "s/^PRETTY_NAME=.*/PRETTY_NAME=\"${OS_NAME} (Fedora ${BASE_VER} 기반)\"/" \
    -e 's/^DEFAULT_HOSTNAME=.*/DEFAULT_HOSTNAME="hiyori"/' \
    -e '/^LOGO=/d' \
    "$OSR"
echo 'LOGO=hiyori' >> "$OSR"
cat "$OSR"

install -Dm644 /ctx/assets/logo/hiyori-logo.svg     /usr/share/pixmaps/hiyori-logo.svg
install -Dm644 /ctx/assets/logo/hiyori-logo.svg     /usr/share/icons/hicolor/scalable/apps/hiyori.svg
install -Dm644 /ctx/assets/logo/hiyori-symbolic.svg /usr/share/icons/hicolor/scalable/apps/hiyori-symbolic.svg
gtk-update-icon-cache -f /usr/share/icons/hicolor 2>/dev/null || true
# KDE '시스템 정보' 화면
kwriteconfig6 --file /etc/xdg/kcm-about-distrorc --group General --key LogoPath /usr/share/pixmaps/hiyori-logo.svg

### 4. 테마 6종 생성 (색 구성표, 배경화면, 전역 테마) --------------------
# 창 장식: 분위기 6종 × 밝게/어둡게 (tools/gen-decorations.py로 만든 파일)
for mood in Sky Sakura Mist Matcha Sunset Kokage; do
    for t in "Hiyori${mood}" "Hiyori${mood}Dark"; do
        for f in decoration.svg close.svg minimize.svg maximize.svg restore.svg "${t}rc" metadata.desktop; do
            test -f "/usr/share/aurorae/themes/$t/$f"
        done
    done
done
# 아이콘 테마 (tools/gen-icons.py로 만든 파일)
test -f /usr/share/icons/hiyori/index.theme
test -f /usr/share/icons/hiyori/apps/scalable/hiyori-theme.svg
test -f /usr/share/icons/hiyori/apps/scalable/hiyori-blank.svg
python3 /ctx/tools/gen-app-icons.py --install --output /usr/share/icons
python3 /ctx/tools/gen-miyabi-style.py --desktop-themes /usr/share/plasma/desktoptheme --app-data /usr/share/hiyori
# 실제 이미지에 들어간 KSvg 패널의 네 모서리를 검사합니다.
for scale in 1 1.5 2; do
    QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_SCALE_FACTOR="$scale" \
        XDG_CACHE_HOME=/tmp/hiyori-dock-check python3 /ctx/check-dock.py
done
# Exercise Qt Quick's texture path via Mesa, not just the software painter.
for scale in 1 1.25 1.5 1.75 2; do
    QT_QPA_PLATFORM=xcb QSG_RHI_BACKEND=opengl QSG_RENDER_LOOP=basic QT_SCALE_FACTOR="$scale" \
        LIBGL_ALWAYS_SOFTWARE=1 XDG_CACHE_HOME=/tmp/hiyori-dock-gl \
        xvfb-run -a -s "-screen 0 1600x2400x24 -nolisten tcp" python3 /ctx/check-dock.py
done
# 작은 크기의 폴더 아이콘은 Breeze의 선 아이콘을 그대로 씀 (파일 탐색기 왼쪽 목록이 색 폴더로 어지러워지지 않도록).
# Hiyori 테마가 같은 이름을 갖고 있으면 Breeze보다 먼저 찾히므로, 작은 크기는 Breeze 것을 복사해 둠.
for size in 16 22; do
    mkdir -p "/usr/share/icons/hiyori/places/$size"
    for f in /usr/share/icons/hiyori/places/scalable/*.svg; do
        name=$(basename "$f")
        src="/usr/share/icons/breeze/places/$size/$name"
        [ -f "$src" ] && [ ! -e "/usr/share/icons/hiyori/places/$size/$name" ] && cp -L "$src" "/usr/share/icons/hiyori/places/$size/$name"
    done
    echo "작은 폴더 아이콘 ${size}px: $(ls "/usr/share/icons/hiyori/places/$size" | wc -l)개"
done
test -f /usr/share/icons/hiyori/places/16/folder-documents.svg
for theme in hiyori hiyori-dark hiyori-mono hiyori-color-dark; do
    test -f "/usr/share/icons/$theme/apps/36/hiyori-files.svg"
    gtk-update-icon-cache -f "/usr/share/icons/$theme" 2>/dev/null || true
done
# 기본 브라우저: Fedora에 들어 있는 Firefox (2026-12-08 사용자 결정, 전에는 Chrome)
HIYORI_BROWSER=""
for d in org.mozilla.firefox.desktop firefox.desktop; do
    if [ -f "/usr/share/applications/$d" ]; then HIYORI_BROWSER=$d; break; fi
done
[ -n "$HIYORI_BROWSER" ] || { echo "Firefox 바로가기(.desktop)가 없습니다"; exit 1; }
export HIYORI_BROWSER
echo "기본 브라우저: $HIYORI_BROWSER"

# Firefox 확장: 가운데 버튼으로 잡아 끌기 스크롤 (2026-12-09)
# Fedora의 Firefox는 프로그램 폴더(browser/extensions)에 둔 확장은 서명 없이도 받아들임 (Fedora 버그 1988841).
# 그 자리의 확장이 처음부터 켜져 있도록 기본 설정을 하나 둠 (내 계정의 확장 폴더 등은 그대로 꺼진 채 시작).
FFDIR=/usr/lib64/firefox
[ -d "$FFDIR/browser" ] || { echo "Firefox 폴더가 없습니다: $FFDIR"; exit 1; }
mkdir -p "$FFDIR/browser/extensions" "$FFDIR/browser/defaults/preferences"
python3 - <<'PY'
import os, zipfile
src = "/usr/share/hiyori/firefox/grab-scroll"
dst = "/usr/lib64/firefox/browser/extensions/grab-scroll@hiyori.xpi"
with zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED) as z:
    for f in sorted(os.listdir(src)):
        z.write(os.path.join(src, f), f)
PY
cat > "$FFDIR/browser/defaults/preferences/hiyori.js" <<'PREF'
// Hiyori OS: 프로그램 폴더(APPLICATION 범위, 4)의 확장은 켜진 채로 시작
pref("extensions.autoDisableScopes", 11);
// 2026-12-09 상단 빈 공간 줄이기 (모두 기본값 — Firefox에서 바꾸면 그쪽이 우선):
// 탭을 제목 줄 자리로(창 버튼은 Firefox가 직접 그림), 세로 탭(136+ 정식 기능)으로 가로 탭 줄 없앰,
// 주소창 한 줄만 남김. 되돌리기: 탭 칸 오른쪽 클릭 → "가로 탭 켜기".
pref("browser.tabs.inTitlebar", 1);
pref("sidebar.revamp", true);
pref("sidebar.verticalTabs", true);
pref("sidebar.main.tools", "history,bookmarks");
pref("browser.toolbars.bookmarks.visibility", "newtab");
// 컴팩트 밀도: 도구 줄 여백만 줄임(Mozilla 공식 지원 대상 아님 — 깨지면 이 두 줄만 뺌)
pref("browser.compactmode.show", true);
pref("browser.uidensity", 1);
PREF

# Runtime defaults only; no mutable user profile edits or global codec restrictions.
chmod 0755 /usr/bin/hiyori-firefox-video
ln -s /run/hiyori-firefox-video/defaults.js "$FFDIR/browser/defaults/preferences/zz-hiyori-firefox-video.js"
mkdir -p /usr/lib/systemd/system/graphical.target.wants
ln -s ../hiyori-firefox-video.service /usr/lib/systemd/system/graphical.target.wants/hiyori-firefox-video.service
test -x /usr/bin/hiyori-firefox-video
test "$(readlink "$FFDIR/browser/defaults/preferences/zz-hiyori-firefox-video.js")" = /run/hiyori-firefox-video/defaults.js

bash /ctx/themes.sh

# 화면 배치 2가지 (hiyori-layout dock|topbar). 공통 부분을 앞에 붙이고 브라우저 이름을 채워 둠
for l in dock topbar; do
    mkdir -p /usr/share/hiyori/layouts
    cat /ctx/layouts/common.js "/ctx/layouts/$l.js" | sed "s/@BROWSER@/$HIYORI_BROWSER/g" > "/usr/share/hiyori/layouts/$l.js"
    if grep -q '@BROWSER@' "/usr/share/hiyori/layouts/$l.js"; then echo "브라우저 이름이 채워지지 않음: $l"; exit 1; fi
done
# 시작 메뉴의 기본 즐겨찾기에도 기본 브라우저
LAUNCHER_CFG=/usr/share/plasma/plasmoids/org.hiyori.launcher/contents/config/main.xml
sed -i "s/@BROWSER@/$HIYORI_BROWSER/g" "$LAUNCHER_CFG"
if grep -q '@BROWSER@' "$LAUNCHER_CFG"; then echo "시작 메뉴 즐겨찾기에 브라우저 이름이 채워지지 않음"; exit 1; fi
# 글자 탭의 기본 고정 앱 · 이름에도 기본 브라우저 (파일 · 콘솔 · 브라우저)
TASKS_CFG=/usr/share/plasma/plasmoids/org.hiyori.tasks/contents/config/main.xml
sed -i "s/@BROWSERID@/${HIYORI_BROWSER%.desktop}/g; s/@BROWSER@/$HIYORI_BROWSER/g" "$TASKS_CFG"
if grep -q '@BROWSER' "$TASKS_CFG"; then echo "글자 탭 설정에 브라우저 이름이 채워지지 않음"; exit 1; fi
# 독이 쓰는 위젯이 이미지에 있는지 확인
for w in org.hiyori.clock org.hiyori.control org.hiyori.tasks org.hiyori.launcher org.hiyori.deskclock org.hiyori.wordmark; do
    test -f "/usr/share/plasma/plasmoids/$w/contents/ui/main.qml"
    jq -e .KPlugin.Id "/usr/share/plasma/plasmoids/$w/metadata.json" >/dev/null
done

### 5. 데스크탑 기본값 --------------------------------------------------
DEFAULT_LNF="org.hiyori.${DEFAULT_THEME}.${DEFAULT_MODE}"
[[ -d "/usr/share/plasma/look-and-feel/${DEFAULT_LNF}" ]] || { echo "알 수 없는 기본 테마: ${DEFAULT_LNF}"; exit 1; }
DEFAULT_SCHEME=$(grep -m1 '^ColorScheme=' "/usr/share/plasma/look-and-feel/${DEFAULT_LNF}/contents/defaults" | cut -d= -f2)
DEFAULT_ICONS=$(grep -m1 '^Theme=hiyori' "/usr/share/plasma/look-and-feel/${DEFAULT_LNF}/contents/defaults" | cut -d= -f2)
DEFAULT_WALL=$(grep -m1 '^Image=' "/usr/share/plasma/look-and-feel/${DEFAULT_LNF}/contents/defaults" | cut -d= -f2)
if [[ "$DEFAULT_MODE" == dark ]]; then IMG_DIR=images_dark; else IMG_DIR=images; fi
DEFAULT_WALL_IMG="file://$(ls /usr/share/wallpapers/"$DEFAULT_WALL"/contents/"$IMG_DIR"/3840x2160.* | head -1)"

# Fedora 계열은 /etc/xdg보다 kde-profile 디렉터리를 먼저 읽는 경우가 있어 양쪽에 모두 씁니다.
KDE_DIRS=(/etc/xdg)
[[ -d /usr/share/kde-settings/kde-profile/default/xdg ]] && KDE_DIRS+=(/usr/share/kde-settings/kde-profile/default/xdg)

set_default() { # 파일 그룹 키 값
    local dir
    for dir in "${KDE_DIRS[@]}"; do
        kwriteconfig6 --file "$dir/$1" --group "$2" --key "$3" "$4"
    done
}

echo "== 기존 /etc/xdg/kdeglobals"; cat /etc/xdg/kdeglobals 2>/dev/null || echo "(없음)"
# 기반 이미지가 다른 곳에서 지정해 둔 기본 전역 테마도 함께 바꿉니다.
grep -rlE '^LookAndFeelPackage=' /usr/share/kde-settings /etc/xdg 2>/dev/null \
    | xargs -r sed -i "s|^LookAndFeelPackage=.*|LookAndFeelPackage=${DEFAULT_LNF}|" || true

set_default kdeglobals KDE     LookAndFeelPackage "$DEFAULT_LNF"
set_default kdeglobals General ColorScheme        "$DEFAULT_SCHEME"
set_default kdeglobals Icons Theme                "$DEFAULT_ICONS"
set_default plasmarc Theme name                   "hiyori-miyabi-$DEFAULT_MODE"

# 글꼴 (Qt6 형식: 이름,크기,-1,5,굵기,...)
FONT="Pretendard,${FONT_SIZE},-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
set_default kdeglobals General font                 "$FONT"
set_default kdeglobals General menuFont             "$FONT"
set_default kdeglobals General toolBarFont          "$FONT"
set_default kdeglobals General smallestReadableFont "Pretendard,$((FONT_SIZE - 2)),-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
set_default kdeglobals General fixed                "D2Coding,${FONT_SIZE},-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
set_default kdeglobals WM      activeFont           "Pretendard,${FONT_SIZE},-1,5,500,0,0,0,0,0,0,0,0,0,0,1"

# 창 버튼: 왼쪽은 비우고 오른쪽에 최소화 · 최대화 · 닫기
set_default kwinrc org.kde.kdecoration2 ButtonsOnLeft  ""
set_default kwinrc org.kde.kdecoration2 ButtonsOnRight "IAX"
# Alt+F4: 창이 있으면 닫고, 바탕화면이면 종료 창 (KWin 스크립트. 단축키 연결은 hiyori-setup이 로그인 때 한 번)
set_default kwinrc Plugins hiyori-close-or-logoutEnabled true
test -f /usr/share/kwin/scripts/hiyori-close-or-logout/contents/code/main.js
python3 -c "import json,sys; json.load(open(sys.argv[1]))" /usr/share/kwin/scripts/hiyori-close-or-logout/metadata.json

# 잠금 화면 배경 (Dalbit 검증)
kwriteconfig6 --file /etc/xdg/kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "$DEFAULT_WALL_IMG"
kwriteconfig6 --file /etc/xdg/kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key PreviewImage "$DEFAULT_WALL_IMG"
# 로그인 화면 배경 (Fedora 44 이후 = Plasma Login Manager, Dalbit 검증)
PLM_DEFAULTS=/usr/lib/plasmalogin/defaults.conf
if rpm -q plasma-login-manager >/dev/null 2>&1 || [ -d /usr/lib/plasmalogin ]; then
    mkdir -p "$(dirname "$PLM_DEFAULTS")"
    kwriteconfig6 --file "$PLM_DEFAULTS" --group Greeter --key WallpaperPlugin org.kde.image
    kwriteconfig6 --file "$PLM_DEFAULTS" --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "$DEFAULT_WALL_IMG"
    kwriteconfig6 --file "$PLM_DEFAULTS" --group Greeter --group Wallpaper --group org.kde.image --group General --key PreviewImage "$DEFAULT_WALL_IMG"
else
    echo "Plasma Login Manager 없음: 로그인 배경은 기반 이미지 기본값 유지"
fi

# 로그인 직후의 KDE 로딩 화면은 끕니다 (부팅 화면 → 로그인 → 바탕화면이 끊김 없이 이어지도록)
set_default ksplashrc KSplash Engine none
set_default ksplashrc KSplash Theme  None

# 첫 부팅 때 뜨는 KDE 초기 설정 화면(plasma-setup)은 쓰지 않습니다.
# 언어, 시간대, 계정은 설치 프로그램에서 한 번만 정하고, 설치 후에는 바로 로그인 화면이 나옵니다.
# (가상머신 시험에서 이 화면이 영어와 Fedora 배경으로 먼저 뜨는 것을 확인함)
touch /etc/plasma-setup-done
systemctl disable plasma-setup.service 2>/dev/null || true

# 첫 로그인 때 뜨는 KDE 환영 센터(KDE 마스코트 화면)도 띄우지 않습니다.
rm -f /etc/xdg/autostart/org.kde.plasma-welcome.desktop
PLASMA_VER=$(rpm -q --qf '%{VERSION}' plasma-workspace)
set_default plasma-welcomerc General LastSeenVersion "$PLASMA_VER"
set_default plasma-welcomerc General ShowUpdatePage  false

# 설치 프로그램에서 따로 고르지 않았을 때의 기본값: 한국어, 한국 시간
test -f /etc/locale.conf
ln -sf ../usr/share/zoneinfo/Asia/Seoul /etc/localtime

### 6. 기본 브라우저: Firefox (2026-12-08부터. Chrome은 그대로 설치되고 기본 앱 지정만 Firefox) ---------------
BROWSER=$HIYORI_BROWSER
MIME_FILES=(/etc/xdg/mimeapps.list)
for f in /etc/xdg/kde-mimeapps.list /usr/share/applications/mimeapps.list /usr/share/applications/kde-mimeapps.list; do
    [ -f "$f" ] && MIME_FILES+=("$f")
done
for f in "${MIME_FILES[@]}"; do
    for key in x-scheme-handler/http x-scheme-handler/https text/html application/xhtml+xml; do
        kwriteconfig6 --file "$f" --group "Default Applications" --key "$key" "$BROWSER"
    done
done
set_default kdeglobals General BrowserApplication "$BROWSER"

# 글 파일은 Hiyori 메모장으로
for f in "${MIME_FILES[@]}"; do
    for key in text/plain text/markdown text/x-log text/csv; do
        kwriteconfig6 --file "$f" --group "Default Applications" --key "$key" org.hiyori.notepad.desktop
    done
done

# 동영상과 음악은 Haruna로 (첫 로그인 때 설치됨). VLC가 함께 깔려 있어도 Haruna가 먼저 열림
HARUNA=org.kde.haruna.desktop
for f in "${MIME_FILES[@]}"; do
    for key in video/mp4 video/x-matroska video/webm video/quicktime video/x-msvideo video/mpeg video/x-flv \
               video/3gpp video/ogg audio/mpeg audio/flac audio/ogg audio/x-wav audio/mp4 audio/aac; do
        kwriteconfig6 --file "$f" --group "Default Applications" --key "$key" "$HARUNA"
    done
done

### 7. 한글 입력 (Dalbit 검증) ------------------------------------------
FCITX_DESKTOP=/usr/share/applications/org.fcitx.Fcitx5.desktop
test -f "$FCITX_DESKTOP"
test -f /etc/xdg/fcitx5/profile
# 로그인 시 KWin이 fcitx5 실행
set_default kwinrc Wayland InputMethod            "$FCITX_DESKTOP"
set_default kwinrc Wayland VirtualKeyboardEnabled true
# 오른쪽 Alt = 한/영, 오른쪽 Ctrl = 한자 (한/영 키가 Alt로 인식되는 키보드 대응)
set_default kxkbrc Layout Options         "korean:ralt_hangul,korean:rctrl_hanja"
set_default kxkbrc Layout ResetOldOptions true

### 8. Windows에서 넘어온 사용자를 위한 편의 (Dalbit 검증) ----------------
# 작업 관리자: Ctrl+Shift+Esc (원래 단축키 Win+Esc도 유지)
SYSMON_DESKTOP=/usr/share/applications/org.kde.plasma-systemmonitor.desktop
if [ -f "$SYSMON_DESKTOP" ]; then
    kwriteconfig6 --file "$SYSMON_DESKTOP" --group "Desktop Entry" --key X-KDE-Shortcuts "Meta+Esc,Ctrl+Shift+Esc"
fi

# 파일 관리자 이름: "Dolphin" → "파일 탐색기"
DOLPHIN_MO=/usr/share/locale/ko/LC_MESSAGES/dolphin.mo
if [ -f "$DOLPHIN_MO" ]; then
    msgunfmt "$DOLPHIN_MO" -o /tmp/dolphin-ko.po
    awk '
        /^msgid "Dolphin"$/ { print; hit = 1; next }
        hit && /^msgstr / { print "msgstr \"파일 탐색기\""; hit = 0; next }
        { hit = 0; print }
    ' /tmp/dolphin-ko.po > /tmp/dolphin-ko.new.po
    msgfmt /tmp/dolphin-ko.new.po -o "$DOLPHIN_MO"
else
    echo "Dolphin 한국어 번역 파일 없음: 창 제목의 앱 이름은 그대로"
fi
DOLPHIN_DESKTOP=/usr/share/applications/org.kde.dolphin.desktop
if [ -f "$DOLPHIN_DESKTOP" ]; then
    if grep -q '^Name\[ko\]=' "$DOLPHIN_DESKTOP"; then
        sed -i 's/^Name\[ko\]=.*/Name[ko]=파일 탐색기/' "$DOLPHIN_DESKTOP"
    else
        sed -i '/^\[Desktop Entry\]$/a Name[ko]=파일 탐색기' "$DOLPHIN_DESKTOP"
    fi
fi

# 장치 알림(USB · 모니터 연결)을 깔끔하게 (2026-12-07)
# - 알림 머리의 "KDED"(KDE 내부 서비스 이름) + KDE 로고 → "시스템" + Hiyori 로고
# - "…이(가) 연결되었습니다." 같은 번역문 → 제목은 "USB 연결됨", 본문은 장치 이름만
KDED_DESKTOP=/usr/share/applications/org.kde.kded6.desktop
if [ -f "$KDED_DESKTOP" ]; then
    sed -i -E '/^Name(\[[^]]*\])?=/d; s/^Icon=.*/Icon=distributor-logo/' "$KDED_DESKTOP"
    sed -i '/^\[Desktop Entry\]$/a Name=System\nName[ko]=시스템' "$KDED_DESKTOP"
    grep -E '^(Name|Icon)' "$KDED_DESKTOP"
else
    echo "org.kde.kded6.desktop 없음: 장치 알림 머리 이름은 그대로"
fi
DEVNOTIFY_MO=/usr/share/locale/ko/LC_MESSAGES/kded_devicenotifications.mo
if [ -f "$DEVNOTIFY_MO" ]; then
    msgunfmt "$DEVNOTIFY_MO" -o /tmp/devnotify-ko.po
    python3 /ctx/patch-po.py /tmp/devnotify-ko.po /tmp/devnotify-ko.new.po /ctx/devicenotifications-ko.tsv
    msgfmt /tmp/devnotify-ko.new.po -o "$DEVNOTIFY_MO"
else
    echo "장치 알림 한국어 번역 파일 없음: 문구는 그대로"
fi

# 파일 탐색기를 깔끔하게
# - 아래쪽 상태 표시줄(항목 개수)은 끔. 메뉴 → "상태 표시줄 표시"로 다시 켤 수 있음
# - 도구 모음은 아이콘만 ("나누기" 같은 글자 없이)
# - 왼쪽 목록은 첫 로그인 때 /usr/libexec/hiyori/places가 만듦 (hiyori-setup에서 실행)
# - 왼쪽 목록은 아이콘 없이 글자만: 항목마다 빈 아이콘(hiyori-blank)을 places가 넣고, 아이콘 칸은 16px로 고정.
#   KIO는 줄 높이를 아이콘 크기로만 정하므로 아이콘 칸을 1px로 줄이면 글자가 겹침(2026-11-30 캡처에서 확인)
set_default dolphinrc General ShowStatusBar Disabled
set_default dolphinrc PlacesPanel IconSize 16
# 새 창을 열 때 지난번 탭들을 되살리지 않음 ("내 컴퓨터"에서 폴더를 열면 그 폴더 하나만 보이게, 2026-12-06)
set_default dolphinrc General RememberOpenedTabs false

# Hiyori가 띄우는 보조 창들이 독에서 엉뚱한 이름 · 아이콘("창 모드 Plasma", "kioclient", "kdialog")이 아니라
# 그 창을 부른 Hiyori 앱의 이름 · 아이콘으로 보이고 그 앱과 한 묶음이 되도록, KWin 창 규칙으로 데스크톱 파일을 지정
#  - 관리 창(plasmawindowed), 파일 작업 중 KDE가 띄우는 창(같은 이름 처리 · 오류 · 고급 속성: kioclient)
#  - kdialog로 묻는 창: 테마 고르기 · 휴대폰으로 보낼 파일 · 압축 암호 (제목으로 구분)
RULES=(
    "hiyori-control;plasmawindowed;org.hiyori.control;^(Hiyori 관리|Hiyori Control)\$;Hiyori: 관리 창"
    "hiyori-kioclient;kioclient;org.hiyori.files;;Hiyori: 파일 작업 창 (KDE)"
    "hiyori-kdialog-theme;kdialog;org.hiyori.theme;^Hiyori 테마\$;Hiyori: 테마 고르기"
    "hiyori-kdialog-phone;kdialog;org.hiyori.control;^휴대폰으로 보낼 파일;Hiyori: 휴대폰으로 보내기"
    "hiyori-kdialog-extract;kdialog;org.hiyori.files;^암호가 걸린 압축 파일;Hiyori: 압축 암호"
)
for dir in "${KDE_DIRS[@]}"; do
    f="$dir/kwinrulesrc"
    ids=()
    # 칸 구분은 ";" (제목 정규식에 "|"가 들어 있음)
    for r in "${RULES[@]}"; do
        IFS=';' read -r id wmclass desktop title desc <<<"$r"
        ids+=("$id")
        kwriteconfig6 --file "$f" --group "$id" --key Description "$desc"
        kwriteconfig6 --file "$f" --group "$id" --key wmclass "$wmclass"
        kwriteconfig6 --file "$f" --group "$id" --key wmclassmatch 2      # 일부 일치
        if [ -n "$title" ]; then
            kwriteconfig6 --file "$f" --group "$id" --key title "$title"
            kwriteconfig6 --file "$f" --group "$id" --key titlematch 3    # 정규식
        fi
        kwriteconfig6 --file "$f" --group "$id" --key desktopfile "$desktop"
        kwriteconfig6 --file "$f" --group "$id" --key desktopfilerule 2   # 강제
    done
    kwriteconfig6 --file "$f" --group General --key count "${#ids[@]}"
    kwriteconfig6 --file "$f" --group General --key rules "$(IFS=,; echo "${ids[*]}")"
done
cat /etc/xdg/kwinrulesrc
for dir in "${KDE_DIRS[@]}"; do
    kwriteconfig6 --file "$dir/dolphinrc" --group MainWindow --group "Toolbar mainToolBar" --key ToolButtonStyle IconOnly
done
command -v python3 >/dev/null || { echo "python3 없음: 파일 탐색기 왼쪽 목록 설정이 동작하지 않음"; exit 1; }

# 홈의 "공개"와 "서식" 폴더는 만들지 않음 (거의 쓰지 않고 홈만 어지럽힘)
USER_DIRS=/etc/xdg/user-dirs.defaults
test -f "$USER_DIRS"
sed -i -E '/^(TEMPLATES|PUBLICSHARE)=/d' "$USER_DIRS"
cat "$USER_DIRS"

# 방화벽: Fedora 데스크톱 기본 영역(FedoraWorkstation)은 1025~65535 포트로 들어오는 연결을
# 모두 허용합니다. 카페 · 공용 Wi-Fi에서도 안전하도록 닫힌 "public" 영역을 기본으로 쓰고,
# 필요한 것만 엽니다: KDE Connect(휴대폰 연결), mDNS(프린터 · 기기 찾기), DHCPv6.
# SSH 서버는 켜져 있지 않으므로 ssh 구멍도 닫습니다.
command -v firewall-offline-cmd >/dev/null || { echo "firewall-offline-cmd 없음"; exit 1; }
firewall-offline-cmd --set-default-zone=public
for service in kdeconnect mdns dhcpv6-client; do
    if firewall-offline-cmd --get-services | tr ' ' '\n' | grep -qx "$service"; then
        firewall-offline-cmd --zone=public --add-service="$service"
    else
        echo "firewalld에 $service 서비스 정의 없음"
    fi
done
# (firewall-offline-cmd에서 --remove-service는 옛 lokkit 옵션과 겹쳐 영역용 이름을 씀)
if firewall-offline-cmd --zone=public --list-services | tr ' ' '\n' | grep -qx ssh; then
    firewall-offline-cmd --zone=public --remove-service-from-zone=ssh
fi
if firewall-offline-cmd --zone=public --list-services | tr ' ' '\n' | grep -qx ssh; then echo "ssh가 아직 열려 있음"; exit 1; fi
test "$(firewall-offline-cmd --get-default-zone)" = public
echo "방화벽 기본 영역 public: $(firewall-offline-cmd --zone=public --list-services)"

### 9. 노트북 전용: 강력 절전 모드 (데스크톱에서는 쓰이지 않음) -----------
# KDE 전원 프로필 "절전"을 고르면 hiyori-powersave가 적용되도록 연결.
# 전원 관리 구성이 예상과 다르면 건너뜁니다 (Dalbit에서는 Kinoite 기준으로 검증).
POWERSAVE_CONF=$( (ls -d /usr/lib/tuned/profiles/powersave/tuned.conf /usr/lib/tuned/powersave/tuned.conf 2>/dev/null || true) | head -1 )
PPD_CONF=/etc/tuned/ppd.conf
if [ -n "$POWERSAVE_CONF" ] && [ -f "$PPD_CONF" ] && grep -q '^power-saver=powersave$' "$PPD_CONF"; then
    TUNED_DIR=$(dirname "$(dirname "$POWERSAVE_CONF")")
    install -Dm644 /ctx/tuned/hiyori-powersave/tuned.conf "$TUNED_DIR/hiyori-powersave/tuned.conf"
    sed -i 's/^power-saver=powersave$/power-saver=hiyori-powersave/' "$PPD_CONF"
    echo "강력 절전 모드 연결: $TUNED_DIR/hiyori-powersave"
    # "가볍게" 모드 프로필 (관리 패널에서 고르면 "균형"이 이 프로필로 연결됨: /usr/libexec/hiyori/power-light)
    install -Dm644 /ctx/tuned/hiyori-light/tuned.conf "$TUNED_DIR/hiyori-light/tuned.conf"
    # 배터리용 균형 프로필이 있으면 그 위에 얹음 (화면 · USB 절전 등 배터리 설정을 그대로 물려받도록)
    [ -d "$TUNED_DIR/balanced-battery" ] && sed -i 's/^include=balanced$/include=balanced-battery/' "$TUNED_DIR/hiyori-light/tuned.conf"
    grep '^include=' "$TUNED_DIR/hiyori-light/tuned.conf"
else
    echo "전원 프로필 구성이 예상과 달라 강력 절전 모드는 건너뜀"
fi

### 9-1. 노트북 전원 기본값 (KDE 전원 관리, 데스크톱은 AC 항목만 해당) ---------------
# - 배터리가 거의 없을 때(LowBattery)는 전원 프로필을 자동으로 "절전"(위의 hiyori-powersave)으로
#   (보통 배터리 상태에서는 tuned-ppd가 "균형"을 balanced-battery로 바꿔 주므로 따로 건드리지 않음)
# - 화면 끄기: 배터리 5분 · 배터리 부족 2분 · 전원 연결 10분 (OLED 화면 잔상 예방도 겸함)
# - 자동 절전(대기 모드): 배터리 15분 · 배터리 부족 5분. 전원 연결 상태는 KDE 기본값 그대로
for dir in "${KDE_DIRS[@]}"; do
    f="$dir/powerdevilrc"
    kwriteconfig6 --file "$f" --group LowBattery --group Performance --key PowerProfile power-saver
    kwriteconfig6 --file "$f" --group Battery --group Display --key TurnOffDisplayIdleTimeoutSec 300
    kwriteconfig6 --file "$f" --group LowBattery --group Display --key TurnOffDisplayIdleTimeoutSec 120
    kwriteconfig6 --file "$f" --group AC --group Display --key TurnOffDisplayIdleTimeoutSec 600
    kwriteconfig6 --file "$f" --group Battery --group SuspendAndShutdown --key AutoSuspendIdleTimeoutSec 900
    kwriteconfig6 --file "$f" --group LowBattery --group SuspendAndShutdown --key AutoSuspendIdleTimeoutSec 300
done
# 배터리 상태에서 "균형"이 balanced-battery로 바뀌는 연결이 있는지 기록만 (없어도 빌드는 계속)
grep -A3 '^\[battery\]' /etc/tuned/ppd.conf || echo "ppd.conf에 [battery] 항목 없음: 배터리일 때도 균형 프로필 그대로"

# 파일 검색 색인(Baloo)은 파일 이름만: 문서 내용까지 읽는 색인은 처음 몇 시간 CPU · 배터리를 많이 씀
for dir in "${KDE_DIRS[@]}"; do
    kwriteconfig6 --file "$dir/baloofilerc" --group General --key "only basic indexing" true
done

### 10. 부팅 화면 (Plymouth) — 초기 부팅 파일(initramfs)도 다시 생성 (Dalbit 검증)
PLY_SRC=/ctx/plymouth
PLY_DIR=/usr/share/plymouth/themes/hiyori
mkdir -p "$PLY_DIR"
rsvg-convert -w 128 -h 128 "$PLY_SRC/mark.svg"  -o "$PLY_DIR/mark.png"
rsvg-convert -w 300 -h 48  "$PLY_SRC/title.svg" -o "$PLY_DIR/title.png"
rsvg-convert -w 4   -h 4   "$PLY_SRC/bar.svg"   -o "$PLY_DIR/bar.png"
install -m644 "$PLY_SRC/hiyori.plymouth" "$PLY_SRC/hiyori.script" "$PLY_DIR/"
plymouth-set-default-theme hiyori
plymouth-set-default-theme | grep -qx hiyori

# 커널 버전은 설치된 kernel-core 패키지에서 읽습니다. 2026-11-29 빌드에서 기반 이미지의
# /usr/lib/modules에 폴더가 두 개(7.3.4, 7.3.6) 생겨 폴더 목록만으로는 고를 수 없었습니다.
echo "/usr/lib/modules: $(ls /usr/lib/modules | tr '\n' ' ')"
KVER=$(rpm -q --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel-core | sort -V | tail -n1)
if [ "$(rpm -q kernel-core | wc -l)" != 1 ]; then
    echo "kernel-core가 여러 개 설치되어 있어 가장 새 버전을 씁니다: $KVER"
fi
[ -e "/usr/lib/modules/$KVER/vmlinuz" ] || { echo "커널 파일 없음: /usr/lib/modules/$KVER/vmlinuz"; exit 1; }
echo "initramfs 재생성: $KVER"
export DRACUT_NO_XATTR=1
dracut --no-hostonly --kver "$KVER" --reproducible --zstd --add ostree -f "/usr/lib/modules/$KVER/initramfs.img"
chmod 0600 "/usr/lib/modules/$KVER/initramfs.img"
# 새 initramfs에 Hiyori 부팅 화면이 들어갔는지 확인
lsinitrd "/usr/lib/modules/$KVER/initramfs.img" > /tmp/initrd.txt
grep -q 'usr/share/plymouth/themes/hiyori/hiyori.script' /tmp/initrd.txt
grep -q 'usr/share/plymouth/themes/hiyori/mark.png' /tmp/initrd.txt
grep -q 'plymouth/script.so' /tmp/initrd.txt || { echo "initramfs에 plymouth script 플러그인 없음"; exit 1; }

### 11. 실행 권한과 서비스 -----------------------------------------------
chmod +x /usr/bin/hiyori-files /usr/bin/hiyori-monitor /usr/bin/hiyori-notepad /usr/bin/hiyori-notes /usr/bin/hiyori-battery /usr/bin/hiyori-setup /usr/bin/hiyori-check /usr/bin/hiyori-theme \
    /usr/libexec/hiyori/grub-hide-menu /usr/libexec/hiyori/update-notify \
    /usr/libexec/hiyori/appearance /usr/libexec/hiyori/cc-status /usr/libexec/hiyori/cc-power \
    /usr/libexec/hiyori/battery-set /usr/libexec/hiyori/power-light /usr/libexec/hiyori/power-ui /usr/libexec/hiyori/login-wallpaper /usr/libexec/hiyori/places \
    /usr/libexec/hiyori/cc-stats /usr/libexec/hiyori/cc-battery /usr/libexec/hiyori/disk-prepare /usr/libexec/hiyori/cc-phone /usr/libexec/hiyori/tray-tidy /usr/libexec/hiyori/tray-tidy-once /usr/libexec/hiyori/game-overlay /usr/libexec/hiyori/cc-update /usr/libexec/hiyori/dock-computer /usr/libexec/hiyori/dock-computer-once /usr/libexec/hiyori/computer /usr/libexec/hiyori/trash-clean
python3 -c "import ast, sys; ast.parse(open(sys.argv[1]).read())" /usr/libexec/hiyori/login-screens
python3 -c "import ast, sys; ast.parse(open(sys.argv[1]).read())" /usr/libexec/hiyori/computer
python3 -c "import ast, sys; ast.parse(open(sys.argv[1]).read())" /usr/libexec/hiyori/apps-list
bash -n /usr/bin/hiyori-setup
command -v flock >/dev/null
# Hiyori 탐색기: 파이썬 문법과, QML 화면이 쓰는 Qt 모듈을 PySide6로 불러올 수 있는지
python3 -c "import ast, sys; ast.parse(open(sys.argv[1]).read())" /usr/share/hiyori/files/main.py
python3 -c "import ast, sys; ast.parse(open(sys.argv[1]).read())" /usr/share/hiyori/files/archive.py
python3 -c "import ast, sys; ast.parse(open(sys.argv[1]).read())" /usr/libexec/hiyori/trash-clean
command -v 7z >/dev/null || echo "7z 없음: 7z · rar 압축 풀기가 안 됨"
python3 -c "from PySide6 import QtCore, QtGui, QtQml, QtWidgets; print('PySide6', QtCore.qVersion())"
# "폴더에서 보기"(org.freedesktop.FileManager1)는 Hiyori 탐색기가 받음: Dolphin의 같은 이름 서비스 파일을 빼고 우리 것을 둠
# (같은 이름의 서비스 파일이 둘이면 어느 쪽이 깨어날지 정해지지 않음. 2026-12-06 가상 PC에서 Dolphin이 열린 것을 확인)
rm -f /usr/share/dbus-1/services/org.kde.dolphin.FileManager1.service
install -Dm644 /usr/share/hiyori/dbus/org.freedesktop.FileManager1.service /usr/share/dbus-1/services/org.hiyori.files.FileManager1.service
grep -l "Name=org.freedesktop.FileManager1" /usr/share/dbus-1/services/*.service
test -f /usr/share/hiyori/files/qml/Main.qml
test -f /usr/share/hiyori/monitor/qml/Monitor.qml && test -f /usr/share/hiyori/monitor/qml/MonitorSettings.qml
python3 -m py_compile /usr/share/hiyori/monitor/main.py && rm -rf /usr/share/hiyori/monitor/__pycache__
python3 -m py_compile /usr/share/hiyori/notepad/main.py /usr/share/hiyori/notes/main.py && rm -rf /usr/share/hiyori/notepad/__pycache__ /usr/share/hiyori/notes/__pycache__
test -f /usr/share/hiyori/notes/qml/Note.qml
test -x /usr/bin/hiyori-files
python3 -m py_compile /usr/libexec/hiyori/cc-battery /usr/libexec/hiyori/disk-prepare /usr/libexec/hiyori/power-ui && rm -rf /usr/libexec/hiyori/__pycache__
for f in /usr/libexec/hiyori/cc-stats /usr/libexec/hiyori/cc-phone /usr/libexec/hiyori/tray-tidy /usr/libexec/hiyori/tray-tidy-once /usr/libexec/hiyori/game-overlay /usr/libexec/hiyori/cc-update /usr/libexec/hiyori/dock-computer /usr/libexec/hiyori/dock-computer-once; do bash -n "$f"; done
# 관리자 권한 도우미의 정책 파일이 올바른 XML인지 확인
python3 -c "import xml.dom.minidom,sys; xml.dom.minidom.parse(sys.argv[1])" /usr/share/polkit-1/actions/org.hiyori.policy
# 도구들이 쓰는 명령이 이미지에 있는지 확인
for c in flatpak notify-send rpm-ostree jq sha256sum kdialog kreadconfig6 kbuildsycoca6 plasma-apply-colorscheme plasma-apply-desktoptheme plasma-apply-wallpaperimage \
         plasmawindowed busctl pkexec dbus-send konsole plasma-systemmonitor systemsettings kdeconnect-cli mangohud lsblk kscreen-doctor gdbus udisksctl sfdisk wipefs mkfs.btrfs blkid dolphin kwriteconfig6 systemd-run setsid; do
    command -v "$c" >/dev/null || { echo "필요한 명령 없음: $c"; exit 1; }
done
systemctl enable hiyori-grub-hide-menu.service    # 부팅 메뉴 숨김 (Esc/Shift로 표시)
systemctl enable hiyori-kargs.service             # 부팅 화면 옵션이 빠져 있으면 추가 (다음 부팅부터 적용)
systemctl enable hiyori-login-screens.service   # 로그인 화면도 사용자와 같은 모니터 배치로 (겹침 방지)
# 자동 업데이트: 하루 한 번 새 버전을 받아 두기만 함(stage). 적용은 다시 시작할 때. 관리 패널에 "다시 시작" 버튼이 뜸
sed -i -E 's/^#?AutomaticUpdatePolicy=.*/AutomaticUpdatePolicy=stage/' /etc/rpm-ostreed.conf
grep -qx 'AutomaticUpdatePolicy=stage' /etc/rpm-ostreed.conf || printf '[Daemon]\nAutomaticUpdatePolicy=stage\n' >> /etc/rpm-ostreed.conf
grep -qx 'AutomaticUpdatePolicy=stage' /etc/rpm-ostreed.conf
systemctl enable rpm-ostreed-automatic.timer
systemctl enable hiyori-battery-init.service     # 노트북이면 배터리 보호 모드, 아니면 아무 일도 안 함

# 서명된 OS 이미지만 받기 (빌드에 서명 키가 있을 때만 — CI가 공개 키를 이미지에 넣음)
if [ -f /etc/pki/containers/hiyori.pub ]; then
    python3 - <<'PY'
import json
path = "/etc/containers/policy.json"
policy = json.load(open(path))
policy.setdefault("transports", {}).setdefault("docker", {})["ghcr.io/sejin0523/hiyori"] = [{
    "type": "sigstoreSigned",
    "keyPath": "/etc/pki/containers/hiyori.pub",
    "signedIdentity": {"type": "matchRepository"},
}]
json.dump(policy, open(path, "w"), indent=2)
print("policy.json: ghcr.io/sejin0523/hiyori → 서명 필수")
PY
    mkdir -p /etc/containers/registries.d
    printf 'docker:\n  ghcr.io/sejin0523/hiyori:\n    use-sigstore-attachments: true\n' > /etc/containers/registries.d/hiyori.yaml
    systemctl enable hiyori-signed-switch.service
else
    echo "서명 공개 키 없음: 이 빌드는 서명 확인 설정 없이 만들어짐"
fi
systemctl enable hiyori-battery-limit.timer       # 정한 충전 한도를 다시 켤 때 · 1분마다 다시 적용
# 사용자 세션: 업데이트가 준비되면 "다시 시작하면 적용됩니다" 알림 (모든 사용자)
systemctl --global enable hiyori-update-notify.timer
systemctl --global enable hiyori-power-ui.service   # 절전 · 가볍게: 내장 화면 60Hz + 효과 줄이기
# 기본 앱(Chrome 등)은 첫 로그인 때 /etc/xdg/autostart/hiyori-setup.desktop이 설치합니다.

### 12. 정리 -------------------------------------------------------------
if (( ${#TEMP_PKGS[@]} )); then dnf5 remove -y "${TEMP_PKGS[@]}"; fi
dnf5 clean all
