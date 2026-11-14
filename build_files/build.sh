#!/usr/bin/bash
# 이미지 빌드 중 컨테이너 안에서 실행됩니다.
set -ouex pipefail

source /ctx/branding.env

### 1. 패키지 -----------------------------------------------------------
# 한글 입력기, 한글 글꼴, 한국어 언어 팩, 배경화면 변환 도구
dnf5 install -y \
    fcitx5 fcitx5-hangul fcitx5-qt fcitx5-gtk kcm-fcitx5 \
    google-noto-sans-cjk-vf-fonts google-noto-serif-cjk-vf-fonts \
    langpacks-ko glibc-langpack-ko \
    librsvg2-tools

# 추가로 넣고 싶은 패키지는 여기에:
# dnf5 install -y htop fastfetch

### 2. 글꼴: Pretendard (SIL OFL 1.1) -----------------------------------
PRETENDARD_VERSION=1.3.9
mkdir -p /usr/share/fonts/pretendard
curl -fsSL --retry 3 \
    -o /usr/share/fonts/pretendard/PretendardVariable.ttf \
    "https://cdn.jsdelivr.net/npm/pretendard@${PRETENDARD_VERSION}/dist/public/variable/PretendardVariable.ttf"
fc-cache -f /usr/share/fonts/pretendard

### 3. OS 이름 ----------------------------------------------------------
# ID는 호환성을 위해 그대로 두고 표시 이름만 바꿉니다.
source /usr/lib/os-release
sed -i "s|^PRETTY_NAME=.*|PRETTY_NAME=\"${OS_NAME} ${VERSION_ID}\"|" /usr/lib/os-release

### 4. 테마 5종 생성 (색 구성표, 배경화면, 전역 테마) --------------------
bash /ctx/themes.sh

### 5. 데스크탑 기본값 --------------------------------------------------
DEFAULT_LNF="org.hiyori.${DEFAULT_THEME}.${DEFAULT_MODE}"
[[ -d "/usr/share/plasma/look-and-feel/${DEFAULT_LNF}" ]] || { echo "알 수 없는 기본 테마: ${DEFAULT_LNF}"; exit 1; }
DEFAULT_SCHEME=$(grep -m1 '^ColorScheme=' "/usr/share/plasma/look-and-feel/${DEFAULT_LNF}/contents/defaults" | cut -d= -f2)

# Fedora 계열은 /etc/xdg보다 kde-profile 디렉터리를 먼저 읽으므로 양쪽에 모두 씁니다.
KDE_DIRS=(/etc/xdg)
[[ -d /usr/share/kde-settings/kde-profile/default/xdg ]] && KDE_DIRS+=(/usr/share/kde-settings/kde-profile/default/xdg)

set_default() { # 파일 그룹 키 값
    local dir
    for dir in "${KDE_DIRS[@]}"; do
        kwriteconfig6 --file "$dir/$1" --group "$2" --key "$3" "$4"
    done
}

# 기반 이미지가 다른 곳에서 지정해 둔 기본 전역 테마도 함께 바꿉니다.
grep -rlE '^LookAndFeelPackage=' /usr/share/kde-settings /etc/xdg 2>/dev/null \
    | xargs -r sed -i "s|^LookAndFeelPackage=.*|LookAndFeelPackage=${DEFAULT_LNF}|" || true

set_default kdeglobals KDE     LookAndFeelPackage "$DEFAULT_LNF"
set_default kdeglobals General ColorScheme        "$DEFAULT_SCHEME"

# 글꼴
FONT="Pretendard Variable,${FONT_SIZE},-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
SMALL_FONT="Pretendard Variable,$((FONT_SIZE - 2)),-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
set_default kdeglobals General font                 "$FONT"
set_default kdeglobals General menuFont             "$FONT"
set_default kdeglobals General toolBarFont          "$FONT"
set_default kdeglobals General smallestReadableFont "$SMALL_FONT"
set_default kdeglobals WM      activeFont           "$FONT"

# 기본 브라우저
set_default kdeglobals General BrowserApplication com.google.Chrome.desktop

# 한글 입력: fcitx5를 기본 입력기로, 오른쪽 Alt를 한/영 키로
# (한/영 키가 오른쪽 Alt로 인식되는 키보드 대응)
set_default kwinrc Wayland InputMethod /usr/share/applications/org.fcitx.Fcitx5.desktop
set_default kxkbrc Layout  Options          korean:ralt_hangul
set_default kxkbrc Layout  ResetOldOptions  true

### 6. 서비스 -----------------------------------------------------------
# 첫 부팅 때 Chrome, Steam 등 앱을 설치
systemctl enable hiyori-flatpak-setup.service

### 7. 정리 -------------------------------------------------------------
dnf5 clean all
