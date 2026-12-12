# Hiyori OS

Fedora Kinoite(KDE Plasma) 기반의 개인용 데스크탑 OS 이미지. Universal Blue의 `kinoite-main` 위에 만듭니다.
대상 기기: Ryzen 7 8700G · Ryzen 5 8600G(ASRock X600) 데스크톱, Ryzen 5 8640HS 노트북. 두 기기가 같은 이미지를 씁니다.

OS 전체가 하나의 이미지로 빌드되고, 업데이트는 이미지 단위로 교체됩니다.
업데이트 후 문제가 생기면 부팅할 때 Esc를 눌러 메뉴를 띄우고 이전 버전을 고르면 됩니다.

## 들어 있는 것

- **로고**: 日(날 일)을 둥근 사각형과 가로선 하나로 줄인 마크. 부팅 화면, 시작 버튼, 시스템 정보에 쓰입니다.
- **부팅 화면**: 어두운 남색 바탕 중앙에 日 마크와 이름이 표시됩니다.
- **화면 배치**: 아래 가운데의 독(기본) 또는 맥처럼 위쪽에 글자로 된 얇은 막대 한 줄(日 로고 · 글자 탭 · 와이파이 · 소리 · 배터리 알약 · 관리 · 날짜와 시간). 글자 탭에는 파일 · 콘솔 · 브라우저가 고정되어 있고, 오른쪽 버튼으로 고정 / 고정 풀기 · 이름 바꾸기(예: Steam → "게임"). Hiyori 관리 → 모양 → "위쪽 막대" · "바탕화면 시계" 스위치, 또는 `hiyori-layout topbar|dock`, `hiyori-layout deskclock on|off`.
- **시작 메뉴**: Hiyori 관리와 같은 모양. 검색(한글 초성 가능), 즐겨찾기 · 모든 앱, 잠금 · 잠자기 · 다시 시작 · 끄기.
- **창**: Hiyori 탐색기와 메모장의 창 머리에 최소화 · 최대화 · 닫기 버튼이 있습니다. 마우스를 올리거나 키보드로 포커스를 옮기면 기호가 나타납니다. 일반 앱의 기본 창 장식은 Breeze입니다.
- **Miyabi 아이콘**: 22종의 A Form 실루엣. 자동 모드에서 다크는 흰색, 라이트는 앱별 색으로 표시됩니다. Hiyori 관리 → 모양에서 자동·단색·컬러를 선택할 수 있습니다.
- **투명 효과**: Hiyori 관리 → 모양에서 전환합니다. 지원되는 Plasma 패널·팝업에서 합성기 흐림을 사용합니다. 탐색기의 목록과 메모장 편집기는 불투명합니다.
- **시계**: 시간과 날짜가 같은 크기로 오른쪽 정렬.
- **테마 6종 × 밝게/어둡게**: 맑은 날(기본), 벚꽃, 새벽 안개, 말차, 노을, 코카게.
- **글꼴**: Pretendard(화면), D2Coding(터미널)
- **화면 흐름**: 부팅 화면 → 로그인 → 바탕화면. 중간의 KDE 로딩 화면은 껐습니다.
- **앱**: Firefox(기본 브라우저, 처음부터 들어 있음), Chrome, 동영상 보기(Haruna), Steam, 그림 보기(Gwenview), 문서 보기(Okular), 압축 관리(Ark).
  Firefox 말고는 첫 로그인 때 알림과 함께 자동 설치됩니다.
