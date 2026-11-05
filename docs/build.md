# 전용 VM에서 빌드

## 요구사항

Debian 13/trixie amd64 VM, root의 chroot/mount 권한, 최소 20 GiB 여유 공간(권장 30 GiB), 권장 RAM 4 GiB. 병렬 빌드 옵션은 추가하지 않습니다. 일반 제한 컨테이너는 지원 호스트로 간주하지 않습니다. 물리 디스크를 VM에 전달하지 마세요.

다음 명령은 이 클라우드에서 실행되지 않았습니다. 패키지 인덱스 다운로드에는 `deb.debian.org`, `security.debian.org` HTTPS 접근이 필요합니다. 기본 Debian APT 서명·TLS 검증을 유지하세요. APT 소스에 trixie/main, trixie-updates/main, trixie-security/main이 있는지 확인하고 호스트가 다른 배포판이면 중단하세요.

```sh
sudo apt-get update
sudo apt-get install --no-install-recommends live-build debootstrap squashfs-tools xorriso isolinux syslinux-common grub-pc-bin grub-efi-amd64-bin mtools dosfstools python3 shellcheck
lb --version
man lb_config
lb config --help
```

`lb config`의 distribution, architectures, binary-images, archive-areas, bootloaders, debian-installer, iso-application, iso-volume, bootappend-live 옵션과 syslinux/grub-efi 조합을 설치된 버전 설명서로 확인하세요. 이 저장소의 옵션은 아직 실제 lb로 검증되지 않았습니다. `lb config` 실패 시 빌드는 즉시 중단됩니다. 보안 저장소가 활성화되는 기본값도 생성된 `build/run.*/config`에서 확인하세요.

```sh
cd /path/to/Hiyori-OS
./scripts/test-config.sh
apt-cache policy live-build lxqt-core sddm openbox fcitx5-hangul firefox-esr
# 루트 권한은 전용 VM에서만 사용합니다.
sudo ./scripts/build-iso.sh
```

스크립트는 먼저 정적 검사와 preflight를 수행하고, 새 `build/run.XXXXXXXX`에서 `lb config`를 실행합니다. 저장된 package-lists/includes.chroot를 복사한 뒤 호스트의 `apt-get --simulate --no-install-recommends install`로 필수 목록의 후보와 충돌을 검사합니다. 호스트에 이미 설치된 패키지는 시뮬레이션 결과에 영향을 줄 수 있으며, 최종 chroot 해석은 `lb build`가 담당합니다.

예상 도구 출력은 `build/run.*/live-image-amd64.hybrid.iso`이며 존재와 크기를 확인한 경우에만 `artifacts/hiyori-os-0.1-alpha-amd64-run.*.iso`로 복사합니다. SHA-256 파일과 바이트 크기를 기록합니다. 로그는 `artifacts/run.*.log`입니다. 자동 삭제·재사용·권한 상승은 수행하지 않습니다. 재실행은 새 빌드 디렉터리를 생성하며 실패한 디렉터리도 진단용으로 남깁니다. 공유 전에 로그에 개인 정보가 없는지 검토하세요.

성공한 ISO만 [VM 테스트](test-plan.md)로 넘기세요. 빌드 성공은 부팅 성공의 증거가 아닙니다.
