# Hiyori OS 0.1 Alpha

Debian 13 (trixie) 기반 amd64 LXQt 데스크톱 배포판 프로젝트입니다. 자체 커널을 개발하는 프로젝트가 아닙니다.

작업을 이어받을 때는 [프로젝트 현황](docs/PROJECT_STATUS.md)에서 최신 개발 단계, 기준 브랜치와 검증 범위를 확인하세요. [개발 이력](docs/DEVELOPMENT_LOG.md)에 단계별 변경과 기술 결정이 있습니다.

Phase 2B에서 실제 ISO를 빌드하고 QEMU BIOS와 UEFI에서 LXQt 세션을 검증했습니다. Phase 2C에서는 X600 계열 USB Live 검증을 준비하고 선택 빌드에 AMD·Realtek·Intel·MediaTek 펌웨어를 포함했습니다. Phase 2D의 데스크톱·부팅 브랜딩은 초안 PR에서 검토 중입니다.

기존 작업 범위와 검증 이력은 [Phase 1.5 / 2A 개발지시서](Hiyori_OS_Phase_1.5_2A_개발지시서.md) 및 [Phase 2B PR](https://github.com/SEJIN0523/Hiyori-OS/pull/1)에서 확인할 수 있습니다.

## 검증 상태

- Phase 2B QEMU BIOS·UEFI에서 Live 로그인, 데스크톱, 네트워크, 입력, 오디오와 전원 동작을 확인했습니다.
- X600 실물 그래픽, 네트워크, 오디오, USB와 전원 기능은 미검증입니다. [X600 USB 제작·검증 절차](docs/x600-live.md)에서 시험 결과를 기록할 수 있습니다.
- [8640HS 실물 검증 기록](docs/verification-phase-2c-8640hs.md)은 PR #3 빌드의 사용자 시험과 후속 한/영 키 재시험을 구분합니다.
- [Phase 1.5 / 2A 검증 기록](docs/verification-phase-1.5-2a.md)은 해당 단계에서 수행한 구성과 UI 검사를 보관합니다.

## 시작

독립된 Debian 13 amd64 Linux VM에서 [빌드 절차](docs/build.md)를 따릅니다. 호스트 디스크나 Windows 부팅 설정을 변경하지 않습니다.

```sh
./scripts/test-config.sh
./scripts/check-packages.sh
# root 없이 새 디렉터리에 구성 생성만 확인:
./scripts/configure-iso.sh /tmp/hiyori-config-check
# 문서의 도구 설치 후, 전용 VM 안에서만:
sudo ./scripts/build-iso.sh
```

- [구성 및 패키지 정책](docs/architecture.md)
- [실제 부팅 검증 절차](docs/test-plan.md)
- [UI 구성과 테마 선택](docs/ui.md)
- [백업·외부 보존·복원](docs/backup.md)
- [성능 비교 절차](docs/performance.md)
- [전용 앱 설계 기반](docs/apps-roadmap.md)

이 환경은 이미 격리된 체크아웃을 사용합니다. 별도 Git worktree는 필요하지 않습니다. ISO·캐시·빌드 로그·개인 인증정보는 Git에 추가하지 않습니다.
