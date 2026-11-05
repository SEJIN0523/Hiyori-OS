# 전용 앱 개발 기반 — 설계만

이번 단계에서는 전용 앱이나 상주 백엔드를 만들지 않습니다. 아래 기능은 LXQt 기본 도구로 먼저 사용성을 검증한 뒤 필요한 부분만 Qt6/사용자 세션 앱으로 구현합니다.

| 후보 | 현재 사용할 기존 기능 | 향후 경계 |
| --- | --- | --- |
| Hiyori Settings | lxqt-config, lxqt-config-appearance, obconf-qt, NetworkManager 도구 | 사용자 XDG 설정만 기본 권한으로 수정; 시스템 작업은 검증된 polkit 인터페이스 사용 |
| Hiyori Welcome | README와 빌드/테스트 문서 | 사용자가 직접 실행하는 일회성 안내; 강제 자동 시작·원격 콘텐츠·계정 수집 없음 |
| Hiyori System Monitor | Linux procfs, measure-idle.py | 사용자 권한으로 읽기; 프로세스 명령행·환경·개인 데이터는 기본 수집하지 않음 |

팔레트·아이콘·간격은 기존 `usr/share/hiyori`와 LXQt 테마 자료를 기준으로 통일합니다. Python/Qt 바인딩이나 별도 서비스는 실제 앱이 필요해질 때 검토합니다. 자체 업데이터·설치기·앱스토어는 이번 범위 밖입니다.
