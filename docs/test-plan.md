# 검증 계획

## 현재 결과 — Phase 1.5 / 2A, 2026-11-05

| 검사 | 상태 | 근거 / 남은 작업 |
| --- | --- | --- |
| 구성·도구·복원 테스트 | 통과 | `./scripts/test-config.sh`: 기존 5개 포함 Python 19개 실행 |
| 셸 문법 | 통과 | Bash 스크립트와 POSIX chroot hook 검사 |
| ShellCheck | 통과 | Debian 공식 0.10.0, scripts 및 chroot hook |
| Qt6 로그인 UI | 통과 | 동작 테스트 8개 + init/cleanup = 10개, Qt 6.8.2 |
| SDDM theme load | 제한적 확인 | 실제 greeter test-mode에서 Main.qml 로드, 데몬 소켓 경고; 인증 미검증 |
| 실제 ISO 빌드 | 미완료 | root/mount 권한 및 일부 빌드 도구 부재; 사전 점검 중단; ISO 없음 |
| BIOS 부팅 | 미실행 | 검증할 ISO 없음 |
| UEFI 부팅 | 미실행 | 검증할 ISO 없음; BIOS와 별도 판정 필요 |
| 패키지 후보 / 의존성 | 통과 | 서명된 trixie 인덱스, 42개 목록, 빈 dpkg 상태에서 시뮬레이션 |
| live-build 구성 생성 | 통과 | 공식 1:20250505+deb13u1 도구의 실제 옵션 파서; ISO 생성은 아님 |
| 로그인·LXQt·입력·네트워크·오디오·종료 | 미검증 | 실제 VM 세션 필요 |
| 성능·실물 장치·Secure Boot | 미검증 | 별도 측정 및 장비 테스트 필요 |

사전 점검의 오류 종료는 안전한 중단을 확인한 결과이며 ISO 빌드 성공으로 계산하지 않습니다. 아래 VM 명령은 향후 수행할 절차입니다. 실제 실행 후에만 펌웨어별 결과와 ISO 식별 정보로 이 표를 갱신합니다.

## 정적 검사

`./scripts/test-config.sh`: 셸 문법, Python unittest 구성/경로/백업 복원 검사와 ShellCheck입니다. lb가 있으면 임시 디렉터리에서 실제 구성 생성도 검사하고 없으면 명시적으로 건너뜁니다. ShellCheck가 없는 경우도 명시적으로 건너뜁니다. 실제 패키지 시뮬레이션은 별도 `./scripts/check-packages.sh`로 실행합니다. 어느 쪽도 ISO 부팅을 검증하지 않습니다.

Qt6 UI 테스트용 패키지를 설치한 호스트에서는 다음을 실행합니다. 개발 도구는 ISO 패키지 목록에 추가하지 않습니다.

```sh
sudo apt-get install --no-install-recommends qt6-declarative-dev-tools qml6-module-qttest qml6-module-qtquick-controls qml6-module-qtquick-layouts qml6-module-qtquick-window qml6-module-qtquick-templates qml6-module-qtqml-workerscript
./scripts/test-ui.sh
```

인증 mock을 사용하여 요청/실패 재시도/암호 비우기/키보드 입력/전원 권한/작은 화면 다크 모드를 확인합니다. 실제 PAM과 데몬 권한은 아래 VM 검사에서 확인합니다.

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

Phase 2A 추가 확인: 로그아웃 후 Hiyori SDDM 화면, 잘못된 암호의 오류 표시와 재시도, Tab/Enter 이동, 세션 선택을 확인합니다. Live 자동 로그인 정책 때문에 로그인 화면이 생략될 수 있습니다. 패널의 고정 아이콘·앱 메뉴·트레이·오디오·시계와 테마/팔레트/창 장식/배경 선택이 실제 세션에서 유지되는지 별도로 확인하세요. 성능 비교는 [측정 절차](performance.md)를 사용합니다.

## Phase 2B 회귀 검사

BIOS와 UEFI에서 각각 `bash scripts/check-live-login.sh auto`를 Live 사용자의 터미널에서 실행합니다. 로그아웃한 뒤 잘못된 암호가 거부되는지 확인하고 `hiyori`와 Debian Live 시험용 암호 `live`로 로그인합니다. 같은 스크립트를 `manual`로 실행해 logind에서 `sddm` 세션을 확인합니다. 이 스크립트는 소스 체크아웃이나 별도 읽기 전용 테스트 매체에서 실행할 수 있습니다.

QEMU에 HDA 가상 오디오 장치와 WAV 출력 백엔드를 붙입니다. 사용자 버스와 `pipewire`, `pipewire-pulse`, `wireplumber` 상태, `wpctl status`의 기본 싱크를 기록합니다. LXQt 볼륨을 바꾸고 `pw-play`로 같은 테스트 음원을 두 번 재생해 호스트 WAV에서 실제 신호와 크기 변화를 확인합니다.

라이트와 다크에서 시작 메뉴 SVG, 바탕화면의 홈·휴지통, PCManFM-Qt 아이콘, 패널 및 트레이를 각각 확인합니다. PCManFM-Qt로 시험 파일을 만들고 휴지통으로 이동한 뒤 같은 파일이 휴지통에서 보이는지 확인합니다. LXQt 메뉴에서 재시작해 같은 펌웨어로 다시 부팅되는지 보고, 종료를 선택해 QEMU가 끝나는지 확인합니다. Live 설치 정책과 후속 설치 요구사항은 [구성 문서](architecture.md)를 참고하세요.

Secure Boot, 실물 Wi-Fi/GPU, 설치기, 설치 후 업데이트는 별도 미검증입니다. 유휴 RAM/CPU는 부팅 후 5분 안정화 뒤 `free -m`, `vmstat 1 60`으로 최소 3회 측정하고 하드웨어·네트워크·경과 시간을 함께 기록합니다. 800 MiB/20초 등의 목표를 측정값으로 보고하지 않습니다.
