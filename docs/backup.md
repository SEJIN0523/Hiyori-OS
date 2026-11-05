# 외부 보존과 복원

이전 Phase 0~1 커밋 `b26f23d98c0a66be1e7cb234c2f175073a2077b8`과 브랜치는 보존합니다. 개발 시작 전에 Git bundle, 소스 tar.gz, 커밋 패치, manifest와 SHA256SUMS를 `/workspace/exports/hiyori-baseline-b26f23d98c0a`에 생성하고 임시 clone/바이트 비교로 복원을 확인했습니다.

최종 결과도 커밋 후 새 외부 디렉터리에 내보냅니다.

```sh
python3 scripts/export-source.py /path/outside/checkout/hiyori-export
cd /path/outside/checkout/hiyori-export
sha256sum -c SHA256SUMS
git clone --branch dev/phase-1-5-2a-build-desktop hiyori.bundle Hiyori-OS
# 복원한 clone의 origin은 bundle 경로입니다. GitHub 연결 복구 후에만:
git -C Hiyori-OS remote set-url origin https://github.com/SEJIN0523/Hiyori-OS.git
```

스크립트는 작업 트리가 깨끗하지 않거나 내보내기 경로가 체크아웃 내부면 중단합니다. 기존 내보내기 디렉터리도 덮어쓰지 않습니다. bundle은 모든 Git ref/이력을, 소스 아카이브는 현재 커밋의 추적 파일만 포함합니다. `.git/config`의 로컬 인증 설정이나 무시된 ISO·로그·캐시는 내보내지 않습니다. 추적 파일에 비밀정보를 커밋하지 않는 책임까지 자동으로 대신하지는 않습니다.

bundle 검증·임시 clone·git fsck·소스 아카이브 바이트 비교 후 manifest와 파일별 SHA-256을 만듭니다. GitHub 연결 없이 복원할 수 있습니다. GitHub 반영은 별도 작업이며 이번 내보내기로 push나 PR이 성공했다고 판단하지 않습니다.

**외부 보존을 완료하려면 제공된 다운로드 파일을 개인 PC나 별도의 저장소에 복사해야 합니다.** `/workspace/exports`에만 있는 파일은 아직 클라우드 내부 사본입니다. 최종 채팅에서 실제 산출물 링크를 제공합니다. 통합 전달 묶음에는 기존 백업과 최종 백업, 검증 로그 및 mock 로그인 렌더만 포함하며 ISO는 포함하지 않습니다.
