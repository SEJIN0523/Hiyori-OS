# 기반: Universal Blue Aurora (Fedora Atomic + KDE Plasma).
# 코덱, AMD 영상 가속, 자동 업데이트와 롤백이 이미 갖춰져 있습니다.
ARG BASE_TAG=stable

FROM scratch AS ctx
COPY build_files /
COPY branding.env /
COPY assets /assets

FROM ghcr.io/ublue-os/aurora:${BASE_TAG}

# 이미지에 그대로 들어갈 파일들 (서비스, 글꼴 설정, 기본 앱 지정 등)
COPY system_files /

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=tmpfs,dst=/tmp \
    bash /ctx/build.sh

RUN bootc container lint
