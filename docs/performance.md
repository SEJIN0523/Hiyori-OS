# 성능 비교 절차

상주 컴포지터·별도 도크·새 백그라운드 앱을 추가하지 않았습니다. 보안·인증·네트워크·전원 서비스를 제거하지 않았으며 RAM/CPU 절감량을 아직 주장하지 않습니다. recommends 제외는 설치할 패키지 폭을 줄이는 선택이며 곧바로 유휴 RAM 절감을 뜻하지 않습니다.

실제 Hiyori Live와 순정 Debian trixie LXQt를 동일한 QEMU/펌웨어·vCPU·RAM·그래픽·네트워크 조건으로 부팅한 뒤 각 5분 이상 안정화하고 최소 3회 측정합니다. 커널/드라이버, 화면 해상도, 연결 상태, 부팅 이후 시간, 활성 서비스와 측정 방법을 함께 기록하세요.

```sh
mkdir -p artifacts
python3 scripts/measure-idle.py --label hiyori-live-run-1 --samples 60 --interval 1 > artifacts/hiyori-live-run-1.json
# 동일 조건의 순정 Debian에서 label을 debian-lxqt-run-1로 바꾸어 반복
```

이 스크립트는 `/proc/stat`의 CPU 누적 시간 차이와 `/proc/meminfo`의 `MemTotal - MemAvailable`을 기록합니다. guest CPU 중복 계산을 피하고 iowait는 idle에 포함합니다. label·실제 측정 기간·커널·아키텍처·부팅 이후 시간을 기록하며 프로세스 환경이나 개인 파일은 읽지 않습니다. 측정 중에는 다른 앱을 실행하지 마세요.

procfs가 컨테이너 안에서 호스트 전체를 나타낼 수 있으므로 클라우드의 도구 smoke test를 Hiyori OS 성능으로 보고하지 않습니다. 이번 작업에서는 측정기 자체의 2샘플 실행/입력 검사만 확인했습니다. 목표 800 MiB·CPU 1~2%·20초 부팅·10 GiB는 실측 결과가 아닙니다.
