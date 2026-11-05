# Phase 1.5 / 2A 검증 기록 — 2026-11-05

## 보존과 범위

시작 HEAD는 `b26f23d98c0a66be1e7cb234c2f175073a2077b8`이며 기존 브랜치와 두 지시 문서를 그대로 보존했습니다. 코드 변경 전에 `/workspace/exports/hiyori-baseline-b26f23d98c0a`에 bundle/소스 아카이브/패치/manifest/SHA256SUMS를 생성하고 임시 clone과 원본 바이트 비교를 확인했습니다. 후속 브랜치는 `dev/phase-1-5-2a-build-desktop`입니다. 최종 커밋 SHA와 외부 보존용 패키지는 내보내기의 manifest 및 최종 채팅에 기록합니다.

## 도구와 신뢰 경로

호스트는 Debian 13 amd64, UID 1000, 유효 capability 없음입니다. 실제 ISO 빌드에 필요한 mount/chroot/root 권한과 일부 도구가 없습니다. 권한 우회를 시도하지 않았습니다.

일반 샌드박스 실행은 proxy 연결에 실패했으나 허용된 확장 실행으로 공식 Debian HTTPS 저장소를 읽을 수 있었습니다. 작업 공간 전용 APT 설정·빈 dpkg 상태를 사용했고 trixie/main, trixie-updates/main, trixie-security/main의 InRelease/패키지 인덱스를 Debian archive keyring으로 인증했습니다. 서명·체크섬·TLS 검증을 끄지 않았고 시스템 패키지는 설치하지 않았습니다.

확인한 도구: live-build `1:20250505+deb13u1`, ShellCheck `0.10.0-1`, Qt `6.8.2`, SDDM `0.21.0+git20250502.4fe234b-2`. 실제 live-build 패키지의 변경하지 않은 스크립트를 지원되는 `LIVE_BUILD` 소스 트리 배치로 연결해 실행했습니다. 이 검사 배치의 `lb --version`은 로컬 도구 배치 Git hash를 출력하므로 패키지 버전은 서명된 메타데이터와 dpkg-deb에서 별도로 확인했습니다. 이 배치는 구성 검사 전용이며 ISO 빌드 권한을 제공하지 않습니다. 실제 VM에서는 정식 패키지를 설치해야 합니다.

LXQt panel 2.1.4의 공식 Debian 소스도 인증된 소스 인덱스로 받아 quicklaunch의 apps/desktop 배열, fancymenu의 ownIcon/icon 및 panelSize/iconSize/width-percent/reserve-space 키를 직접 확인했습니다. Debian Openbox 기본 rc.xml의 테마/애니메이션 항목도 확인했습니다. chroot hook의 실제 실행은 아직 하지 않았습니다.

## 실행 결과

| 명령 / 검사 | 실제 결과 |
| --- | --- |
| `./scripts/test-config.sh` | 기존 5개 포함 Python 19개 통과. 실제 lb 구성 생성, 비어 있지 않은 디렉터리 보호, bundle 복원, 오류 종료 코드 37 보존, ISO 누락 검사 포함 |
| Bash/POSIX 문법 및 ShellCheck | scripts/*.sh 및 chroot hook 통과, ShellCheck 0.10.0 |
| `./scripts/check-packages.sh` | 필수 패키지 42개 후보 확인, 빈 dpkg 상태에서 APT 의존성 시뮬레이션 통과 |
| `./scripts/preflight.sh --config-only` | 통과. root 및 실제 빌드 준비를 뜻하지 않음 |
| `./scripts/configure-iso.sh <빈 경로>` | 실제 lb 옵션 파서로 구성 생성. amd64/trixie, syslinux+grub-efi, security/updates, APT 검증 유지 확인 |
| `./scripts/test-ui.sh` | UI 동작 8개 + init/cleanup = 10개 통과. Qt6 offscreen/software backend |
| SDDM greeter `--test-mode --theme ...` | Main.qml을 로드해 view 생성, 3초 후 테스트 프로세스 중지. 데몬 미연결 socket 경고가 있으며 PAM/실제 로그인 검증은 아님 |
| 라이트·다크 로그인 렌더 | Qt Quick Test로 PNG 생성 후 시각 확인. mock 구성요소 렌더이며 부팅 스크린샷 아님 |
| 측정기 2샘플 smoke test | 클라우드 도구 호스트에서 실행/JSON 형식 확인. Hiyori OS 성능 자료로 사용하지 않음 |
| 실제 빌드 진입점 | 필수 도구·root 부재로 종료 코드 1. 실패 로그를 생성하며 build tree/ISO/ISO SHA-256을 만들지 않음 |

빌드 오류 코드와 ISO 누락 테스트는 테스트 전용 stub lb를 사용하며 실제 ISO 제작 시험이 아닙니다. UI 테스트는 SDDM mock을 사용하므로 실제 암호 인증과 전원 제어 성공을 뜻하지 않습니다. 개발 중 확인된 기본/테마 팔레트 색상 불일치를 수정한 뒤 재검사를 통과했습니다.

## 미완료 / 미검증

실제 ISO 빌드, chroot 패키지 설치 및 hook 실행, BIOS/UEFI 부팅, Live/PAM 로그인, 전체 LXQt 세션, 한영 입력/자동 시작, 네트워크·오디오·전원 기능, 테마 선택의 유지, 성능 비교, Secure Boot 및 실물 하드웨어는 미검증입니다. ISO 파일·크기·실측 SHA-256은 없습니다. Phase 1은 완료 상태가 아닙니다.

GitHub는 앞선 작업에서 HTTPS 인증 및 API Forbidden으로 반영하지 못했습니다. 이번에는 인증 상태의 의미 있는 변경이 없어 반복 push를 시도하지 않았습니다. 최종 bundle과 소스 아카이브는 로컬 이력 보존 및 외부 복사 경로이며 GitHub 반영을 뜻하지 않습니다.

최종 전달 묶음의 verification 디렉터리에 테스트·APT·SDDM 로그와 도구 provenance를 포함합니다. 소스 Git에는 ISO/캐시/로그/번들을 넣지 않습니다. 내려받은 묶음을 외부 저장소에 복사해야 외부 보존이 완료됩니다.
