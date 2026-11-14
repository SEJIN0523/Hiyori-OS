# Hiyori OS

Aurora(Fedora Atomic + KDE Plasma) 기반의 개인용 데스크탑 OS 이미지.
대상 시스템: Ryzen 5 8600G / ASRock X600.

OS 전체가 하나의 이미지로 빌드되고, 업데이트는 이미지 단위로 교체됩니다.
업데이트 후 문제가 생기면 부팅 메뉴에서 이전 버전을 고르면 됩니다.

## 들어 있는 것

- **화면 배치**: 화면 아래 가운데에 떠 있는 독 하나(앱, 트레이, 시계). 창 버튼은 오른쪽.
- **테마 5종 × 밝게/어둡게**: 맑은 날(기본), 벚꽃, 새벽 안개, 말차, 노을.
  설정 → 색상 및 테마 → 전역 테마에서 `Hiyori …` 항목을 고르면 바뀝니다.
- **글꼴**: Pretendard
- **앱**: Chrome(기본 브라우저), Firefox, Steam, VLC. 첫 부팅 때 자동 설치됩니다.
- **한글 입력**: fcitx5-hangul. 한/영 키, 오른쪽 Alt, Ctrl+Space로 전환합니다.

## 구성

| 경로 | 역할 |
|---|---|
| `branding.env` | OS 이름, 기본 테마, 기본 밝기, 글꼴 크기 |
| `Containerfile` | 기반 이미지 |
| `build_files/build.sh` | 설치할 패키지, 기본 설정 |
| `build_files/themes.sh` | 테마 5종의 색과 배경화면 정의. 표 한 줄이 테마 하나 |
| `build_files/layout.js` | 독 배치와 독에 고정할 앱 |
| `system_files/` | 이미지의 `/`에 그대로 복사되는 파일 |
| `system_files/usr/share/hiyori/flatpaks.list` | 첫 부팅 때 자동 설치할 앱 |
| `assets/legacy/` | 이전 Hiyori OS의 배경화면과 로고 |
| `disk_config/iso.toml` | 설치 ISO 설정 |
| `.github/workflows/` | GitHub Actions 빌드 (이미지, ISO) |

배경화면 그림은 저장소에 넣지 않고 빌드할 때 `themes.sh`가 만듭니다.

## 빌드와 설치

1. Actions 탭에서 `Build OS image`를 수동 실행하면 이미지를 만들어
   `ghcr.io/sejin0523/hiyori`에 올립니다. push로는 실행되지 않고, 그 밖에는 주 1회만 자동 실행됩니다.
2. GitHub의 Packages에서 `hiyori` 패키지 공개 범위를 **Public**으로 바꿉니다.
   (설치된 PC가 로그인 없이 업데이트를 받으려면 필요합니다.)
3. Actions 탭에서 `Build install ISO`를 수동 실행하고, 결과물 `install.iso`를 받습니다.
4. 가상머신에서 먼저 시험한 뒤, ISO를 USB에 기록하고 부팅해 설치합니다.
   **설치 대상 디스크의 데이터는 모두 지워집니다.**

설치 후 업데이트는 자동으로 받아지며, 재부팅하면 적용됩니다.

## 저장소 규칙

- 빌드 결과물(.iso, .img 등)과 큰 파일은 올리지 않습니다. `.gitignore`에 등록되어 있습니다.
- 변경은 로컬에 모아 두었다가 하루 몇 번 이내로 push합니다.
- 배포용 이미지는 필요할 때만 Releases에 올립니다.

## 검증 상태

이 구성은 아직 빌드와 실물 설치를 거치지 않았습니다. 첫 빌드 후 아래를 확인하고 이 절을 갱신합니다.

- [ ] 이미지 빌드 성공
- [ ] 가상머신 설치와 부팅
- [ ] 기본 테마, 독 배치, 글꼴 적용
- [ ] Chrome 기본 브라우저, 한글 입력
- [ ] X600 실물: 그래픽 가속, 유선·무선 네트워크, 소리, 절전과 복귀
