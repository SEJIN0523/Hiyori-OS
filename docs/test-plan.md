# 검증 계획

## 현재 결과 — 2026-11-05

| 검사 | 상태 | 근거 / 남은 작업 |
| --- | --- | --- |
| 구성 정적 테스트 | 통과 | `./scripts/test-config.sh`: 5개 실행 |
| Bash 문법 | 통과 | 동일 스크립트에서 `scripts/*.sh`에 `bash -n` 실행 |
| ShellCheck | 미실행 | 도구 미설치로 명시적으로 건너뜀 |
| 실제 ISO 빌드 | 미완료 | `lb` 부재로 사전 점검 중단; ISO 산출물 없음 |
| BIOS 부팅 | 미실행 | 검증할 ISO 없음 |
| UEFI 부팅 | 미실행 | 검증할 ISO 없음; BIOS와 별도 판정 필요 |
| 패키지 / live-build 옵션 | 미검증 | 실제 도구와 Debian 저장소에서 확인 필요 |
| 로그인·LXQt·입력·네트워크·오디오·종료 | 미검증 | 실제 VM 세션 필요 |
| 성능·실물 장치·Secure Boot | 미검증 | 별도 측정 및 장비 테스트 필요 |

사전 점검의 오류 종료는 안전한 중단을 확인한 결과이며 ISO 빌드 성공으로 계산하지 않습니다. 아래 VM 명령은 향후 수행할 절차입니다. 실제 실행 후에만 펌웨어별 결과와 ISO 식별 정보로 이 표를 갱신합니다.

## 정적 검사

`./scripts/test-config.sh`: Bash 문법과 Python unittest 구성 불변식 검사. shellcheck가 없으면 명시적으로 건너뜁니다. 이 검사는 패키지 존재나 ISO 부팅을 검증하지 않습니다.

## ISO/VM 필수 검사 (현재 미실행)

전용 Debian VM에서 `sudo apt-get install qemu-system-x86 ovmf`를 실행합니다. ISO 경로는 실제 생성 파일로 지정합니다. 실제 호스트 디스크는 연결하지 않습니다.

```sh
qemu-system-x86_64 -m 2048 -smp 2 -boot d -cdrom /absolute/path/to/actual.iso -nic user,model=virtio-net-pci
```

위 명령은 기본 BIOS와 소프트웨어 에뮬레이션을 사용합니다. 별도 UEFI 실행은 해당 호스트의 OVMF 경로를 `dpkg -L ovmf`로 확인한 뒤 읽기 전용 CODE와 개인 VARS 사본으로 실행합니다. 예시 경로가 실제 존재하는지 먼저 확인하세요.

```sh
cp /usr/share/OVMF/OVMF_VARS_4M.fd /tmp/hiyori-OVMF_VARS.fd
qemu-system-x86_64 -m 2048 -smp 2 \
  -drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd \
  -drive if=pflash,format=raw,file=/tmp/hiyori-OVMF_VARS.fd \
  -boot d -cdrom /absolute/path/to/actual.iso -nic user,model=virtio-net-pci
```

각 펌웨어에서 독립적으로 다음을 기록합니다.

1. ISO SHA-256, QEMU/펌웨어 버전, 메모리·CPU, 부팅 시각.
2. Live 메뉴→로그인 화면→LXQt X11 세션 도달. 사용자 `id`, sudo 및 자동 로그인 정책 점검. 로그인 실패 시 실제 live-config 정책을 조사하며 임의 암호를 문서에 확정하지 않습니다.
3. PCManFM-Qt, QTerminal, Firefox 실행. `nmcli general status`, 인터넷 요청, 오디오 장치 및 전원 메뉴 확인.
4. 한글 표시, Fcitx 트레이, Ctrl+Space 전환, Qt/GTK 앱에서 한글·영문 입력 확인. 입력기 자동 시작도 점검.
5. GUI 종료 후 QEMU 종료 확인. 실패와 로그를 남깁니다.

Secure Boot, 실물 Wi-Fi/GPU, 설치기, 설치 후 업데이트는 별도 미검증입니다. 유휴 RAM/CPU는 부팅 후 5분 안정화 뒤 `free -m`, `vmstat 1 60`으로 최소 3회 측정하고 하드웨어·네트워크·경과 시간을 함께 기록합니다. 800 MiB/20초 등의 목표를 측정값으로 보고하지 않습니다.
