#!/usr/bin/env python3
"""Export clean committed sources and all Git refs, without local Git credentials."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import tarfile
import tempfile


def git(root, *args, **kwargs):
    return subprocess.run(['git', '-C', str(root), *args], check=True, **kwargs)


def export(root, destination):
    root = root.resolve()
    destination = destination.resolve()
    if destination.is_relative_to(root):
        raise ValueError('Export directory must be outside the source checkout')
    if git(root, 'status', '--porcelain=v1', stdout=subprocess.PIPE).stdout:
        raise ValueError('Commit or separately preserve all working-tree changes first')
    head = git(root, 'rev-parse', 'HEAD', stdout=subprocess.PIPE, text=True).stdout.strip()
    branch = git(root, 'symbolic-ref', '--short', 'HEAD', stdout=subprocess.PIPE,
                 text=True).stdout.strip()
    destination.mkdir(parents=True, exist_ok=False)
    git(root, 'bundle', 'create', str(destination / 'hiyori.bundle'), '--all')
    git(root, 'bundle', 'verify', str(destination / 'hiyori.bundle'))
    with (destination / 'hiyori-source.tar.gz').open('wb') as stream:
        git(root, 'archive', '--format=tar.gz', '--prefix=Hiyori-OS/', 'HEAD', stdout=stream)
    with (destination / 'hiyori-history.patch').open('wb') as stream:
        git(root, 'format-patch', '--root', '--stdout', 'HEAD', stdout=stream)
    with tempfile.TemporaryDirectory(prefix='hiyori-export-verify-') as temp:
        restored = Path(temp) / 'repo'
        subprocess.run(['git', 'clone', '-q', '--branch', branch,
                        str(destination / 'hiyori.bundle'), str(restored)], check=True)
        restored_head = git(restored, 'rev-parse', 'HEAD', stdout=subprocess.PIPE,
                            text=True).stdout.strip()
        if restored_head != head:
            raise ValueError('Restored commit differs from source HEAD')
        git(restored, 'fsck', '--full', stdout=subprocess.DEVNULL)
        tracked = git(root, 'ls-files', '-z', stdout=subprocess.PIPE).stdout.split(b'\0')
        with tarfile.open(destination / 'hiyori-source.tar.gz') as archive:
            for raw in filter(None, tracked):
                name = raw.decode('utf-8')
                original = git(root, 'show', f'HEAD:{name}', stdout=subprocess.PIPE).stdout
                if archive.extractfile('Hiyori-OS/' + name).read() != original:
                    raise ValueError('Archive differs: ' + name)
    (destination / 'manifest.json').write_text(json.dumps({
        'head': head, 'branch': branch,
        'restoration': 'bundle clone, git fsck and archive contents verified',
        'scope': 'all Git refs; source archive contains tracked HEAD files only',
        'github': 'this export does not establish a push or PR',
    }, indent=2) + '\n')
    (destination / 'RESTORE.md').write_text(
        '# Restore Hiyori OS\n\n'
        'Run `sha256sum -c SHA256SUMS` before restoring.\n\n'
        f'`git clone --branch {branch} hiyori.bundle Hiyori-OS`\n\n'
        f'Expected HEAD: `{head}`.\n\n'
        'The source tarball omits Git history. The bundle includes it.\n'
        'The restored origin points to this bundle; configure the intended remote\n'
        'separately before pushing.\n'
        'Copy these files to your own external storage; a cloud-local export\n'
        'alone does not establish external preservation.\n')
    sums = [hashlib.sha256(p.read_bytes()).hexdigest() + '  ' + p.name
            for p in sorted(destination.iterdir()) if p.is_file()]
    (destination / 'SHA256SUMS').write_text('\n'.join(sums) + '\n')
    print('Verified export:', destination)
    return head


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('destination', type=Path, help='new directory outside checkout')
    arguments = parser.parse_args()
    try:
        export(Path(__file__).resolve().parents[1], arguments.destination)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        parser.exit(1, f'Export failed: {error}\n')
