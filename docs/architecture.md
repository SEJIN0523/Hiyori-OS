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
| 한국어 | fonts-noto-core, fonts-noto-cjk, fcitx5-hangul, Qt/GTK 입력 프런트엔드 | Fcitx 사용자 프로필에 US/한글 등록. 기본 Live에서 오른쪽 Alt와 Ctrl+Space로 한/영 전환 |
| 브라우저 | firefox-esr | Debian 보안 유지보수 경로 |

## 보안과 라이선스

기본 빌드는 `main`을 사용합니다. 일부 Wi-Fi와 GPU에는 추가 펌웨어가 필요합니다. [X600·8640HS 선택 빌드](x600-live.md)는 Debian 공식 `non-free-firmware`에서 AMD 그래픽, Realtek, Intel 및 MediaTek 펌웨어를 명시적으로 포함합니다. Debian 패키지별 라이선스는 `/usr/share/doc/<package>/copyright`에서 확인합니다. Steam/Proton은 선택 기능이며 이번 목록에 없습니다.

Debian `live-config`는 Live 부팅 인자의 `username=hiyori`를 읽고 `user-setup`으로 임시 계정을 만듭니다. SDDM 자동 로그인은 Debian Live 구성에 맡깁니다. 로그아웃 후 수동 검증에는 Debian Live의 시험용 암호 `live`를 사용합니다. 이 계정은 Live 세션에서 관리자 권한을 얻을 수 있습니다. 설치기는 별도의 사용자 생성과 인증 정책을 구현해야 합니다.

Debian security/updates 소스와 정상 사용자 분리를 유지합니다. nftables 포함만으로 방화벽 정책이 활성화되었다고 주장하지 않습니다. 콘솔과 ISO 메타데이터, LXQt와 SDDM에 Hiyori 브랜딩을 적용합니다. 권장 패키지 자동 설치를 끈 구성에서 필요한 `dbus-user-session`, `libpam-systemd`, `polkitd`, `qt6-svg-plugins`를 직접 지정합니다. PipeWire와 WirePlumber는 systemd 사용자 버스를 사용하고, LXQt 전원 동작은 Debian logind와 Polkit 기본 정책을 따릅니다. [UI 설계](ui.md)와 [전용 앱 설계 기반](apps-roadmap.md)을 참고하세요.

## 다음 단계의 설치 요구사항

- 설치 중 사용자가 새 계정과 암호를 지정하도록 합니다. Live 계정, 시험용 암호, 자동 로그인과 Live sudo 정책은 설치 대상으로 복사하지 않습니다.
- 서명된 Debian 기본·업데이트·보안 저장소를 설정하고, 설치 및 재부팅 후 보안 업데이트 적용과 실패 복구를 검증합니다.
- 대상 디스크와 변경 계획을 기록 전에 표시하고 사용자의 확인을 받습니다. 기존 데이터 보존, 사전 백업, 복구 매체와 복원 절차를 별도 가상 디스크로 검증합니다.

[Phase 3 SSD 설치 요구사항과 가상 디스크 검증 기준](phase-3-ssd-requirements.md)을 참고하세요.

## 재현성

동일 설정의 반복 실행을 목표로 하며, 바이트 단위 ISO 재현성은 보장하지 않습니다. Debian 저장소는 갱신되므로 각 빌드에서 live-build 버전, 패키지 버전, 저장소와 ISO SHA-256을 보관해야 합니다. snapshot 고정·SOURCE_DATE_EPOCH·두 번 빌드 비교는 후속 검증 사항입니다.
