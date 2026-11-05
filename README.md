# Hiyori OS 0.1 Alpha

Debian 13 (trixie) 기반 amd64 LXQt 데스크톱 배포판 프로젝트입니다. 자체 커널을 개발하는 프로젝트가 아닙니다.

현재는 **Phase 0~1 구성 초안**입니다. ISO 생성·부팅·성능은 미검증입니다. 패키지 의존성 및 live-build 옵션도 실제 도구로 확인해야 합니다. 설치기, 자체 업데이트 앱, 게임 호환 기능은 구현하지 않습니다.

## 검증 상태

- 통과: 구성 정적 테스트 5개와 Bash 문법 검사.
- 미실행: ShellCheck(도구 미설치).
- 미완료: 실제 ISO 빌드, BIOS 부팅, UEFI 부팅. 생성된 ISO·크기·SHA-256 기록은 없습니다.
- 미검증: 패키지 가용성·의존성, 실제 live-build 옵션, 로그인·LXQt 세션·한글 입력·네트워크·오디오·종료, 성능과 하드웨어 호환성.

현재 클라우드의 도구·권한·네트워크 제약은 [검증 기록](docs/limitations.md)에 정리했습니다. 정적 검사 통과만으로 Phase 1 완료나 부팅 가능성을 판단하지 않습니다.

## 시작

독립된 Debian 13 amd64 Linux VM에서 [빌드 절차](docs/build.md)를 따릅니다. 호스트 디스크나 Windows 부팅 설정을 변경하지 않습니다.

```sh
./scripts/test-config.sh
# 문서의 도구 설치 후, 전용 VM 안에서만:
sudo ./scripts/build-iso.sh
```

- [구성 및 패키지 정책](docs/architecture.md)
- [실제 부팅 검증 절차](docs/test-plan.md)
- [검증 기록과 현재 제약](docs/limitations.md)

이 환경은 이미 격리된 체크아웃을 사용합니다. 별도 Git worktree는 필요하지 않습니다. ISO·캐시·빌드 로그·개인 인증정보는 Git에 추가하지 않습니다.