- **화면 배치**: 아래 가운데의 독(기본) 또는 맥처럼 위쪽에 글자로 된 얇은 막대 한 줄. Hiyori 관리 → 모양 → "위쪽 막대" 스위치, 또는 `hiyori-layout topbar` / `hiyori-layout dock`.
- **Chrome 한글 입력**: 한글이 입력되도록 필요한 Chrome 실행 옵션을 자동으로 넣습니다.
- **업데이트 알림**: 새 버전이 준비되면 "다시 시작하면 적용됩니다" 알림이 한 번 뜹니다.
- **점검 도구**: 터미널에서 `hiyori-check`를 실행하면 그래픽 가속, 메모리, 전원 상태를 한 화면에 보여 줍니다.
- **한글 입력**: fcitx5-hangul. 한/영 키, 오른쪽 Alt, Ctrl+Space로 전환합니다.
- **Windows식 편의**: Ctrl+Shift+Esc 작업 관리자, 파일 관리자 이름을 "파일 탐색기"로 표시.
- **깔끔한 파일 탐색기**: 왼쪽 목록은 홈과 사용자 폴더, 휴지통, 이동식 장치만. 홈에 공개·서식 폴더를 만들지 않고, 도구 모음은 아이콘만.
- **Hiyori 관리**: 독의 트레이 옆 버튼을 누르면 열리는 패널. 분위기 6종, 밝게/어둡게, 전원 모드,
  업데이트 상태와 다시 시작, 이전 버전으로 되돌리기, 시스템 점검을 한곳에서 합니다.
  노트북에서는 배터리 보호 스위치도 나옵니다.
- **테마 전환**: Hiyori 관리 패널이나 시작 메뉴의 "Hiyori 테마", "밝게/어둡게"에서 바꿉니다.
  배경화면, 잠금 화면, 로그인 화면이 함께 바뀝니다. 터미널에서는 `hiyori-theme sakura dark`처럼 씁니다.- **그 밖에**: 휴대폰 연동(KDE Connect), 메모리 압축(zram). 야간 조명은 설정에서 켤 수 있습니다.
- **노트북에서만 동작**: 배터리 보호 모드(Lenovo), 전원 프로필 "절전"의 강력 절전 모드.
  데스크톱에서는 자동으로 건너뜁니다.

## 구성

| 경로 | 역할 |
|---|---|
| `branding.env` | OS 이름, 기본 테마, 기본 밝기, 글꼴 크기 |
| `Containerfile` | 기반 이미지 |
| `build_files/build.sh` | 설치할 패키지, 기본 설정 |
| `build_files/themes.sh` | 테마 6종의 색과 배경화면 정의. 표 한 줄이 테마 하나 |
| `build_files/layouts/` | 화면 배치(독 · 위쪽 막대)와 독에 고정할 앱 |
| `build_files/plymouth/` | 부팅 화면 |
| `system_files/` | 이미지의 `/`에 그대로 복사되는 파일 |
| `system_files/usr/share/hiyori/flatpaks.list` | 첫 로그인 때 자동 설치할 앱 |
| `assets/logo/` | 로고 원본 |
| `assets/miyabi/` | 승인된 아이콘 도형과 디자인 값 |
| `assets/legacy/` | 이전 Hiyori OS의 배경화면과 로고 |
| `tools/gen-decorations.py` | 창 장식 생성기 (`python -X utf8 tools/gen-decorations.py`) |
| `tools/gen-icons.py` | 아이콘 테마 생성기 (dalbit-os의 선 그림을 가져와 다시 그림) |
| `tools/gen-app-icons.py`, `tools/gen-miyabi-style.py` | 앱 아이콘과 Plasma 스타일 생성기 |
| `tools/check-miyabi.py` | 아이콘, 상속, 마스크, 불투명 대체와 재현성 검사 |
| `tools/vm-shots.py` | 가상머신 화면 캡처 스크립트 (VM screenshot test 워크플로가 사용) |
| `disk_config/iso.toml` | 설치 ISO 설정 |
| `disk_config/vm-test.toml` | 화면 확인용 가상머신 디스크 설정 |
| `.github/workflows/` | GitHub Actions: 이미지 빌드, 설치 ISO 빌드, 가상머신 화면 캡처 |
| `docs/` | 프로젝트 현황과 개발 이력 |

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

## 지금 어디까지 왔나

이미지 빌드, 가상머신 화면 캡처, 설치 ISO 빌드에 이어 2026-11-30 데스크톱(8700G · X600)에 처음 설치했습니다.

- 무엇이 확인됐고 무엇이 남았는지: [`docs/PROJECT_STATUS.md`](docs/PROJECT_STATUS.md)
- 무엇을 왜 그렇게 정했는지: [`docs/DEVELOPMENT_LOG.md`](docs/DEVELOPMENT_LOG.md)

작업을 이어서 할 때는 현황 문서를 먼저 읽고, 마치면 두 문서를 갱신합니다.
