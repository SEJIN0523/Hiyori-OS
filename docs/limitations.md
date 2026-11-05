# 검증 기록 — 2026-11-05

이 파일은 Phase 0~1 당시 기록입니다. 후속 작업의 도구 확보·서명된 패키지 검증·UI 테스트 결과는 [Phase 1.5 / 2A 검증 기록](verification-phase-1.5-2a.md)을 따릅니다. 실제 ISO와 BIOS/UEFI 부팅은 여전히 미완료입니다.

## 실제 관찰

- 호스트: Debian GNU/Linux 13 (trixie), x86_64, agent UID 1000.
- 유효/허용 capability 집합이 비어 있어 mount/chroot 권한 없음. sudo, live-build, debootstrap 없음.
- `/dev/loop-control`, `/dev/kvm` 없음. 작업 공간 약 60 GiB 여유.
- `curl -I https://deb.debian.org/debian/` 및 `git ls-remote origin HEAD refs/heads/main`: proxy:8080 연결 실패.
- APT 인덱스가 없어 `apt-cache policy`로 패키지 버전/존재를 확인할 수 없음.
- 환경 서비스는 running/connected, 정책 enforced로 보고하나 실제 HTTP 프록시 요청은 실패함. 상태 보고만으로 네트워크 정상으로 판단하지 않음.

## 검증 구분

`./scripts/test-config.sh`: 구성 테스트 5개 및 Bash 문법 검사 통과. ShellCheck는 도구 부재로 건너뜀. `./scripts/preflight.sh`와 `./scripts/build-iso.sh`: 모두 `Missing tool: lb`로 종료 코드 1을 반환하고 build/artifacts 디렉터리를 만들지 않음. `git diff --check` 통과. Git ignore 규칙은 산출물·인증정보 예시 경로 7개에서 확인함. 패키지 가용성/의존성, live-build 옵션, ISO 생성, BIOS/UEFI 부팅, 로그인/한글/네트워크/종료, 성능은 **미검증**입니다. 산출 ISO나 체크섬은 없습니다.

전용 Debian VM에서 docs/build.md의 절차를 실행하고 미검증 항목을 docs/test-plan.md에 따라 확인해야 Phase 1 완료를 판정할 수 있습니다. 프록시 복구만으로 현재 컨테이너의 빌드 권한 문제가 해결되지는 않습니다.

## GitHub 반영 전 재검토 — 2026-11-05

- 기존 구현 18개 파일이 모두 존재하며 `AGENTS.md`와 개발지시서는 첨부 원본과 바이트 단위로 일치함.
- `./scripts/test-config.sh`: 5개 테스트 통과, Bash 문법 검사 통과. ShellCheck는 도구 부재로 미실행.
- `bash -n scripts/preflight.sh scripts/build-iso.sh scripts/test-config.sh`: 통과.
- 전체 추가 파일을 포함한 공백 검사에서는 원본 개발지시서의 Markdown 강제 줄바꿈용 후행 공백 3건만 보고됨. 문서 원본 보존 요구에 따라 수정하지 않음.
- 두 빌드 진입점은 `lb` 누락으로 종료 코드 1을 반환하며 산출물 디렉터리를 생성하지 않음.
- 산출물·캐시·임시 파일·인증정보 예시 경로 21개의 Git 제외 규칙을 확인함. 소스 18개 파일에 대용량 산출물이나 일반적인 개인 키/GitHub 토큰 표식이 없음을 점검함. 이 점검이 모든 종류의 비밀정보 탐지를 보장하지는 않음.
- 실제 ISO 빌드, BIOS/UEFI 부팅 및 데스크톱 기능 테스트는 이번 검토에서도 실행하지 않았음.
