# AGENTS.md — Hiyori OS

## Mission
Build **Hiyori OS**, a lightweight, elegant, stable x86-64 Linux desktop distribution. The first milestone is a **reproducible Debian 13 (trixie) LXQt Live ISO**. Use existing Linux components. Never imply this is a from-scratch kernel.

Read `Hiyori_OS_개발지시서.md` before making changes. In case of conflict, prioritize data protection, security, and honest verification.

## Working rules
1. Prefer small, reviewable changes and documented, repeatable scripts.
2. Verify package names, live-build option flags, required privileges, and output paths using the actually available toolchain. Do not guess silently.
3. Protect the user's Windows installation and physical drives. Never execute disk-wiping, partitioning, formatting, raw imaging, or bootloader-modifying commands on host devices. No `dd`, `mkfs`, `parted`, `wipefs`, or host `grub-install` without a future, explicit user request.
4. Build in an isolated Linux host or VM. Cloud may lack root/mount/loop device privileges. Report these constraints accurately; never fabricate an ISO or test log.
5. Never commit ISO/images, caches, logs containing secrets, authentication tokens, private files, or large generated artifacts. Update `.gitignore` accordingly.
6. Keep Debian security updates and normal user separation intact. Do not sacrifice security for a memory benchmark.
7. Default to Korean-friendly text/input support while retaining English compatibility.
8. Keep custom UI enhancements for later phases; prioritize an actually bootable LXQt system.
9. All claims must be supported by tests or clearly marked as not tested. No fake screenshots, checksums, or boot results.
10. Do not introduce proprietary assets or unreviewed third-party code/licenses.

## Scope: current phase
- Project scaffolding, architecture and build documentation.
- Debian live-build configuration and package selection.
- `scripts/preflight.sh`, `scripts/build-iso.sh`, `scripts/test-config.sh` and minimal smoke-test guidance.
- Static checks; actual ISO build and VM boot tests **only if feasible in the available environment**.

Do **not** build a custom kernel, installer, app store, updater, or game anti-cheat workaround in Phase 0–1.

## Report template
- Changed files and design choices
- Commands run and actual results
- ISO artifact details (ONLY if genuinely built)
- Verified / failed / not tested items
- Cloud/environment limitations
- Next steps
