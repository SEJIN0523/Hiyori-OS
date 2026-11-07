# Hiyori OS 프로젝트 현황

기준일은 2026-11-07 (한국 시간)입니다. 원격 구현 기준은 [PR #5](https://github.com/SEJIN0523/Hiyori-OS/pull/5)의 `d2adbe2718d78abe1be4ed8cce09dd9c3d39c56e`입니다. 현재 개발 단계는 **Phase 2D-3 디자인 검토**입니다.

Hiyori OS 0.1 Alpha는 Debian 13 (trixie) amd64 기반의 Live 배포판입니다. 기존 LXQt·Openbox·SDDM을 사용합니다. 먼저 이 문서에서 기준 브랜치와 검증 범위를 확인하고, 기술 결정의 배경은 [개발 이력](DEVELOPMENT_LOG.md), 작업 규칙은 [AGENTS.md](../AGENTS.md)에서 확인합니다.

## GitHub 브랜치와 PR

아래는 GitHub에서 조회한 원격 스냅샷입니다. 새 작업을 시작할 때 GitHub에서 PR 상태와 최신 커밋을 다시 확인합니다. **기본 브랜치 `main`은 초기 커밋이며, 개발 내용은 아래 브랜치에 있습니다.** PR #1~5는 모두 열려 있고 병합 기록이 없습니다. PR #5는 초안입니다.

| 원격 브랜치 | 확인한 HEAD | 내용과 의존 관계 |
| --- | --- | --- |
| `main` | `59462b5` | GitHub 기본 브랜치 |
| `dev/phase-0-1-live-iso-scaffold` | `b26f23d` | Debian Live 구성의 초기 골격 |
| `dev/phase-1-5-2a-build-desktop` | `a4e4a52` | Live 빌드 검증과 초기 LXQt 테마 |
| `fix/phase-2b-system-stabilization` | `f55f97e` | [PR #1](https://github.com/SEJIN0523/Hiyori-OS/pull/1) · 2A 위에 쌓인 Live 안정화 |
| `feat/phase-2c-x600-live` | `971b240` | [PR #2](https://github.com/SEJIN0523/Hiyori-OS/pull/2) · #1 위에 쌓인 X600 프로필 |
| `dev/phase-2c-wireless-firmware` | `0a7b51f` | [PR #3](https://github.com/SEJIN0523/Hiyori-OS/pull/3) · #2 위에 쌓인 무선 펌웨어 |
| `fix/phase-2c-korean-key` | `f0cf1b7` | [PR #4](https://github.com/SEJIN0523/Hiyori-OS/pull/4) · #3 위에 쌓인 한/영 키 수정 |
| `feat/phase-2d-desktop-polish` | `d2adbe2` | [초안 PR #5](https://github.com/SEJIN0523/Hiyori-OS/pull/5) · #4 위에 쌓인 데스크톱과 부팅 브랜딩 |

이 인수인계 문서는 PR #5를 베이스로 한 별도 문서 브랜치 `docs/project-continuity`에서 관리합니다. 구현 변경의 시작점은 작업 범위에 해당하는 원격 PR입니다. 로컬 작업 브랜치를 기준으로 삼을 때는 원격에서 가져올 수 있는지 먼저 확인합니다. [문서 PR #6](https://github.com/SEJIN0523/Hiyori-OS/pull/6)

## 구현과 검증

**구현**은 지정 커밋에 코드가 있음을 뜻합니다. **VM 통과**는 해당 빌드·조건에서 동작을 관측했음을 뜻합니다. **사용자 실물 확인**은 사용자가 보고한 대상과 범위에만 적용합니다. **미검증**은 실행 증거가 없으며, **계획**은 요구사항 단계입니다.

| 범위 | 구현·검증 상태 | 근거와 범위 |
| --- | --- | --- |
| Phase 2B Live 안정화 | 원격 구현 · BIOS/UEFI VM 통과 | Live 자동 로그인, 잘못된 암호 거부와 수동 재로그인, QTerminal·PCManFM-Qt·휴지통, Firefox ESR HTTPS, 한/영 입력, 가상 HDA 오디오와 볼륨, SVG·트레이, LXQt 재시작·종료를 확인했습니다. Debian Live 시험 계정 정책입니다. [PR #1](https://github.com/SEJIN0523/Hiyori-OS/pull/1) |
| Phase 2C X600 | 원격 구현 · BIOS 및 Secure Boot UEFI VM 통과 | 선택 빌드 `--x600`에 AMD·Realtek 펌웨어와 진단 도구를 넣었습니다. 읽기 전용 가상 USB에서 LXQt 진입을 확인했습니다. OVMF에서 `SecureBoot=1`, `SetupMode=0`을 확인했습니다. X600 실물 결과는 미검증입니다. [PR #2](https://github.com/SEJIN0523/Hiyori-OS/pull/2) · [실물 시험 절차](x600-live.md) |
| Phase 2C 무선 통합 | 원격 구현 · BIOS/UEFI 회귀와 Secure Boot VM 통과 | X600 프로필에 Intel AX210과 MediaTek MT7925용 Debian 펌웨어, BlueZ, `iw`를 추가했습니다. 모듈·펌웨어 존재와 가상 네트워크를 확인했습니다. 가상 시험으로 실제 AX210·MT7925 연결을 판정하지 않습니다. [PR #3](https://github.com/SEJIN0523/Hiyori-OS/pull/3) |
| 8640HS 노트북 | PR #3 빌드의 사용자 실물 확인 | `b5a0a30`의 USB Live 부팅, Radeon Graphics OpenGL 렌더러, 약 5.6 GiB RAM, MT7925 Wi-Fi와 HTTPS, 내장 스피커, 절전·복귀 및 재시작·종료를 사용자가 확인했습니다. Bluetooth 정상 동작이 보고됐습니다. 한글 입력은 수동 설정 후 동작했습니다. 장시간 시험, 세부 Bluetooth 프로필, 실물 Secure Boot는 미검증입니다. [실물 기록](verification-phase-2c-8640hs.md) |
| Phase 2C 한/영 키 | 원격 구현 · BIOS/UEFI VM 통과 | `30b8dad`에서 Live XKB 오른쪽 Alt를 Hangul로 매핑하고 Fcitx5의 Ctrl+Space를 유지했습니다. Qt·GTK의 전환, 중복 Alt 동작 방지, 재로그인 유지 및 별도 키보드 옵션 시험을 확인했습니다. 수정 ISO에서의 8640HS 물리 키는 재시험이 필요합니다. [PR #4](https://github.com/SEJIN0523/Hiyori-OS/pull/4) |
| Phase 2D UI·부팅 브랜딩 | 원격 구현 · 초안 PR | `ea7201f` 후보의 Pretendard, 패널·Fancy Menu, SDDM, ISOLINUX·GRUB 브랜드와 기본 Live 기능을 VM에서 회귀 시험했습니다. `d2adbe2` 빌드에는 승인한 D2 Midnight Flow와 L1 Soft Dawn 배경을 적용했습니다. 최신 빌드에서는 BIOS·Secure Boot UEFI 부팅, 배경 표시, 패키지와 부팅 파일 대조를 수행했습니다. [초안 PR #5](https://github.com/SEJIN0523/Hiyori-OS/pull/5) |
| Phase 3 SSD 설치형 | 계획 | 계정 생성, 영구 저장, 디스크 선택·보호, 보안 업데이트와 복구의 착수 조건을 작성했습니다. 첫 검증 대상은 전용 가상 SSD입니다. [Phase 3 요구사항](phase-3-ssd-requirements.md) |

### Phase 2D-3 로컬 디자인과 Picom

- **디자인 검토.** Hiyori Midnight(다크)와 Hiyori Blossom(라이트)의 정제 시안을 별도 Live VM에서 확인했습니다. 두 테마에서 1920×1080과 1366×768 기본 배율로 데스크톱, Fancy Menu, PCManFM-Qt, 설정, SDDM을 검토했습니다. Pretendard 11pt, 44px 패널과 22px 아이콘, 저대비 정적 배경, 얇은 Openbox 프레임, 정제한 핵심 아이콘이 시안의 기준입니다. 2D-3 전체 시안은 로컬 산출물이며 원격 PR #5의 D2/L1 배경 적용 빌드와 구분합니다. 설정 앱의 별도 6px 컨트롤 스타일 적용과 실물 화면은 미검증입니다.
- **첫 Picom 시험.** 로컬 `test/phase-2d3-picom-rounding`의 `43e801a`에 수동 실행 설정과 측정 스크립트가 있습니다. Debian 13 공식 Picom 12.5-1, XRender, 7px로 일반 창과 대화상자에 적용했습니다. 창 불투명도 100%, 블러·페이드·그림자 끔, 패널·바탕화면·전체화면 제외가 시험 기준입니다. 1920×1080 Blossom의 실제 LXQt에서 파일 관리자·설정·터미널 모서리와 전체화면 제외, Picom 중지·설정 실패 뒤의 데스크톱 동작을 확인했습니다.
- **첫 Picom 성능.** QEMU TCG의 2 vCPU·RAM 2 GiB·2D virtio-vga에서 끔→켬 순으로 비교한 통합 유휴 RAM 중앙값은 559.07→565.77 MiB, 평균 CPU 사용률은 0.182→0.207%, 파일 관리자 표시 관측 중앙값은 1,140.5→1,273.5 ms였습니다. 끔·켬을 각각 두 번 반복한 유휴 측정에는 Xorg 메모리의 세션 내 변화가 있었고, 창 표시 시간에는 입력 전달·캡처가 포함됩니다. 게스트 렌더러는 `llvmpipe`였으며 GPU 사용률과 Radeon 760M 실물 호환성은 미검증입니다.
- **후속 창 표면 시험.** 사용자가 7px 모서리가 잘린 것처럼 보인다고 보고했습니다. 실제 Midnight·Blossom LXQt에서 7·9·10px, Openbox 1px 경계, Qt 표면과 같은 제목 표시줄·구분선, 얕은 그림자를 비교했습니다. Midnight는 표면 `#1b212e`와 활성 경계 `#343d50`, Blossom은 `#f8f6f4`와 `#e4dfe4`를 사용했습니다. 그림자 반경은 5px, 오프셋은 −5/−3px, 불투명도는 각각 0.25/0.17입니다. 창은 불투명하며 일반 창과 대화상자에만 적용했습니다.
- **후속 시험 수치.** 기존 XRender 7px와 새 프레임·그림자를 적용한 10px의 창 이동·크기 변경 구간 평균 게스트 CPU는 Midnight 23.68→29.75%, Blossom 28.61→35.31%였습니다. 각 테마·설정의 단일 구간이며 그림자와 반경 비용을 분리하지 않았습니다. 두 테마의 실물 GPU 부하는 미검증입니다. 이 시안과 시험 설정은 로컬 검토 상태이며 배포 범위는 검토 후 결정합니다.
- **후속 검증 결과.** XRender 9·10px는 두 테마의 1920×1080 실제 LXQt 화면에서 파일 관리자 이동·크기 변경·닫기 뒤 배경을 정상 복원했습니다. 파일 관리자 모서리에 검은 픽셀이 없었고 QTerminal 전체화면의 모서리는 Picom을 끈 상태와 같았습니다. 얕은 그림자의 밝기 변화는 미미했습니다. GLX는 같은 2D virtio-vga·`llvmpipe`에서 두 테마 모두 검은 화면과 이전 프레임 잔류를 보였습니다. 부분 갱신을 끈 비교에서도 재현됐고 Picom을 끄면 정상 화면이 돌아왔습니다. GLX 성능 비교와 Radeon 760M 실물 검증은 남아 있습니다.

## 배포용 시험 이미지의 기준

최신 확인 이미지의 빌드 커밋은 `d2adbe2718d78abe1be4ed8cce09dd9c3d39c56e`입니다. 파일은 `hiyori-os-0.1-alpha-amd64-x600-run.ZBS2rdKz.iso`, 931,135,488바이트, SHA-256은 `c5ef0683b9673b714cbab1cb298105bbd9138c7bdd3d93a0293885a90e3fcacf`입니다. [PR #5 빌드 기록](https://github.com/SEJIN0523/Hiyori-OS/pull/5)

기존 ISO와 화면·로그는 작업 환경 산출물에 보관됐습니다. GitHub에는 소스와 PR의 검증 요약이 있으며 확인 시점에 릴리스 자산은 없었습니다. 원본 ISO가 필요하면 보관 위치를 소유자에게 확인합니다. 재빌드는 [빌드 절차](build.md)에 따라 전용 Debian 13 amd64 VM에서 `sudo ./scripts/build-iso.sh --x600`을 사용하고, 새 결과의 실제 커밋·패키지 목록·체크섬을 따로 기록합니다. 원본 이미지의 해시 일치를 가정하지 않습니다.

## 미해결 문제와 다음 순서

1. **디자인 결정.** 2D-3 시안과 창 외곽 시험을 검토한 뒤 배포 반영 범위를 결정합니다. PR #5 후보에서 보고된 알림 카드 외곽 검은 테두리와 1366×768 Qt 150% Fancy Menu 하단 잘림은 원격 수정·회귀 증거가 필요합니다. 2D-3 기본 배율 시안만으로 두 이슈를 닫지 않습니다.
2. **실물 회귀.** X600의 USB UEFI·Secure Boot, Radeon 760M 가속, RTL8125·AX210, 오디오, USB·전원을 확인합니다. 8640HS는 한/영 키 수정 이후 빌드의 키 입력 및 장치별 회귀가 필요합니다. Picom은 GPU 부하·찢어짐·절전 복귀·다중 모니터를 별도 실물 시험으로 남깁니다. [X600 시험표](x600-live.md) · [8640HS 재시험](verification-phase-2c-8640hs.md)
3. **Phase 3 설계.** 전용 가상 SSD 두 개에서 안전한 장치 식별·선택, 취소와 실패 경로를 먼저 검증합니다. 그다음 설치 계정, 영구 저장, 공식 보안 업데이트, 복구를 검증합니다. 실물 SSD 기록에는 사용자 별도 승인이 필요합니다. [착수 조건](phase-3-ssd-requirements.md)

기존 자료에서 남은 공백은 로컬 2D-3 원본 에셋·스크린샷·Picom 원자료의 장기 접근 위치, 후속 ISO의 실물 시험 증거, 설치기 선택과 가상 SSD 검증 결과입니다. VM의 WHPX 재시작 일시 정지와 가상 오디오 RTKit 경고는 각각 PR #1·#5와 PR #1·#3·#4의 해당 시험 기록에서 추적합니다.

## 문서 찾아보기

- 환경과 명령은 [빌드](build.md), [구성](architecture.md), [테스트 계획](test-plan.md), [성능](performance.md)을 참고합니다.
- 디자인·실물·복구 절차는 [UI](ui.md), [X600 USB Live](x600-live.md), [8640HS 검증](verification-phase-2c-8640hs.md), [백업](backup.md)을 참고합니다.
- 초기 환경의 제약은 [Phase 0~1 기록](limitations.md)과 [Phase 1.5/2A 검증](verification-phase-1.5-2a.md)에 보존합니다. 현재 판정은 위 표와 해당 빌드의 근거를 따릅니다.
