# Phase 2C · 8640HS 실물 시험과 한/영 키 재시험

## 사용자가 확인한 PR #3 빌드

대상은 Ryzen 5 8640HS, 내장 Radeon 760M, RAM 8 GB, MediaTek MT7925를 사용하는 노트북입니다. 사용자가 [PR #3](https://github.com/SEJIN0523/Hiyori-OS/pull/3)의 `b5a0a3039b9f713008bfdd64c77dc65e91a65520` 빌드를 USB Live로 실행한 결과입니다.

| 항목 | 사용자 실물 시험 결과 |
| --- | --- |
| USB Live 부팅 | 정상 부팅 |
| 그래픽 | OpenGL 렌더러에 Radeon Graphics 표시 |
| 메모리 | BIOS에서 내장 GPU에 약 2 GB 예약, Linux에서 약 5.6 GiB 인식 |
| MT7925 Wi‑Fi와 웹 | 무선 연결, 인터넷, HTTPS 접속 정상 |
| 오디오 | 내장 스피커 정상 |
| Bluetooth | 정상 작동 보고 |
| 전원 | 절전·복귀, 재시작, 종료 정상 |
| 한글 입력 | Fcitx5에서 Hangul과 Ctrl+Space를 설정하고 `setxkbmap -option korean:ralt_hangul` 적용 후 정상 |

수정 전 X11이 노트북의 한/영 키를 `Alt_R`로 읽었습니다. 사용자는 키를 매핑한 뒤 한/영 전환과 오른쪽 Alt 기능의 중복 실행이 해결됐다고 보고했습니다. 이 기록은 사용자의 수동 확인 범위입니다. 장시간 안정성, Bluetooth의 세부 프로필, 무선 대역별 동작과 실물 Secure Boot 상태는 별도 미검증입니다.

## 수정한 ISO에서 재시험

1. 새 ISO의 SHA-256을 확인하고 [USB Live 절차](x600-live.md)를 따릅니다. Windows 저장장치를 분리한 상태에서 기본 Live 항목으로 부팅합니다.
2. QTerminal을 열어 영문을 입력하고 지웁니다. 물리 한/영 키를 한 번 눌러 `gksrmf` 위치의 키를 차례로 입력해 `한글`이 조합되는지 확인합니다. 같은 키를 한 번 더 눌러 영문으로 돌아오는지 확인합니다. Ctrl+Space로도 양방향 전환을 확인합니다.
3. Firefox 주소 표시줄이나 다른 GTK 입력 필드에서도 같은 순서로 확인합니다. 키를 한 번 눌렀을 때 한 번만 전환되는지 보고, 메뉴가 열리거나 Alt 단축키가 함께 작동하는지 기록합니다.
4. LXQt에서 로그아웃한 뒤 Live 시험 계정 `hiyori`와 암호 `live`로 다시 로그인합니다. 같은 검사를 반복한 뒤 USB로 다시 부팅해 새 Live 세션의 기본값도 확인합니다.
5. 실패하면 QTerminal에서 `setxkbmap -query`, `xmodmap -pm`, `fcitx5-remote`의 출력을 보존합니다. `xev -event keyboard`로 키 이름과 수정 키 상태를 확인할 수 있습니다. 개인 입력 대신 위 시험 문자열만 사용합니다.

## 일반 오른쪽 Alt 또는 다른 배열 사용

기본 Live 프로필은 한국어 입력용이며, QWERTY 문자 배열 위에서 오른쪽 Alt를 한/영에 배정합니다. 일반 오른쪽 Alt가 필요한 경우 Live 메뉴의 항목을 편집해 `keyboard-options=korean:ralt_hangul`만 제거합니다. 필요하면 같은 행의 `keyboard-layouts=us`를 원하는 XKB 배열로 변경합니다. UEFI GRUB에서는 `e`로 `linux` 행을 편집한 뒤 `Ctrl+X`로 부팅하고, BIOS 메뉴에서는 `Tab`으로 편집한 뒤 `Enter`를 누릅니다. Ctrl+Space로도 입력기를 전환할 수 있습니다. [Debian Live 키보드 옵션](https://manpages.debian.org/trixie/live-config-doc/live-config.7.en.html) · [Debian XKB 옵션](https://manpages.debian.org/trixie/xkb-data/xkeyboard-config.7.en.html)
