# Debian 13 VM에서 빌드

대상은 독립된 Debian 13/trixie amd64 VM입니다. 권장 RAM 4 GiB, 여유 디스크 30 GiB(사전 검사 최소 20 GiB), root의 mount/chroot/mknod 권한이 필요합니다. 물리 디스크와 Windows 파티션은 연결하지 않습니다. 제한 컨테이너의 권한 우회를 시도하지 않습니다.

## 1. 공식 도구 설치

아래 명령은 권한을 가진 전용 VM에서 실행할 절차이며 이 클라우드에서는 설치하거나 ISO를 빌드하지 않았습니다. APT 소스에 trixie/main, trixie-updates/main, trixie-security/main을 유지하고 서명·TLS 검증을 끄지 마세요. 다운로드는 공식 `https://deb.debian.org/debian/` 및 `https://deb.debian.org/debian-security/`를 사용합니다.

```sh
sudo apt-get update
sudo apt-get install --no-install-recommends ca-certificates debian-archive-keyring live-build debootstrap squashfs-tools xorriso isolinux syslinux-common grub-pc-bin grub-efi-amd64-bin mtools dosfstools cpio gzip xz-utils zstd python3 git shellcheck
lb --version
dpkg-query -W live-build
```

## 2. root 없이 구성 확인

```sh
cd /path/to/Hiyori-OS
./scripts/test-config.sh
./scripts/preflight.sh --config-only
./scripts/check-packages.sh
./scripts/configure-iso.sh /tmp/hiyori-config-check
```

구성 대상은 새 디렉터리 또는 빈 디렉터리여야 합니다. 기존 파일이 있으면 덮어쓰지 않습니다. `configure-iso.sh`는 ISO를 만들거나 mount하지 않습니다. 실제 trixie live-build `1:20250505+deb13u1`의 옵션 파서로 확인했으며 BIOS용 syslinux와 UEFI용 grub-efi, `debian-installer none`, 보안·updates 소스 활성화, APT 검증 유지, recommends 비활성화를 명시합니다. 이 구성 생성 성공은 부팅 가능성을 증명하지 않습니다.

`check-packages.sh`는 모든 패키지 후보 버전을 출력하고 APT 의존성 시뮬레이션을 실행합니다. 먼저 `apt-get update`가 성공해야 합니다. 호스트에 설치된 패키지가 결과에 영향을 줄 수 있으며 실제 chroot 해석은 빌드 단계에서 별도로 수행됩니다. 이번 클라우드의 검사는 별도 빈 dpkg 상태를 사용했고 [후보 버전 기록](package-candidates.tsv)은 버전 잠금 파일이 아닙니다.

## 3. 실제 ISO 빌드

```sh
sudo ./scripts/build-iso.sh
```

root는 debootstrap/chroot/mount와 이미지 내부 파일 소유권·장치 노드 생성에 필요합니다. 스크립트는 스스로 권한 상승하지 않습니다. 정적 검사→필수 도구/권한/공간 검사→패키지 시뮬레이션→새 작업 디렉터리의 구성 생성→`lb build` 순서입니다.

- 실패를 포함한 로그: `artifacts/build-<UTC시각>-<PID>.log`
- 작업 디렉터리: `build/run.XXXXXXXX`
- 도구의 예상 출력: `build/run.XXXXXXXX/live-image-amd64.hybrid.iso`
- 실제 출력이 존재하고 크기가 0보다 클 때만 `artifacts/hiyori-os-0.1-alpha-amd64-run.XXXXXXXX.iso`로 복사하고 크기와 `.sha256`을 기록합니다. chroot의 dpkg-query를 사용할 수 있으면 실제 패키지 목록도 `.iso.packages`에 기록합니다.

초기 실패에도 로그 디렉터리는 생성됩니다. 검사 실패 시 ISO나 빌드 작업 디렉터리는 만들지 않습니다. 기본 병렬화/재사용/자동 삭제는 없습니다. 파이프로 로그를 남기면서 빌드의 실패 종료 코드를 보존하며 로그 기록 오류도 실패로 처리합니다. 로그는 Git 제외 대상이고 공유 전에 개인 정보 여부를 검토해야 합니다.

## 4. 실패 진단, 재시도와 정리

로그의 최초 실패 명령을 확인하고 네트워크·APT 후보·권한·공간·도구 버전 중 원인을 수정하세요. 같은 실패를 그대로 반복하지 않습니다. 기본 재시도는 `sudo ./scripts/build-iso.sh`로 새 작업 디렉터리를 생성하므로 이전 결과를 파괴하지 않습니다. 부분 chroot 자동 재개는 지원하지 않습니다.

이전 작업 공간을 정리할 때는 해당 VM에서 정확한 `build/run.*` 경로를 확인하고 아래 명령을 실행합니다. 이 절차는 현재 클라우드에서는 미실행입니다.

```sh
cd /path/to/Hiyori-OS/build/run.ACTUAL_ID
sudo lb clean --purge
findmnt -R "$PWD"
```

mount가 남아 있거나 정리에 실패하면 해당 경로를 삭제하지 말고 원인을 먼저 조사하세요. 자동 `rm -rf`, 물리 디스크 포맷이나 USB 기록 기능은 제공하지 않습니다. 실제 ISO가 생성되면 [VM 검증 계획](test-plan.md)을 따릅니다. 바이트 단위 재현성 및 Secure Boot는 별도 미검증입니다.
