# Hiyori OS 개발 이력

주요 변경과 결정의 근거를 시간순으로 남깁니다. 현재 상태와 다음 작업은 [PROJECT_STATUS.md](PROJECT_STATUS.md)를 따릅니다. 아래의 시험은 명시한 소스, 이미지, 환경에 해당합니다.

## Phase 0–1 · Debian Live 기반

- `b26f23d`에서 Debian 13 amd64, LXQt·Openbox·SDDM 및 Debian Live Build 구성을 만들었습니다. 검증된 배포판 구성요소를 사용하고, 빌드 환경과 개발 호스트의 저장장치를 분리하기로 했습니다.
- 초기 환경은 마운트 권한과 빌드 도구가 없어 구성 검사까지만 수행했습니다. [환경 제약 기록](limitations.md) · [초기 개발지시서](../Hiyori_OS_개발지시서.md)

## Phase 1.5–2A · 빌드 준비와 LXQt 바탕화면

- `a4e4a52`에 구성 검사, 공식 Debian 패키지 검증과 초기 경량 테마를 반영했습니다. [구성·UI 시험](verification-phase-1.5-2a.md) · [개발지시서](../Hiyori_OS_Phase_1.5_2A_개발지시서.md)
- Debian 13.7 QEMU에서 실제 ISO 빌드와 BIOS·UEFI 부팅을 확인했습니다. 원본 ISO의 Live 계정 생성 실패는 `user-setup`을 추가한 보완본으로 원인을 좁혔습니다. 이 보완본의 SHA-256은 `95ecd47c9f507c9ed0d2e6a64da4f26f3965b95f5ce5065d06f29a4ba3431e36`입니다.

## Phase 2B · Live 시스템 안정화

