# Hiyori OS

Aurora(Fedora Atomic + KDE Plasma) 기반의 개인용 데스크탑 OS 이미지.
대상 기기: Ryzen 5 8600G(ASRock X600) 데스크톱, Ryzen 5 8640HS 노트북. 두 기기가 같은 이미지를 씁니다.

OS 전체가 하나의 이미지로 빌드되고, 업데이트는 이미지 단위로 교체됩니다.
업데이트 후 문제가 생기면 부팅할 때 Esc를 눌러 메뉴를 띄우고 이전 버전을 고르면 됩니다.

## 들어 있는 것

- **로고**: 日(날 일)을 둥근 사각형과 가로선 하나로 줄인 마크. 부팅 화면, 시작 버튼, 시스템 정보에 쓰입니다.
- **부팅 화면**: 검은 바탕에 마크가 떠오르고 아래에 얇은 빛이 흐릅니다.
- **화면 배치**: 화면 아래 가운데에 떠 있는 독 하나(시작 버튼, 앱, 트레이, 시계).
- **창**: 동그란 버튼이 오른쪽에 최소화 · 최대화 · 닫기 순서. 위 모서리는 10px 둥글게.
- **테마 5종 × 밝게/어둡게**: 맑은 날(기본), 벚꽃, 새벽 안개, 말차, 노을.
  설정 → 색상 및 테마 → 전역 테마에서 `Hiyori …` 항목을 고르면 바뀝니다.
- **글꼴**: Pretendard(화면), D2Coding(터미널)
- **앱**: Chrome(기본 브라우저), Firefox, Steam, VLC. 첫 부팅 때 자동 설치됩니다.
- **한글 입력**: fcitx5-hangul. 한/영 키, 오른쪽 Alt, Ctrl+Space로 전환합니다.
- **Windows식 편의**: Ctrl+Shift+Esc 작업 관리자, 파일 관리자 이름을 "파일 탐색기"로 표시.
- **그 밖에**: 야간 조명, 휴대폰 연동(KDE Connect), 메모리 압축(zram).
- **노트북에서만 동작**: 배터리 보호 모드(Lenovo), 전원 프로필 "절전"의 강력 절전 모드.
  데스크톱에서는 자동으로 건너뜁니다.

## 구성

| 경로 | 역할 |
|---|---|
| `branding.env` | OS 이름, 기본 테마, 기본 밝기, 글꼴 크기 |
| `Containerfile` | 기반 이미지 |
| `build_files/build.sh` | 설치할 패키지, 기본 설정 |
| `build_files/themes.sh` | 테마 5종의 색과 배경화면 정의. 표 한 줄이 테마 하나 |
| `build_files/layout.js` | 독 배치와 독에 고정할 앱 |
| `build_files/plymouth/` | 부팅 화면 |
| `system_files/` | 이미지의 `/`에 그대로 복사되는 파일 |
| `system_files/usr/share/hiyori/flatpaks.list` | 첫 부팅 때 자동 설치할 앱 |
| `assets/logo/` | 로고 원본 |
| `assets/legacy/` | 이전 Hiyori OS의 배경화면과 로고 |
| `tools/gen-decorations.py` | 동그란 창 버튼 장식 생성기 (`python tools/gen-decorations.py`) |
| `disk_config/iso.toml` | 설치 ISO 설정 |
| `.github/workflows/` | GitHub Actions 빌드 (이미지, ISO) |

배경화면 그림은 저장소에 넣지 않고 빌드할 때 `themes.sh`가 만듭니다.

## 빌드와 설치

1. Actions 탭에서 `Build OS image`를 수동 실행하면 이미지를 만들어
   `ghcr.io/sejin0523/hiyori:latest`에 올립니다. push로는 실행되지 않고, 그 밖에는 주 1회만 자동 실행됩니다.
2. GitHub의 Packages에서 `hiyori` 패키지 공개 범위를 **Public**으로 바꿉니다.
   (설치된 PC가 로그인 없이 업데이트를 받으려면 필요합니다.)
3. Actions 탭에서 `Build install ISO`를 수동 실행하고, 결과물 ISO를 받습니다.
4. 가상머신에서 먼저 시험한 뒤, ISO를 USB에 기록하고 부팅해 설치합니다.
   **설치 대상 디스크의 데이터는 모두 지워집니다.**

설치 후 업데이트는 자동으로 받아지며, 재부팅하면 적용됩니다.

## 저장소 규칙

- 빌드 결과물(.iso, .img 등)과 큰 파일은 올리지 않습니다. `.gitignore`에 등록되어 있습니다.
- 변경은 로컬에 모아 두었다가 하루 몇 번 이내로 push합니다.
- 배포용 이미지는 필요할 때만 Releases에 올립니다.

## 검증 상태

Hiyori OS 자체는 아직 빌드와 설치를 거치지 않았습니다.

- **dalbit-os에서 확인된 방식을 옮긴 부분**: 부팅 화면, 글꼴 설치, 한글 입력, 잠금·로그인 배경,
  ISO 설정과 ISO 워크플로, zram, 부팅 메뉴 숨김, 노트북 기능. 단, dalbit-os는 Fedora Kinoite 기반이었고
  Hiyori OS는 Aurora 기반이라 같은 결과가 나오는지는 첫 빌드에서 확인해야 합니다.
- **화면으로 확인된 적 없는 부분**: 동그란 창 버튼(dalbit-os에서도 빌드만 성공), 테마 5종, 독 배치,
  시작 버튼의 로고, 야간 조명 기본값.

첫 빌드 후 확인할 것:

- [ ] 이미지 빌드 성공
- [ ] 가상머신 설치와 부팅, 부팅 화면
- [ ] 기본 테마, 독 배치, 창 버튼, 글꼴
- [ ] Chrome 기본 브라우저, 한글 입력
- [ ] X600 실물: 그래픽 가속, 유선·무선 네트워크, 소리, 절전과 복귀
- [ ] 노트북 실물: 위 항목과 배터리 보호, 절전 프로필
