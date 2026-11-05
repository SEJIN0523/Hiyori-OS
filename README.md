# Hiyori OS 0.1 Alpha

Debian 13 (trixie) 기반 amd64 LXQt 데스크톱 배포판 프로젝트입니다. 자체 커널을 개발하는 프로젝트가 아닙니다.

현재는 **Phase 1.5 빌드 개선 및 Phase 2A UI 기초 구현** 상태입니다. 기존 Phase 0~1 커밋을 보존하며 LXQt 위에 가벼운 Hiyori 라이트·다크 테마, 패널과 로그인 화면을 구성했습니다. **실제 ISO 빌드와 BIOS/UEFI 부팅은 미완료이며 Phase 1 완료를 주장하지 않습니다.** 설치기, 자체 업데이트 앱, 게임 호환 기능은 구현하지 않습니다.

이번 범위는 [Phase 1.5 / 2A 개발지시서](Hiyori_OS_Phase_1.5_2A_개발지시서.md)에 따르며 기존 AGENTS.md와 Phase 0~1 지시서도 보존합니다.

## 검증 상태

- 통과: 기존 5개를 포함한 Python 검증 19개, Bash/POSIX 셸 문법, ShellCheck 0.10.0.
- 통과: 서명 검증된 Debian trixie 인덱스에서 필수 패키지 42개 후보와 의존성 시뮬레이션, 실제 live-build 옵션 파서와 구성 생성.
- 통과: Qt6 UI 동작 8개 테스트(init/cleanup 포함 10개), 라이트·다크 offscreen 렌더. SDDM greeter test-mode에서 테마 로드도 확인했습니다.
- 미완료: 실제 ISO 빌드, BIOS 부팅, UEFI 부팅. 생성된 ISO·크기·SHA-256 기록은 없습니다.
- 미검증: 실제 chroot 설치, PAM 인증·로그인·LXQt 전체 세션·한글 입력·네트워크·오디오·종료, 성능과 하드웨어 호환성.

검증 범위·사용한 도구·환경 제약은 [검증 기록](docs/verification-phase-1.5-2a.md)에 정리했습니다. UI mock 테스트나 구성 생성 성공은 실제 인증·부팅의 증거가 아닙니다.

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