- [PR #1](https://github.com/SEJIN0523/Hiyori-OS/pull/1)의 `f5453dc`는 `user-setup`, systemd 사용자 D-Bus, Qt SVG 플러그인, `polkitd`를 반영했습니다. `f55f97e`는 GVfs로 PCManFM-Qt 휴지통을 복구했습니다.
- Live 사용자 정책은 Debian Live에 한정했습니다. PipeWire·WirePlumber는 사용자 세션을, LXQt 전원 동작은 logind·polkit 권한을 사용합니다. BIOS·UEFI VM에서 SDDM 인증 실패·복구, 입력, 파일·네트워크, 가상 HDA 440 Hz와 볼륨, GUI 재시작·종료를 시험했습니다.
- ISO는 800,063,488바이트이며 SHA-256은 `4d8a3981d1906fba20755b7c7548689112c4d527da6a3ad5cd1c6d1648c0bcf8`입니다. 성능 기준은 PR의 QEMU TCG 수치이며 설치 SSD 수치와 분리합니다.

## Phase 2C · X600과 무선 장치

- [PR #2](https://github.com/SEJIN0523/Hiyori-OS/pull/2)에서 `--x600` 선택 프로필을 도입했습니다. 기본 Debian `main` 패키지 구성과 별도로 공식 `non-free-firmware`의 AMD·Realtek 지원을 포함합니다. Debian 서명 shim·GRUB·커널을 유지하고 읽기 전용 USB 진단과 검증을 문서화했습니다.
- X600 ISO는 `9fbb57b`에서 빌드했으며 PR 최종 HEAD는 진단·사용 문서를 포함한 `971b240`입니다. 852,492,288바이트, SHA-256 `595e33b859d36784e6ed97630c402e7a9af1065d535f9dedf67f67e0a9791480`입니다. SeaBIOS 및 Secure Boot OVMF의 가상 USB 결과를 기록했습니다.
- [PR #3](https://github.com/SEJIN0523/Hiyori-OS/pull/3)의 `b5a0a30`에 `firmware-iwlwifi`, `firmware-mediatek`, BlueZ와 `iw`를 추가했습니다. X600과 8640HS에 같은 선택 ISO를 사용하고 기존 AMD·Realtek 지원을 유지했습니다. ISO는 923,795,456바이트, SHA-256 `18cfebaa38214511a54a2b73a5304e5854775996f9b12ee401343207a52f2e1a`이며, `0a7b51f`는 실물 시험 절차를 보완했습니다.

## Phase 2C · 8640HS 사용자 시험과 한/영 키

- 사용자는 `b5a0a30`의 8640HS 노트북 Live 부팅, Radeon Graphics 렌더러, MT7925 네트워크·HTTPS, 내장 스피커, Bluetooth 동작, 절전·복귀·종료를 확인했습니다. 한/영 키의 `Alt_R` 충돌은 XKB 옵션을 수동 적용해 해결했습니다. [사용자 시험 기록](verification-phase-2c-8640hs.md)
- [PR #4](https://github.com/SEJIN0523/Hiyori-OS/pull/4)의 `30b8dad`에서 `keyboard-options=korean:ralt_hangul`을 Live 기본값으로 설정했습니다. Fcitx5의 Hangul·Ctrl+Space를 유지했고, 일반 Alt가 필요한 배열은 Live 부팅 옵션으로 선택할 수 있습니다. VM에서 Qt·GTK 한/영 입력, 키 이벤트, 재로그인을 확인했습니다. 수정 후 물리 키는 재검증 대상입니다.
- `30b8dad` 빌드는 923,795,456바이트, SHA-256 `562e614cd4d77d6191c639def22463a405ceb109711f682377007b11dfc69037`입니다. `f0cf1b7`은 실물 기록과 [Phase 3 요구사항](phase-3-ssd-requirements.md)을 보존했습니다.

## Phase 2D · 데스크톱과 부팅 브랜딩

- [초안 PR #5](https://github.com/SEJIN0523/Hiyori-OS/pull/5)의 `ea7201f`에 공식 Debian Pretendard, 패널과 Fancy Menu 정리, ISOLINUX·GRUB·SDDM 브랜딩을 추가했습니다. 기존 로그인과 부팅 경로를 재사용했습니다. BIOS·UEFI 가상 회귀와 화면·글자 배율 결과를 PR에 기록했습니다.
- 사용자가 승인한 다크 D2 Midnight Flow와 기본 라이트 L1 Soft Dawn을 `d2adbe2`에 반영했습니다. 동일한 패키지 명세와 부팅 파일을 대조했고, 새 빌드의 가상 BIOS 및 Secure Boot UEFI에서 배경 표시를 확인했습니다. 최신 이미지 식별자는 [현황의 빌드 기록](PROJECT_STATUS.md#배포용-시험-이미지의-기준)을 따릅니다.

## Phase 2D-2·2D-3 · 로컬 디자인 검토

- Midnight와 Blossom을 공식 테마의 디자인 방향으로 정했습니다. 2D-3에서는 저대비 정적 배경, 단순한 선 아이콘, 좁아진 패널, 하나의 표면처럼 정리한 시작 메뉴와 얇은 창 프레임을 시험했습니다. 1366×768과 1920×1080 기본 배율의 실제 LXQt·SDDM 시안을 로컬에서 확인했습니다.
- 첫 Picom 실험은 로컬 커밋 `43e801a`에서 선택 실행으로 분리했습니다. Debian 13 Picom 12.5-1의 XRender로 7px 창 외곽을 적용했고, Blossom QEMU에서 전체화면과 패널·바탕화면 제외 및 설정 오류 뒤의 복구를 확인했습니다. 유휴·표시 시간 측정과 범위는 [현황](PROJECT_STATUS.md#phase-2d-3-로컬-디자인과-picom)에 있습니다.
- 7px가 잘린 인상이라는 검토 의견을 받고 9·10px, 1px 외곽선, Openbox 제목 표시줄과 구분선의 색, 얕은 그림자를 두 테마에서 비교했습니다. 앱 창과 바탕화면이 일부 X11 창 유형을 공유할 수 있어, 후속 시험 규칙에서 패널과 바탕화면을 명시적으로 제외했습니다. 디자인 원본과 Picom 시험 설정은 GitHub에 반영된 Phase 2D 배경 승인 빌드와 별개입니다. [비교 조건과 측정](PROJECT_STATUS.md#phase-2d-3-로컬-디자인과-picom)
- XRender의 마스크가 Openbox의 기존 1px 경계도 함께 자르므로 모서리의 벡터 외곽선을 별도로 그리기 어렵습니다. QEMU 소프트웨어 렌더링에서 GLX의 검은 화면과 프레임 잔류를 확인해 XRender를 검토 경로로 유지했습니다. [Picom 12.5 XRender 소스](https://raw.githubusercontent.com/yshui/picom/v12.5/src/backend/xrender/xrender.c)

## 2026-11-07 · 인수인계 규칙 정리

- GitHub API에서 브랜치와 PR #1~5를 확인해 [현황](PROJECT_STATUS.md)에 기준 커밋, PR 의존 관계, 검증 범위와 다음 작업을 기록했습니다.
- 기존 개발지시서와 단계별 시험 기록을 이력 근거로 보존합니다. 현재 판정은 현황 문서를, 변경 이유는 이 문서를 갱신하는 규칙을 정했습니다. 갱신 항목은 [AGENTS.md](../AGENTS.md)에 있습니다.
