# 구성과 선택 근거

## 목표 및 상태

Debian 13/trixie amd64, Debian 기본 Linux 커널, LXQt 2.1 + X11을 대상으로 합니다. Phase 1.5에서 공식 서명 검증된 APT 인덱스와 빈 dpkg 상태로 필수 42개 패키지의 후보 및 의존성 시뮬레이션을 확인했습니다. LXQt session 2.1.1과 panel 2.1.4를 확인했으며 lxqt-core 33.2는 메타패키지 버전입니다. [후보 버전](package-candidates.tsv)은 관찰 기록이고 버전 잠금이나 실제 chroot 설치 증거가 아닙니다.

| 영역 | 후보 | 이유 / 대안 |
| --- | --- | --- |
| Live | live-build, live-boot, live-config | Debian 공식 Live 도구; 자체 부트 체인 제외 |
| 데스크톱 | lxqt-core, openbox, sddm, xserver-xorg | 작은 LXQt X11 구성; Wayland는 후속 단계 |
| 파일/터미널 | pcmanfm-qt, qterminal | Qt 환경 통합 |
| 네트워크 | network-manager, nm-tray | GUI 연결; 실제 무선 장비 검증 필요 |
| 오디오/전원 | pipewire-audio, wireplumber, pavucontrol-qt, lxqt-powermanagement | Debian 구성 활용 |
| 한국어 | fonts-noto-core, fonts-noto-cjk, fcitx5-hangul, Qt/GTK 입력 프런트엔드 | 한영 전환; Fcitx 사용자 프로필에 US/한글 등록 |
| 브라우저 | firefox-esr | Debian 보안 유지보수 경로 |

## 보안과 라이선스

`main`만 사용합니다. Debian 패키지별 `/usr/share/doc/<package>/copyright`가 라이선스 근거이며, 전체를 하나의 라이선스로 취급하지 않습니다. 별도 독점 자산은 추가하지 않습니다. `non-free-firmware`는 기본 구성에서 제외하므로 일부 Wi-Fi/GPU는 작동하지 않을 수 있습니다. 필요하면 후속 검토에서 패키지·라이선스·배포 조건을 별도로 기록합니다. Steam/Proton은 선택 기능이며 이번 목록에 없습니다.

live-config가 만드는 임시 Live 사용자 및 Debian 기본 Live 인증 정책을 사용합니다. 별도 고정 암호·SSH 서버·설치 후 자동 로그인 설정은 추가하지 않습니다. Live 매체는 물리 접근자가 관리자 권한을 얻을 수 있는 신뢰 경계이며 설치 시스템의 보안 모델이 아닙니다. 실제 사용자, sudo, SDDM 세션 정책은 VM에서 확인해야 합니다. 설치기는 포함하지 않습니다.

Debian security/updates 소스와 정상 사용자 분리는 유지합니다. nftables 포함만으로 방화벽 정책이 활성화되었다고 주장하지 않습니다. 콘솔·ISO 메타데이터에 더해 LXQt/SDDM 시각적 브랜딩을 적용하며 `/etc/os-release`의 Debian 식별자는 덮어쓰지 않습니다. recommends를 명시적으로 끄는 대신 dbus-x11·libpam-systemd·lxqt-sudo·wpasupplicant 등 세션 필수 요소를 목록에 직접 추가했습니다. 컴포지터나 자체 도크·새 상주 서비스는 추가하지 않았습니다. [UI 설계](ui.md)와 [전용 앱 설계 기반](apps-roadmap.md)을 참고하세요.

## 재현성

동일 설정의 반복 실행을 목표로 하며, 바이트 단위 ISO 재현성은 보장하지 않습니다. Debian 저장소는 갱신되므로 각 빌드에서 live-build 버전, 패키지 버전, 저장소와 ISO SHA-256을 보관해야 합니다. snapshot 고정·SOURCE_DATE_EPOCH·두 번 빌드 비교는 후속 검증 사항입니다.
