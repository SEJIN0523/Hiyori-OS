# Hiyori OS
# 기반: Universal Blue의 Fedora Kinoite(KDE Plasma) 이미지.
# 코덱, AMD 영상 가속, 자동 업데이트가 포함되어 있고 다른 배포판의 브랜딩이 없는 깨끗한 바탕입니다.
# dalbit-os가 같은 기반에서 빌드·설치·실사용까지 확인되었습니다.

# Fedora 버전 고정. 같은 버전 안의 업데이트는 주 1회 빌드로 반영되고,
# 다음 Fedora(45 등)로의 업그레이드는 이 숫자를 바꿔서 직접 진행합니다.
ARG FEDORA_VERSION=44

FROM scratch AS ctx
COPY build_files /
COPY branding.env /
COPY assets /assets
COPY tools/gen-app-icons.py tools/gen-miyabi-style.py /tools/

FROM ghcr.io/ublue-os/kinoite-main:${FEDORA_VERSION}

# 이미지에 그대로 들어갈 파일들 (서비스, 글꼴 설정, 창 장식 등)
COPY system_files /

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    bash /ctx/build.sh && \
    ostree container commit

RUN bootc container lint
