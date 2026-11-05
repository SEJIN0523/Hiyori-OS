# Hiyori 데스크톱 기본 설정

## 범위와 선택

기존 LXQt 2.1 + X11 + Openbox + SDDM을 유지합니다. 독립 도크·상주 테마 관리 앱·컴포지터를 추가하지 않았습니다. 앱을 새로 만드는 대신 LXQt의 패널 플러그인과 설정 도구를 사용해 프로세스 증가를 줄였습니다. 실제 RAM/CPU 절감 수치는 아직 측정하지 않았습니다.

기본은 밝은 배경, 파란 강조색 `#346beb`, Noto Sans CJK KR, Breeze 아이콘입니다. 새 배경화면·QSS·Openbox 장식·로그인 UI는 직접 작성했으며 이미지 내부의 `usr/share/hiyori/LICENSE.assets`에 MIT 라이선스 적용 범위를 기록했습니다. Debian의 폰트·아이콘·패키지는 각자의 라이선스를 유지합니다.

## 구성

- `/etc/skel/.config/lxqt/`: 44px 하단 패널, 앱 메뉴·파일 관리자/터미널 바로가기·그룹형 작업 목록·네트워크 트레이·오디오·시계·바탕화면 보기. 두 트레이는 StatusNotifier와 레거시 XEmbed 지원을 위한 것으로 별도 네트워크 데몬을 띄우지 않습니다.
- `/etc/skel/.config/pcmanfm-qt/lxqt/settings.conf`: Home/Trash만 표시, 이중 클릭, 로컬 파일만 썸네일, 자동 실행 금지. 이동식 미디어 연결 기능은 유지합니다.
- `/usr/share/lxqt/themes/hiyori-{light,dark}` 및 `/usr/share/lxqt/palettes/Hiyori-{Light,Dark}`: 패널/알림/실행기 QSS와 실제 LXQt 팔레트 형식.
- `/usr/share/themes/Hiyori-{Light,Dark}/openbox-3`: 창 장식. 빌드 chroot hook이 Debian 기본 rc.xml을 새 사용자의 skel로 복사하고 테마와 최소화 애니메이션만 변경합니다. Debian 키보드·마우스 바인딩을 재작성하지 않습니다. 기존 사용자 파일은 덮어쓰지 않습니다.
- `/usr/share/backgrounds/hiyori`: 외부 참조나 스크립트 없는 작은 SVG 배경 2개.
- `/usr/share/sddm/themes/hiyori`: Qt6 로그인 UI. 인증 요청과 재시작/종료는 SDDM API에 위임합니다. PAM·sudo 정책·암호·SSH 설정은 변경하지 않습니다. 암호를 기록하지 않고 제출 직후 입력란을 비웁니다.

한국어 로케일은 기존 Live 부팅 인자로, 입력기는 기존 im-config/Fcitx5 설정으로 적용합니다. 새 입력기 자동 시작 항목을 중복 추가하지 않습니다. LXQt 정책 인증 에이전트·NetworkManager·오디오·전원 관리·보안 업데이트를 제거하지 않습니다. 권장 패키지 자동 설치를 끈 대신 libpam-systemd, dbus-x11, Wi-Fi supplicant, lxqt-sudo 등을 필수 목록에 명시했습니다.

## 라이트·다크 선택

초기 기본값은 라이트입니다. LXQt Appearance에서 테마 `hiyori-dark`와 팔레트 `Hiyori-Dark`를 선택하고, PCManFM-Qt 데스크톱 설정에서 `dawn-dark.svg`, Openbox 설정 도구 `obconf-qt`에서 `Hiyori-Dark`를 선택하는 구조입니다. 전체 구성요소를 원클릭으로 바꾸는 앱은 이번 범위에 없습니다. 실제 LXQt 세션에서 선택·저장·재로그인 유지 여부는 미검증입니다.

로그인 화면은 관리자 검토 후 테마 디렉터리의 `theme.conf.user`에 `[General]` / `ColorMode=dark`를 설정할 수 있습니다. 사용자별 데스크톱 설정과 로그인 관리자의 시스템 설정은 별개입니다. 기본 theme.conf를 덮어쓰지 않습니다.

Live-config의 배포판 기본 정책에 따라 Live 사용자 자동 로그인 여부는 달라질 수 있습니다. 로그인 테마는 로그아웃 후에도 확인하세요. Live의 임시 권한을 설치 시스템 보안으로 오해하지 마세요. 설치기는 아직 없습니다.

## 검증 한계

Qt6 Quick Test에서 UI 8개 동작 테스트와 init/cleanup을 실행하고 라이트·다크 offscreen 렌더를 확인했습니다. 실제 SDDM greeter도 test-mode로 Main.qml을 로드했습니다. 이는 mock 인증과 렌더링 검사이며 PAM 인증·실제 로그인·ISO 부팅 증거가 아닙니다. 전체 LXQt 데스크톱·다중 모니터·고해상도·접근성 보조 도구는 VM에서 추가 확인해야 합니다.
