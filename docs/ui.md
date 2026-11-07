# Hiyori 데스크톱 기본 설정

## 범위와 선택

기존 LXQt 2.1 + X11 + Openbox + SDDM을 유지합니다. 독립 도크·상주 테마 관리 앱·컴포지터를 추가하지 않았습니다. 앱을 새로 만드는 대신 LXQt의 패널 플러그인과 설정 도구를 사용해 프로세스 증가를 줄였습니다. 실제 RAM/CPU 절감 수치는 아직 측정하지 않았습니다.

기본은 밝은 배경, 절제된 파란 강조색과 슬레이트 계열 중립색, Pretendard, Breeze 아이콘입니다. 한글·라틴 UI에는 Debian 13 `main`의 `fonts-pretendard`를 사용하고 글꼴에 문자가 없으면 Noto Sans CJK KR과 Noto Sans를 후보로 사용합니다. Pretendard 저작권과 SIL Open Font License 1.1 원문은 ISO의 `/usr/share/doc/fonts-pretendard/copyright`에 포함됩니다. Hiyori SVG·QSS·Openbox 장식·로그인 UI의 MIT 라이선스는 `/usr/share/hiyori/LICENSE.assets`에 있습니다.

## 구성

- `/etc/skel/.config/lxqt/`에는 48px 하단 패널, 검색과 분류를 갖춘 앱 메뉴, 파일 관리자/터미널 바로가기, 그룹형 작업 목록, 네트워크 트레이, 오디오, 24시간 시계, 바탕화면 보기가 있습니다. StatusNotifier와 레거시 XEmbed를 기존 플러그인으로 지원합니다.
- `/etc/skel/.config/pcmanfm-qt/lxqt/settings.conf`: Home/Trash만 표시, 이중 클릭, 로컬 파일만 썸네일, 자동 실행 금지. Debian `gvfs`가 PCManFM-Qt의 휴지통 바로가기와 파일을 휴지통으로 이동하는 기능을 제공합니다.
- `/usr/share/lxqt/themes/hiyori-{light,dark}` 및 `/usr/share/lxqt/palettes/Hiyori-{Light,Dark}`: 패널/알림/실행기 QSS와 실제 LXQt 팔레트 형식.
- `/usr/share/themes/Hiyori-{Light,Dark}/openbox-3`에는 창 장식이 있습니다. 빌드 hook은 Debian 기본 `rc.xml`에서 새 사용자용 테마, 제목 표시줄 글꼴과 최소화 애니메이션을 설정합니다. 키보드·마우스 바인딩과 기존 사용자 파일은 보존됩니다.
- `/usr/share/backgrounds/hiyori`에는 정적 SVG 배경 두 장이 있습니다. `dawn-light.svg`는 Soft Dawn L1 (Still Ridge), `dawn-dark.svg`는 Midnight Flow D2 (Night Drape)입니다. 두 원본은 2560×1440 벡터 좌표계를 사용하며 PCManFM-Qt가 기존 배경 설정으로 표시합니다.
- `/usr/share/sddm/themes/hiyori`의 Qt6 로그인 화면은 창 높이에 맞춰 스크롤되며 키보드 포커스를 표시합니다. 인증과 재시작·종료는 기존 SDDM API에 위임하고 암호 입력란은 제출 직후 비웁니다.
- GTK3 설정은 Adwaita와 Breeze, Pretendard 11을 사용합니다. Fcitx5 후보 창은 Classic UI의 글꼴 설정을 사용합니다. XKB 한/영 키와 Fcitx5 전환키는 Phase 2C의 설정을 따릅니다.
- `live-build/config/bootloaders/splash.svg`는 BIOS ISOLINUX와 UEFI GRUB 메뉴가 공유하는 원본입니다. Debian Live Build가 각 메뉴 해상도에 맞게 PNG를 생성합니다. 로그인 화면에서 쓰는 H 마크는 `/usr/share/hiyori/brand/hiyori-mark.svg`에 있습니다. 부팅 진단을 바로 볼 수 있도록 Plymouth 없이 Debian 부팅 출력을 사용합니다.

한국어 로케일은 Live 부팅 인자로, 입력기는 im-config와 Fcitx5 설정으로 적용합니다. Debian `libpam-systemd`와 `dbus-user-session`이 LXQt 사용자 세션을 구성합니다. Qt6에서 SVG 배경과 아이콘을 읽을 수 있도록 `qt6-svg-plugins`를 포함합니다.

## 라이트·다크 선택

초기 기본값은 라이트입니다. LXQt Appearance에서 `hiyori-dark` 테마와 `Hiyori-Dark` 팔레트를 고르고, PCManFM-Qt 데스크톱 설정에서 `dawn-dark.svg`, `obconf-qt`에서 `Hiyori-Dark`를 선택합니다. GTK3는 `~/.config/gtk-3.0/settings.ini`의 `[Settings]`에 `gtk-application-prefer-dark-theme=1`을 적용한 뒤 앱을 다시 열면 다크 기본값을 사용합니다.

로그인 화면은 관리자 검토 후 테마 디렉터리의 `theme.conf.user`에 `[General]` / `ColorMode=dark`를 설정할 수 있습니다. 사용자별 데스크톱 설정과 로그인 관리자의 시스템 설정은 별개입니다. 기본 theme.conf를 덮어쓰지 않습니다.

Live-config의 배포판 기본 정책에 따라 Live 사용자 자동 로그인 여부는 달라질 수 있습니다. 로그인 테마는 로그아웃 후에도 확인하세요. Live의 임시 권한을 설치 시스템 보안으로 오해하지 마세요. 설치기는 아직 없습니다.

## 검증 한계

`./scripts/test-ui.sh`는 Qt6 Quick Test로 로그인 키보드 이동, 좁은 화면의 스크롤, 라이트·다크 팔레트와 SDDM API 호출을 확인합니다. 실제 PAM 인증·ISO 부팅 결과는 별도로 기록합니다. X11의 Qt 배율과 GTK3 글꼴 배율은 각각 확인합니다. 해상도, 배율, 실물 테스트 범위는 후보 ISO의 검증 기록을 참조하세요.
