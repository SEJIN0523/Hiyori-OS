"""Hiyori 탐색기: 압축 풀기 · 압축하기 (화면 없이 쓰는 부분)

풀기 규칙 (맥처럼 "똑똑하게"):
- 압축 파일 옆의 임시 폴더(.hiyori-풀기-*)에 먼저 풀고,
  안에 든 것이 폴더 하나뿐이면 그 폴더를, 아니면 압축 파일 이름의 새 폴더를 압축 파일 옆에 둠.
  같은 이름이 있으면 " (2)"처럼 번호를 붙임. 실패하면 임시 폴더를 지워 아무것도 남기지 않음.
- zip: 파이썬 zipfile. 윈도우에서 만든 zip의 한글 이름(CP949)을 바르게 고침. 암호(ZipCrypto) 지원.
  AES 암호 등 파이썬이 못 여는 zip은 7z로 넘김.
- tar 묶음(gz · bz2 · xz · zst): 파이썬 tarfile, 안전 필터("data": 바깥 경로 · 위험한 링크 막음).
- 7z · rar · 그 밖: 시스템의 7z 명령.
- 단일 압축(.gz · .bz2 · .xz · .zst, tar가 아님): 확장자를 뗀 파일 하나로.
모든 경로는 풀 폴더 밖으로 나가지 못하게 검사합니다(zip slip 방지).

압축하기: zip(Deflate), 이름은 UTF-8 표시를 달아 윈도우 · 맥에서도 한글이 바르게 보임.
"""
import bz2
import gzip
import lzma
import os
import re
import shutil
import subprocess
import tarfile
import tempfile
import time
import zipfile
from pathlib import Path

try:
    from compression import zstd   # 파이썬 3.14+
except ImportError:                 # pragma: no cover
    zstd = None

TAR_SUFFIXES = (".tar", ".tar.gz", ".tgz", ".tar.bz2", ".tbz", ".tbz2", ".tar.xz", ".txz", ".tar.zst", ".tzst")
SINGLE_SUFFIXES = {".gz": gzip.open, ".bz2": bz2.open, ".xz": lzma.open}
SEVENZIP_SUFFIXES = (".7z", ".rar", ".cab", ".arj", ".lzh", ".iso", ".wim", ".cpio")


class NeedPassword(Exception):
    """암호가 필요하거나(wrong=False) 틀렸음(wrong=True)"""

    def __init__(self, wrong=False):
        super().__init__("password")
        self.wrong = wrong


class ArchiveError(Exception):
    pass


def kind_of(path):
    n = path.lower()
    if n.endswith(".zip"):
        return "zip"
    if n.endswith(TAR_SUFFIXES):
        return "tar"
    if n.endswith(SEVENZIP_SUFFIXES):
        return "7z"
    if n.endswith(".zst") and zstd is not None:
        return "single"
    if any(n.endswith(s) for s in SINGLE_SUFFIXES):
        return "single"
    return ""


def stem_of(path):
    name = os.path.basename(path)
    low = name.lower()
    for s in sorted(TAR_SUFFIXES + SEVENZIP_SUFFIXES + (".zip", ".gz", ".bz2", ".xz", ".zst"), key=len, reverse=True):
        if low.endswith(s) and len(name) > len(s):
            return name[: -len(s)]
    return name


def unique(path):
    """같은 이름이 있으면 '이름 (2).확장자'처럼"""
    p = Path(path)
    if not p.exists() and not p.is_symlink():
        return p
    stem, suffix = (p.name, "") if p.is_dir() else (p.stem, p.suffix)
    for i in range(2, 1000):
        q = p.with_name(f"{stem} ({i}){suffix}")
        if not q.exists() and not q.is_symlink():
            return q
    raise ArchiveError("같은 이름이 너무 많습니다")


def _safe_join(root, name):
    """압축 안의 이름을 root 아래 경로로. 바깥으로 나가는 이름이면 None"""
    name = name.replace("\\", "/").lstrip("/")
    parts = [x for x in name.split("/") if x not in ("", ".")]
    if not parts or any(x == ".." for x in parts):
        return None
    target = os.path.join(root, *parts)
    if os.path.commonpath([os.path.realpath(root), os.path.realpath(os.path.dirname(target))]) != os.path.realpath(root):
        return None
    return target


def _zip_name(info):
    # UTF-8 표시(0x800)가 없으면 zipfile이 CP437로 읽어 둔 것: 윈도우 한글(CP949)로 다시 읽어 봄
    if info.flag_bits & 0x800:
        return info.filename
    try:
        raw = info.filename.encode("cp437")
    except UnicodeEncodeError:
        return info.filename
    for enc in ("utf-8", "cp949"):
        try:
            return raw.decode(enc)
        except UnicodeDecodeError:
            continue
    return info.filename


def _extract_zip(path, root, password, progress):
    try:
        zf = zipfile.ZipFile(path)
    except zipfile.BadZipFile as err:
        raise ArchiveError("zip 파일이 손상되었습니다") from err
    with zf:
        infos = zf.infolist()
        if any(i.flag_bits & 0x1 for i in infos) and not password:
            raise NeedPassword(False)
        pwd = password.encode() if password else None
        total = sum(i.file_size for i in infos) or 1
        done = 0
        for info in infos:
            target = _safe_join(root, _zip_name(info))
            if target is None:
                continue
            if info.is_dir():
                os.makedirs(target, exist_ok=True)
                continue
            os.makedirs(os.path.dirname(target), exist_ok=True)
            try:
                with zf.open(info, pwd=pwd) as src, open(target, "wb") as dst:
                    shutil.copyfileobj(src, dst, 1024 * 1024)
            except RuntimeError as err:
                if "password" in str(err).lower() or "encrypted" in str(err).lower():
                    raise NeedPassword(bool(password)) from err
                raise
            mode = (info.external_attr >> 16) & 0o777
            if mode:
                os.chmod(target, mode | 0o600)
            try:
                t = time.mktime(info.date_time + (0, 0, -1))
                os.utime(target, (t, t))
            except (OverflowError, ValueError):
                pass
            done += info.file_size
            progress(int(100 * done / total))


