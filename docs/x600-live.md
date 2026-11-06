# Phase 2C · X600 및 8640HS USB Live 검증

대상은 Ryzen 5 8600G를 사용하는 ASRock X600과 Ryzen 5 8640HS 노트북입니다. 두 CPU는 Radeon 760M을 사용합니다. DeskMini X600과 DeskMeet X600의 공개 사양에는 RTL8125BG 2.5GbE가 있습니다. X600의 Intel AX210은 장착 여부를 확인해야 하며, 노트북도 MT7925의 PCI 장치와 Bluetooth의 USB 장치를 각각 확인합니다. [AMD 8600G](https://www.amd.com/en/products/processors/desktops/ryzen/8000-series/amd-ryzen-5-8600g.html) · [AMD 8640HS](https://www.amd.com/en/products/processors/laptop/ryzen/8000-series/amd-ryzen-5-8640hs.html) · [DeskMini X600](https://asrock.com/nettop/AMD/DeskMini%20X600%20Series/index.us.asp) · [DeskMeet X600](https://www.asrock.com/Nettop/AMD/DeskMeet%20X600%20Series/)

[PR #3 빌드의 사용자 8640HS 실물 시험 기록과 수정 ISO의 한/영 키 재시험](verification-phase-2c-8640hs.md)은 별도로 관리합니다. 아래 검증표는 시험할 ISO별로 새로 작성합니다.

## 1. 이미지 선택

| 이미지 | 언제 사용하는가 | 펌웨어 |
| --- | --- | --- |
| Phase 2B 기준 ISO | USB 인식과 UEFI 부팅 경로를 비교할 때 | `main` 기반. Radeon 760M 및 RTL8125용 비자유 펌웨어는 빠져 있으므로 화면·가속·유선 연결이 제한될 수 있음 |
| PR #2 `amd64-x600` ISO | 기존 X600 검증 결과와 비교할 때 | AMD 그래픽 및 Realtek 펌웨어 |
| Phase 2C 무선 통합 `amd64-x600` ISO | X600과 8640HS 노트북에서 같은 ISO로 시험 | AMD·Realtek 및 Intel AX210·MediaTek MT7925 펌웨어, BlueZ 포함 |

이미지는 하이브리드 ISO입니다. UEFI USB 부팅에서 `EFI/BOOT/BOOTX64.EFI`의 Debian shim이 GRUB과 서명된 Debian 커널을 로드합니다. `--x600` 프로필은 `--uefi-secure-boot enable`을 사용합니다. Secure Boot의 허용 여부는 각 PC의 Microsoft 타사 UEFI CA, `dbx` 및 SBAT 폐기 상태에 따라 달라집니다. 현재 설정으로 먼저 시험하고, 거부되면 메시지를 기록하세요. ISO는 SHA-256으로 별도 확인합니다. [Debian Secure Boot](https://wiki.debian.org/SecureBoot) · [live-build 옵션](https://manpages.debian.org/trixie/live-build/lb_config.1.en.html)

### 펌웨어 적용 범위

| 장치 또는 커널 드라이버 | Debian 13 후보 | X600 ISO |
| --- | --- | --- |
| Radeon 760M (Phoenix), `amdgpu` | `firmware-amd-graphics`. 기본 이미지의 Mesa와 커널 `amdgpu` 사용 | 포함 |
| RTL8125BG 유선, `r8169` | `firmware-realtek`. `rtl_nic/rtl8125b-*.fw` 제공 | 포함 |
| Realtek Wi‑Fi/BT, `rtw88` 또는 `rtw89` 등 | `firmware-realtek`. 칩과 커널 지원 여부를 ID와 로그로 확인 | 포함 |
| Intel AX210 Wi‑Fi/BT, `iwlwifi` 및 `btusb`/`btintel` | `firmware-iwlwifi` | 포함 |
| MediaTek MT7925 Wi‑Fi/BT, `mt7925e` 및 `btusb`/`btmtk` | `firmware-mediatek` | 포함 |
| Qualcomm Atheros, `ath10k`/`ath11k`/`ath12k` | `firmware-atheros` | 장치 확인 후 선택 |
| Broadcom, `brcmfmac` | `firmware-brcm80211`. 보드별 파일이 추가로 필요할 수 있음 | 장치 확인 후 선택 |

기존 `--x600` 빌드 명령으로 두 PC용 ISO 하나를 만듭니다. Debian 서명 검증과 `main non-free-firmware`를 유지하며, `firmware-iwlwifi`와 `firmware-mediatek`을 `live-build/profiles/x600.list.chroot`에 추가했습니다. BlueZ는 Bluetooth 검색과 페어링을 담당하고 기존 PipeWire Bluetooth 플러그인이 오디오 연결을 담당합니다. 다른 칩셋은 장치 ID와 필요한 파일을 확인한 뒤 추가할 수 있습니다. [AMD 패키지](https://packages.debian.org/trixie/firmware-amd-graphics) · [Realtek 파일 목록](https://packages.debian.org/trixie/all/firmware-realtek/filelist) · [Intel](https://packages.debian.org/trixie/firmware-iwlwifi) · [MediaTek](https://packages.debian.org/trixie/firmware-mediatek) · [BlueZ](https://packages.debian.org/trixie/bluez)

## 2. Windows에서 시험용 USB 만들기

1. 비워도 되는 USB 한 개를 준비하고 다른 외장 드라이브를 뺍니다. USB의 모델과 용량을 확인합니다. 아래 기록 작업은 **선택한 USB 전체를 덮어씁니다**.
2. 다운로드한 ISO와 `.sha256` 파일을 같은 폴더에 놓습니다. PowerShell에서 실제 ISO 이름을 넣어 실행하고, `Hash`가 `.sha256`의 첫 값과 일치하는지 확인합니다.

   ```powershell
   Get-FileHash -Algorithm SHA256 -LiteralPath '.\실제-ISO-파일명.iso'
   ```

3. Rufus에서 **장치**의 모델과 용량을 다시 확인하고, **부트 선택**에서 ISO를 고릅니다. **시작**을 누른 뒤 모드를 묻는 창에서 **DD 이미지 모드**를 선택합니다. 선택 대상이 시험 USB일 때만 마지막 경고를 승인합니다. 기록 후 Windows가 드라이브 포맷을 제안하면 **취소**하고 USB를 안전하게 꺼냅니다. [Rufus 공식 배포처](https://rufus.ie/) · [Debian USB 기록 안내](https://wiki.debian.org/DebianInstall#Creating_a_Bootable_Debian_USB_Flashdrive)

## 3. Windows 디스크를 분리하고 UEFI로 부팅

아래 `F11`·`F2` 키는 ASRock X600 기준입니다. 8640HS 노트북에서는 제조사 설명서의 일회성 UEFI 부팅 메뉴를 사용합니다. 저장장치 분리 원칙은 동일합니다.

1. Windows의 `msinfo32`에서 **BIOS 모드**와 **보안 부팅 상태**를 메모합니다. 장치 암호화나 BitLocker를 사용한다면 복구 키를 다른 안전한 기기에서 확인할 수 있게 준비합니다. 복구 키는 검증 로그에 적지 않습니다. [Microsoft 복구 키 안내](https://support.microsoft.com/en-us/windows/security/encryption/find-your-bitlocker-recovery-key)
2. X600 전원을 완전히 끄고 전원 케이블을 뺀 뒤 **Windows NVMe/SATA와 보존할 다른 내부 저장장치를 물리적으로 분리**합니다. 분리가 어렵다면 이 검증은 보류합니다. 이 단계가 Windows 디스크에 쓰기가 도달하지 않도록 하는 보호 조치입니다.
3. 모니터를 보드의 HDMI 또는 DisplayPort에, 유선 키보드와 부팅 USB를 본체 포트에 직접 연결합니다. ASRock 로고에서 `F11`로 일회성 부팅 메뉴를 열고 **`UEFI: <USB 이름>`**을 선택합니다. 설정을 확인하려면 `F2`로 들어갑니다. 처음에는 현재 Secure Boot 설정을 유지하고, 부팅 우선순위·CSM·TPM·저장장치 모드·키를 그대로 둡니다. [ASRock 부팅 키](https://oc.asrock.com/support/faq.asp?id=181) · [X600M-STX UEFI 설명서](https://download.asrock.com/Manual/X600M-STX.pdf) · [X600-ITX UEFI 설명서](https://download.asrock.com/Manual/X600-ITX.pdf)
4. **Live system (amd64)**를 선택합니다. 바탕화면에서 아래 명령을 실행해 `/run/live/medium`의 원본이 시험 USB이고, Windows나 다른 내부 디스크가 보이지 않으며, `/proc/swaps`에는 제목 줄만 있는지 확인합니다. 예상 외 저장장치가 보이면 파일 관리자에서 열지 말고 Live를 종료합니다. [Debian Live 부팅 옵션](https://manpages.debian.org/trixie/live-boot-doc/live-boot.7.en.html)

   ```sh
   findmnt --mountpoint /run/live/medium
   lsblk -e 7 -o NAME,TYPE,TRAN,RM,RO,SIZE,FSTYPE,MOUNTPOINTS
   cat /proc/swaps
   ```

## 4. 실물 검증표

각 칸에 `통과`, `실패`, `미검증`, `장치 없음` 중 하나를 남깁니다. ISO 파일명과 SHA-256, X600 모델·UEFI 버전, Secure Boot 상태, 모니터·연결 포트, USB 모델·포트, RAM 용량, Wi‑Fi/BT ID를 함께 적습니다.

| 항목 | 조작과 통과 기준 | X600 실물 | 8640HS 실물 |
| --- | --- | --- | --- |
| UEFI·Secure Boot | `F11`의 UEFI USB로 기본 Live 진입. 진단에서 `Boot mode: UEFI`, Secure Boot를 켠 시험이면 `SecureBoot: 1` 및 `SetupMode: 0` 기록 | 미검증 | 미검증 |
| 그래픽·가속 | HDMI와 DP를 각각 단독으로 연결해 정상 해상도·주사율 확인. `lspci -nnk`에 `amdgpu`, `glxinfo -B`에 Radeon 계열 하드웨어 렌더러와 가속 표시. `llvmpipe` 또는 `nomodeset` 사용 시 가속은 미통과 | 미검증 | 미검증 |
| 유선 네트워크 | RJ‑45 연결 후 IP 자동 할당 및 Firefox에서 `https://www.debian.org/` 표시. 링크 속도와 `r8169` 사용을 기록. 2.5Gbps 판정에는 상대 장비와 케이블도 해당 속도를 지원해야 함 | 미검증 | 미검증 |
| Wi‑Fi·Bluetooth | 유선 케이블을 빼고 Wi‑Fi 단독 HTTPS와 재연결 확인. 장치 ID, 주파수, Bluetooth 검색과 페어링, 절전 후 재연결을 별도로 기록 | 미검증 | 미검증 |
| 오디오 | LXQt 볼륨에서 아날로그 이어폰과 HDMI/DP 모니터 출력을 각각 선택. 소리·볼륨·음소거 확인. 마이크가 있으면 입력 레벨 확인. 출력 기기별 결과 기록 | 미검증 | 미검증 |
| USB | 부팅 USB는 계속 꽂아 둡니다. 별도 키보드·마우스와 여분의 USB 장치로 전후면 Type‑A 및 Type‑C 포트를 시험. `lsusb -t`에서 연결과 속도 확인. 읽기 시험은 여분 USB의 알려진 파일만 사용 | 미검증 | 미검증 |
| 전원 | 로그를 먼저 보존. LXQt에서 절전 후 복귀해 화면·네트워크·오디오 재확인. 재시작은 USB Live 재진입, 종료는 화면과 본체 전원이 꺼지는지 확인 | 미검증 | 미검증 |
| 노트북 배터리 | LXQt에서 AC 연결·분리와 배터리 잔량 표시 확인. 절전 전후 Wi‑Fi와 Bluetooth를 각각 재확인 | 해당 없음 | 미검증 |
| Windows 디스크 격리·복귀 | Live 동안 내부 디스크 부재와 스왑 미사용 확인. USB 제거 및 원래 설정 복원 뒤 디스크를 다시 연결해 Windows Boot Manager로 진입 | 미검증 | 미검증 |

오디오 출력 시험에는 제공된 `test-tone.wav`를 별도 USB에서 Live 홈으로 복사한 뒤 QTerminal에서 `pw-play "$HOME/test-tone.wav"`로 재생합니다. 준비한 다른 로컬 음원도 사용할 수 있습니다. 작은 볼륨에서 시작하고 앱 단위 볼륨과 장치 음소거를 확인합니다. 포트·절전·무선 비교는 한 번에 한 가지 조건을 바꿉니다.

### AX210과 MT7925 확인

1. `lspci -nnk`에서 무선 PCI ID와 사용 중인 드라이버를 확인하고 `lsusb`에서 Bluetooth USB ID를 확인합니다. AX210은 `iwlwifi`, MT7925 PCIe는 `mt7925e`를 확인합니다. `nmcli -t -f DEVICE,TYPE,STATE device status`에서 무선 인터페이스를 찾습니다. [Intel AX210](https://www.intel.com/content/www/us/en/products/sku/204836/intel-wifi-6e-ax210-gig/specifications.html) · [Linux MediaTek 드라이버](https://wireless.docs.kernel.org/en/latest/en/users/drivers/mediatek.html)
2. 트레이에서 본인 공유기에 연결합니다. 공유기와 지역 설정에서 제공하는 2.4·5·6 GHz를 각각 시험하고 `iw dev <인터페이스> link | grep -E 'freq:|signal:|bitrate:'`로 대역과 링크 정보를 기록합니다. MT7925의 Wi‑Fi 7은 지원 공유기에서 EHT 링크 여부를 따로 기록합니다. 링크 비트레이트와 실제 전송 속도는 별도 값입니다.
3. `bluetoothctl`에서 `list`, `power on`, `agent on`, `default-agent`, `scan on`으로 컨트롤러와 소유한 시험 장치를 확인합니다. 해당 장치만 `pair <장치 주소>`로 페어링한 뒤 `scan off`를 실행합니다. Bluetooth 헤드셋은 LXQt 출력 선택과 실제 재생을 확인합니다. 절전 후 같은 무선 연결과 페어링 장치가 돌아오는지 확인합니다. 공유할 로그에서는 MAC 주소, 장치 이름, 시리얼, SSID를 가립니다.

## 5. 진단과 성능 수집

Phase 2C에서는 진단 스크립트가 이미지에 포함됩니다. Phase 2B에서는 별도로 제공된 `collect-live-hardware.sh`와 `measure-idle.py`를 **별도 USB**로 가져와 Live 홈에 복사한 뒤 아래 첫 줄을 `qa="$HOME"`으로 바꿉니다. Phase 2B에 진단 명령이 빠져 있으면 보고서에 `Unavailable`이 표시됩니다. 스크립트는 Live 세션에서 장치·드라이버·상태를 읽어 표준 출력으로 내보냅니다.

```sh
qa=/usr/local/lib/hiyori-live-qa
mkdir -p /tmp/hiyori-x600
bash "$qa/collect-live-hardware.sh" > /tmp/hiyori-x600/hardware.txt
# 일반 사용자에게 커널 로그가 보이지 않거나 로그가 비어 있을 때만 실행
sudo journalctl -b -k --no-pager \
  --grep='amdgpu|r8169|iwlwifi|mt7925|mt76|Bluetooth|btusb|firmware|snd_hda|xhci|PM: suspend|ACPI.*(Error|Warning)' \
  > /tmp/hiyori-x600/kernel.txt
```

1. 부팅 시간은 전원 버튼 → 바탕화면과, Live 메뉴 선택 → 바탕화면을 각각 스톱워치로 잽니다. 같은 포트와 USB에서 전원을 완전히 끈 상태로 세 번 측정합니다. `systemd-analyze time`은 커널·서비스 진단에 따로 사용합니다.
2. 앱을 닫은 뒤 아래 측정을 시작하고 QTerminal을 최소화합니다. 파일은 Live RAM에 생성됩니다. 같은 해상도, 연결 상태와 전원 조건을 유지합니다. RAM은 `MemTotal − MemAvailable`, CPU는 `/proc/stat`의 구간 차이이며 I/O 대기는 유휴에 포함합니다.

   ```sh
   sleep 300
   for n in 1 2 3; do
     python3 "$qa/measure-idle.py" --label "x600-run-$n" --samples 60 --interval 1 \
       > "/tmp/hiyori-x600/idle-$n.json"
   done
   ```

3. 결과는 전원을 끄기 전에 **별도 검증용 USB**에 복사합니다. 재시작과 절전 전후 로그는 이름을 달리 저장합니다. 공유 전에는 커널 로그에 남을 수 있는 장치 식별자, MAC, 네트워크 이름 등의 개인 정보를 확인합니다.

## 6. 실패할 때와 Windows 복귀

| 증상 | 순서대로 할 일 |
| --- | --- |
| F11에 UEFI USB가 없음 | ISO SHA-256과 Rufus DD 기록을 확인. 허브를 빼고 후면 포트에서 재시도. 필요한 경우에만 `F2`의 `Boot → Fast Boot`를 확인하고, 변경 전 원래 값을 메모 |
| `Security Violation` 또는 shim/SBAT 오류 | 메시지와 UEFI 버전을 기록하고 2C 이미지로 비교. 키 초기화나 등록을 시도하지 않음. Secure Boot를 끈 비교는 내부 디스크가 분리되어 있고 BitLocker 복구 키와 원래 설정을 확인한 경우에 한해 `Security → Secure Boot`에서 일시적으로 선택. 시험 후 원래 값 복원 |
| GRUB 이후 화면이 검음 | HDMI/DP 케이블을 한 개만 연결. `Ctrl+Alt+F3`로 콘솔 전환 시도. 재부팅 후 `Live system (amd64 fail-safe mode)` 또는 GRUB에서 `e`로 `linux` 행에 `nomodeset`을 한 번 추가하고 `Ctrl+X`로 진단 부팅. 이 부팅은 GPU 가속 결과와 분리 |
| 링크나 Wi‑Fi가 없음 | `lspci -nnk`, `lsusb`, `rfkill`, 커널 로그에서 드라이버·장치 ID·누락된 파일을 확인. Wi‑Fi는 가능하면 유선 연결로 분리 진단 |
| 절전 복귀·종료가 멈춤 | 시간과 증상을 기록. 화면만 꺼졌는지 유선 키보드나 콘솔로 먼저 확인. 응답이 완전히 멈춘 Live에서만 마지막 수단으로 전원 버튼을 길게 눌러 끔 |

Live를 종료한 뒤 전원이 꺼지면 USB를 뺍니다. UEFI에서 변경한 값이 있다면 먼저 원래 값으로 돌립니다. 전원 케이블을 뺀 상태에서 Windows 디스크를 다시 연결하고 `F11`의 **Windows Boot Manager**로 부팅합니다. BitLocker 화면이 나오면 원래 Secure Boot 값과 USB 제거를 먼저 확인하고, 필요 시 본인의 복구 키를 사용합니다. Windows Boot Manager가 계속 보이지 않으면 원래 설정과 장치 연결부터 확인하고 작업을 멈춥니다. [Microsoft BitLocker 복구 화면 안내](https://learn.microsoft.com/en-us/windows/security/operating-system-security/data-protection/bitlocker/bitlocker-preboot-recovery-screen) · [커널 `nomodeset` 설명](https://docs.kernel.org/admin-guide/kernel-parameters.html)
