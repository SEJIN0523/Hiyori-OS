# 설치 화면 꾸미기 (product.img)

설치 ISO의 Anaconda 화면을 Hiyori 모양으로 바꾸는 파일들입니다.
`build-iso.yml`이 ISO를 만든 뒤 `product/` 폴더를 `images/product.img`로 묶어 ISO에 넣습니다.
설치 프로그램은 부팅할 때 이 파일을 자동으로 읽어 덮어씁니다.

- `product/etc/anaconda/conf.d/50-hiyori.conf` — Fedora 스타일시트 대신 `hiyori.css`를 쓰게 함
- `product/usr/share/anaconda/pixmaps/hiyori.css` — 색 · 글꼴 · 왼쪽 띠
- `product/usr/share/anaconda/pixmaps/hiyori-sidebar-logo.png` — `src/sidebar-logo.svg`를 그린 것
  (`rsvg-convert src/sidebar-logo.svg -o product/usr/share/anaconda/pixmaps/hiyori-sidebar-logo.png`)

한국어 · 한국 시간은 `disk_config/iso.toml`의 kickstart(`lang`, `timezone`)에서 정합니다.