def _extract_tar(path, root, progress):
    try:
        tf = tarfile.open(path, "r:*")
    except tarfile.TarError as err:
        raise ArchiveError("tar 파일을 열 수 없습니다") from err
    with tf:
        members = tf.getmembers()
        n = len(members) or 1
        for i, m in enumerate(members):
            try:
                tf.extract(m, root, filter="data")
            except (tarfile.FilterError, OSError):
                continue        # 위험하거나 만들 수 없는 항목은 건너뜀
            progress(int(100 * (i + 1) / n))


def _extract_single(path, root, progress):
    low = path.lower()
    if low.endswith(".zst"):
        opener = zstd.open
        suffix = ".zst"
    else:
        suffix = next(s for s in SINGLE_SUFFIXES if low.endswith(s))
        opener = SINGLE_SUFFIXES[suffix]
    out = os.path.join(root, os.path.basename(path)[: -len(suffix)] or "풀린 파일")
    with opener(path, "rb") as src, open(out, "wb") as dst:
        shutil.copyfileobj(src, dst, 1024 * 1024)
    progress(100)


def _extract_7z(path, root, password, progress):
    if not shutil.which("7z"):
        raise ArchiveError("이 형식을 풀 프로그램(7z)이 없습니다")
    cmd = ["7z", "x", "-y", "-bsp1", "-bso1", "-o" + root, "-p" + (password or ""), path]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL,
                         text=True, errors="replace", bufsize=1)
    out = []
    buf = ""
    while True:
        ch = p.stdout.read(1)
        if not ch:
            break
        if ch in "\r\n\b":
            m = re.search(r"(\d+)%", buf)
            if m:
                progress(int(m.group(1)))
            if buf.strip():
                out.append(buf.strip())
            buf = ""
        else:
            buf += ch
    p.wait()
    text = "\n".join(out[-30:])
    if "Wrong password" in text or "encrypted" in text.lower() and p.returncode != 0:
        raise NeedPassword(bool(password))
    if p.returncode not in (0, 1):     # 1 = 경고(일부 건너뜀)
        last = [l for l in out if "ERROR" in l.upper()]
        raise ArchiveError(last[-1] if last else "압축을 풀지 못했습니다")


def extract(path, password="", progress=lambda pct: None):
    """압축 파일 옆에 풀고, 만든 폴더(또는 파일)의 경로를 돌려줌"""
    kind = kind_of(path)
    if not kind:
        raise ArchiveError("지원하지 않는 압축 형식입니다")
    parent = os.path.dirname(os.path.abspath(path))
    if not os.access(parent, os.W_OK):
        raise ArchiveError("이 폴더에는 풀 수 없습니다 (쓰기 권한 없음)")
    tmp = tempfile.mkdtemp(prefix=".hiyori-풀기-", dir=parent)
    try:
        if kind == "zip":
            try:
                _extract_zip(path, tmp, password, progress)
            except NotImplementedError:          # AES 암호 · 특수 압축 방식
                shutil.rmtree(tmp)
                os.mkdir(tmp)
                _extract_7z(path, tmp, password, progress)
        elif kind == "tar":
            _extract_tar(path, tmp, progress)
        elif kind == "single":
            _extract_single(path, tmp, progress)
        else:
            _extract_7z(path, tmp, password, progress)

        items = os.listdir(tmp)
        if not items:
            raise ArchiveError("압축 파일 안이 비어 있습니다")
        if len(items) == 1:
            dest = unique(os.path.join(parent, items[0]))
            os.rename(os.path.join(tmp, items[0]), dest)
            os.rmdir(tmp)
        else:
            dest = unique(os.path.join(parent, stem_of(path)))
            os.rename(tmp, dest)
        return str(dest)
    except BaseException:
        shutil.rmtree(tmp, ignore_errors=True)
        raise


def compress(paths, dest_dir, progress=lambda pct: None):
    """paths를 zip 하나로. 하나면 그 이름, 여럿이면 '압축 파일.zip'"""
    if not paths:
        raise ArchiveError("고른 항목이 없습니다")
    name = (Path(paths[0]).stem if Path(paths[0]).is_file() else Path(paths[0]).name) if len(paths) == 1 else "압축 파일"
    out = unique(os.path.join(dest_dir, name + ".zip"))
    files = []
    for p in paths:
        p = Path(p)
        base = p.parent
        if p.is_dir() and not p.is_symlink():
            files.append((p, p.relative_to(base).as_posix() + "/"))
            for d, dirs, fs in os.walk(p):
                dirs.sort()
                for sub in dirs:
                    full = Path(d) / sub
                    files.append((full, full.relative_to(base).as_posix() + "/"))
                for f in sorted(fs):
                    full = Path(d) / f
                    if full.is_file():
                        files.append((full, full.relative_to(base).as_posix()))
        elif p.is_file():
            files.append((p, p.name))
    total = sum(f.stat().st_size for f, arc in files if not arc.endswith("/")) or 1
    done = 0
    tmp = out.with_name("." + out.name + ".part")
    try:
        with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
            for f, arc in files:
                if arc.endswith("/"):
                    zf.writestr(zipfile.ZipInfo.from_file(f, arc), b"")
                    continue
                zf.write(f, arc)
                done += f.stat().st_size
                progress(int(100 * done / total))
        os.rename(tmp, out)
    except BaseException:
        tmp.unlink(missing_ok=True)
        raise
    return str(out)
