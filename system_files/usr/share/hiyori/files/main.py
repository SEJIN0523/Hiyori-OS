#!/usr/bin/env python3
"""Hiyori 탐색기 (org.hiyori.files)

가벼운 파일 탐색기. 화면은 QML(qml/Main.qml), 이 파일은 폴더 읽기 · 파일 작업 · 시스템 연결만 맡습니다.
- 첫 화면 "내 컴퓨터": 폴더 · 즐겨찾기 · 드라이브 목록은 /usr/libexec/hiyori/computer 도우미의 함수를 그대로 씀
- 복사 · 이동 · 휴지통은 KDE와 같은 엔진(KIO)의 kioclient에 맡김: 진행 알림, 같은 이름 처리 창, 취소가 KDE와 똑같이 동작
- 새 폴더 · 이름 바꾸기만 여기서 직접 (같은 폴더 안이라 즉시 끝남)
- 휴지통은 ~/.local/share/Trash (freedesktop 규칙)를 직접 읽고 되살림

한 번 뜬 탐색기가 뒤에서 대기하며(창을 모두 닫은 뒤 5분) 새 창을 바로 엽니다(D-Bus org.hiyori.Files).
다른 앱의 "폴더에서 보기"(org.freedesktop.FileManager1)도 받아 그 파일을 골라 둔 채 엽니다.

사용: hiyori-files [폴더 경로 또는 file:// 주소]
      hiyori-files --extract <압축 파일>   창 없이 옆에 풀고 알림만 (다른 앱에서 "Hiyori 압축 풀기"로 열 때)
기록: ~/.local/state/hiyori/files.log (QML 경고 포함)
"""
import datetime
import time
import importlib.machinery
import importlib.util
import os
import shutil
import subprocess
import sys
import threading
import urllib.parse
from pathlib import Path

os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "org.kde.desktop")

from PySide6.QtCore import (ClassInfo, QFileSystemWatcher, QMimeData, QMimeDatabase, QObject, QProcess, QTimer, QUrl,
                            Signal, Slot, qInstallMessageHandler)
from PySide6.QtGui import QDesktopServices, QIcon
from PySide6.QtDBus import QDBusConnection, QDBusMessage
from PySide6.QtQml import QQmlApplicationEngine, QQmlComponent
from PySide6.QtWidgets import QApplication

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import archive  # noqa: E402  (같은 폴더의 archive.py)
HOME = Path.home()
STATE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "hiyori"
TRASH = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "Trash"
LOG = STATE / "files.log"


def _log(msg):
    try:
        STATE.mkdir(parents=True, exist_ok=True)
        with LOG.open("a", encoding="utf-8") as f:
            f.write(f"{datetime.datetime.now():%F %T} {msg}\n")
    except OSError:
        pass


def _load_computer():
    """'내 컴퓨터' 도우미(/usr/libexec/hiyori/computer)를 모듈로 불러옴 (확장자가 없어 직접 로더 지정)"""
    path = os.environ.get("HIYORI_COMPUTER_HELPER", "/usr/libexec/hiyori/computer")
    loader = importlib.machinery.SourceFileLoader("hiyori_computer", path)
    spec = importlib.util.spec_from_loader("hiyori_computer", loader)
    mod = importlib.util.module_from_spec(spec)
    loader.exec_module(mod)
    return mod


def human_size(n):
    if n < 1000:
        return f"{n}B"
    for unit in ("KB", "MB", "GB", "TB"):
        n /= 1024
        if n < 1000 or unit == "TB":
            return f"{n:.0f}{unit}" if n >= 100 else f"{n:.1f}{unit}"
    return ""


def when_text(ts):
    d = datetime.datetime.fromtimestamp(ts)
    today = datetime.date.today()
    if d.date() == today:
        return f"오늘 {d:%H:%M}"
    if d.date() == today - datetime.timedelta(days=1):
        return f"어제 {d:%H:%M}"
    if d.year == today.year:
        return f"{d.month}월 {d.day}일"
    return f"{d.year}. {d.month}. {d.day}."


def friendly(err):
    """OS 오류를 알기 쉬운 한 줄로"""
    import errno
    code = getattr(err, "errno", None)
    return {
        errno.EACCES: "권한이 없습니다 (시스템 폴더이거나 다른 사용자의 것일 수 있어요)",
        errno.EPERM: "이 항목은 바꿀 수 없습니다 (권한 없음)",
        errno.EROFS: "읽기 전용 영역이라 바꿀 수 없습니다 (시스템 영역)",
        errno.ENOSPC: "저장 공간이 부족합니다",
        errno.ENOENT: "항목을 찾을 수 없습니다 (이미 옮겨졌거나 지워졌어요)",
        errno.EEXIST: "같은 이름이 이미 있습니다",
        errno.ENOTEMPTY: "폴더가 비어 있지 않습니다",
        errno.ENAMETOOLONG: "이름이 너무 깁니다",
        errno.EXDEV: "다른 드라이브로는 이름만 바꿀 수 없습니다",
    }.get(code, getattr(err, "strerror", None) or str(err))


# 파일 종류 묶음 (종류 칩 · 색 배지)
CATEGORY_EXT = {
    "doc": {"pdf", "hwp", "hwpx", "doc", "docx", "odt", "rtf", "txt", "md", "xls", "xlsx", "ods", "csv", "ppt", "pptx", "odp", "epub"},
    "code": {"py", "js", "ts", "qml", "c", "h", "cpp", "rs", "go", "java", "sh", "json", "yml", "yaml", "toml", "html", "css", "xml"},
}


def category(name, mime_name, is_dir):
    if is_dir:
        return "folder"
    ext = name.rsplit(".", 1)[-1].lower() if "." in name else ""
    if archive.kind_of(name):
        return "archive"
    top = mime_name.split("/", 1)[0]
    if top in ("image", "video", "audio"):
        return top
    for cat, exts in CATEGORY_EXT.items():
        if ext in exts:
            return cat
    if top == "text":
        return "doc"
    return "other"


def date_group(ts):
    d = datetime.date.fromtimestamp(ts)
    today = datetime.date.today()
    if d == today:
        return "오늘"
    if d == today - datetime.timedelta(days=1):
        return "어제"
    if (today - d).days < 7:
        return "이번 주"
    if d.year == today.year and d.month == today.month:
        return "이번 달"
    if d.year == today.year:
        return f"{d.month}월"
    return f"{d.year}년"


THUMB_DIRS = [HOME / ".cache/thumbnails/large", HOME / ".cache/thumbnails/normal", HOME / ".cache/thumbnails/x-large"]


def cached_thumb(full):
    """Dolphin 등이 만들어 둔 미리보기 그림(freedesktop 규칙)이 있으면 그 주소"""
    import hashlib
    h = hashlib.md5(QUrl.fromLocalFile(full).toString(QUrl.ComponentFormattingOption.FullyEncoded).encode()).hexdigest() + ".png"
    for d in THUMB_DIRS:
        f = d / h
        if f.exists():
            return QUrl.fromLocalFile(str(f)).toString()
    return ""


# XDG 사용자 폴더는 전용 그림으로
SPECIAL_ICONS = {}


def _special_icons():
    if SPECIAL_ICONS:
        return SPECIAL_ICONS
    SPECIAL_ICONS[str(HOME)] = "user-home"
    for key, icon in (("DESKTOP", "user-desktop"), ("DOCUMENTS", "folder-documents"), ("DOWNLOAD", "folder-download"),
                      ("PICTURES", "folder-pictures"), ("MUSIC", "folder-music"), ("VIDEOS", "folder-videos")):
        try:
            p = subprocess.run(["xdg-user-dir", key], capture_output=True, text=True, check=False).stdout.strip()
        except FileNotFoundError:
            p = ""
        if p and p != str(HOME):
            SPECIAL_ICONS[p] = icon
    return SPECIAL_ICONS


def to_local(path_or_url):
    """file:// 주소나 경로를 로컬 경로 문자열로"""
    s = str(path_or_url)
    if s.startswith("file://"):
        return urllib.parse.unquote(urllib.parse.urlparse(s).path)
    return s


class Fs(QObject):
    """QML이 쓰는 파일 시스템 창구 (이름: fs)"""

    dirChanged = Signal(str)                  # 보고 있는 폴더 내용이 바뀜
    sizeDone = Signal(int, str, str)          # 크기 계산 번호, 크기 글, 항목 수 글
    jobFinished = Signal(str, bool, str)      # 작업 이름, 성공 여부, 알림 글
    archiveProgress = Signal(str, int)        # "푸는 중" · "압축하는 중", 0~100
    archiveDone = Signal(bool, str, str)      # 성공 여부, 알림 글, 만든 경로
    needPassword = Signal(str, bool)          # 압축 파일, 틀린 암호였는지
    searchDone = Signal(int, "QVariantList")  # 찾기 번호, 결과

    def __init__(self, app, manager=None):
        super().__init__()
        self.app = app
        self.manager = manager
        self.mime = QMimeDatabase()
        self.computer = _load_computer()
        self.colors = self._load_colors()
        self.sizeToken = 0
        self.watcher = QFileSystemWatcher()
        self.watcher.directoryChanged.connect(self.dirChanged)
        self.jobs = []

    # ---------- 읽기 ----------
    @Slot(result=str)
    def home(self):
        return str(HOME)

    @Slot(str, result=str)
    def parentOf(self, path):
        p = Path(path)
        return str(p.parent) if p.parent != p else ""

    @Slot(str, result=bool)
    def isDir(self, path):
        return Path(path).is_dir()

    @Slot(str, bool, str, bool, result="QVariantMap")
    def listDir(self, path, show_hidden, sort_key, ascending):
        special = _special_icons()
        entries = []
        try:
            with os.scandir(path) as it:
                for e in it:
                    if not show_hidden and e.name.startswith("."):
                        continue
                    try:
                        st = e.stat(follow_symlinks=True)
                        is_dir = e.is_dir(follow_symlinks=True)
                    except OSError:
                        continue    # 끊어진 링크 등
                    full = os.path.join(path, e.name)
                    thumb = ""
                    if is_dir:
                        icon, image, kind, cat = special.get(full, "folder"), False, "폴더", "folder"
                    else:
                        m = self.mime.mimeTypeForFile(full, QMimeDatabase.MatchMode.MatchExtension)
                        icon = m.iconName()
                        image = m.name() in ("image/jpeg", "image/png", "image/gif", "image/webp", "image/bmp", "image/svg+xml")
                        kind = m.comment() or m.name()
                        cat = category(e.name, m.name(), False)
                        if not image and cat in ("video", "doc", "other"):
                            thumb = cached_thumb(full)
                    entries.append({
                        "name": e.name, "path": full, "url": QUrl.fromLocalFile(full).toString(), "dir": is_dir,
                        "archive": (not is_dir) and archive.kind_of(e.name) != "",
                        "size": 0 if is_dir else st.st_size,
                        "sizeText": "" if is_dir else human_size(st.st_size),
                        "mtime": st.st_mtime, "mtimeText": when_text(st.st_mtime),
                        "icon": icon, "fallback": "folder" if is_dir else "text-x-generic",
                        "image": image, "kind": kind, "hidden": e.name.startswith("."),
                        "cat": cat, "ext": (e.name.rsplit(".", 1)[-1][:4].upper() if "." in e.name[1:] and not is_dir else ""),
                        "group": date_group(st.st_mtime), "thumb": thumb, "color": self.colors.get(full, ""),
                    })
        except OSError as err:
            return {"ok": False, "error": friendly(err), "entries": []}

        keys = {
            "name": lambda x: x["name"].casefold(),
            "date": lambda x: x["mtime"],
            "size": lambda x: x["size"],
            "kind": lambda x: (x["kind"].casefold(), x["name"].casefold()),
        }
        entries.sort(key=keys.get(sort_key, keys["name"]), reverse=not ascending)
        entries.sort(key=lambda x: not x["dir"])     # 폴더 먼저 (안정 정렬이라 위 순서 유지)
        free = ""
        try:
            du = shutil.disk_usage(path)
            if du.free > 0:          # 읽기 전용 시스템 영역(/usr 등)은 0으로 나오므로 안 보임
                free = human_size(du.free) + " 남음"
        except OSError:
            pass
        return {"ok": True, "error": "", "entries": entries, "free": free}

    # ---------- 하위 폴더까지 찾기 (뒤에서, 최대 1000개 · 15초) ----------
    @Slot(str, str, bool, int)
    def search(self, root, text, show_hidden, token):
        def run():
            needle = text.casefold()
            special = _special_icons()
            found, started = [], time.monotonic()
            for d, dirs, files in os.walk(root):
                if not show_hidden:
                    dirs[:] = [x for x in dirs if not x.startswith(".")]
                dirs.sort()
                for name in dirs + files:
                    if needle not in name.casefold() or (not show_hidden and name.startswith(".")):
                        continue
                    full = os.path.join(d, name)
                    try:
                        st = os.stat(full)
                    except OSError:
                        continue
                    is_dir = os.path.isdir(full)
                    rel = os.path.relpath(d, root)
                    icon = special.get(full, "folder") if is_dir else self.mime.mimeTypeForFile(full, QMimeDatabase.MatchMode.MatchExtension).iconName()
                    found.append({
                        "name": name, "path": full, "url": QUrl.fromLocalFile(full).toString(), "dir": is_dir,
                        "archive": (not is_dir) and archive.kind_of(name) != "",
                        "size": 0 if is_dir else st.st_size, "sizeText": "" if is_dir else human_size(st.st_size),
                        "mtime": st.st_mtime, "mtimeText": when_text(st.st_mtime),
                        "icon": icon, "fallback": "folder" if is_dir else "text-x-generic",
                        "image": False, "kind": "이 폴더" if rel == "." else rel, "hidden": name.startswith("."),
                        "cat": category(name, "" if is_dir else self.mime.mimeTypeForFile(full, QMimeDatabase.MatchMode.MatchExtension).name(), is_dir),
                        "ext": name.rsplit(".", 1)[-1][:4].upper() if "." in name[1:] and not is_dir else "",
                        "group": date_group(st.st_mtime), "thumb": "", "color": "",
                    })
                    if len(found) >= 1000:
                        break
                if len(found) >= 1000 or time.monotonic() - started > 15:
                    break
            self.searchDone.emit(token, found)

        threading.Thread(target=run, daemon=True).start()

    # ---------- 압축 ----------
    @Slot(str, str)
    def extract(self, path, password):
        def run():
            try:
                out = archive.extract(path, password, lambda pct: self.archiveProgress.emit("푸는 중", pct))
                self.archiveDone.emit(True, f"압축을 풀었습니다: {os.path.basename(out)}", out)
            except archive.NeedPassword as err:
                self.needPassword.emit(path, err.wrong)
            except archive.ArchiveError as err:
                self.archiveDone.emit(False, str(err), "")
            except Exception as err:       # 디스크 가득 참 등
                _log(f"extract {path}: {err!r}")
                self.archiveDone.emit(False, f"풀지 못했습니다: {err}", "")

        threading.Thread(target=run, daemon=True).start()

    @Slot("QStringList", str)
    def compress(self, paths, dest):
        def run():
            try:
                out = archive.compress(list(paths), dest, lambda pct: self.archiveProgress.emit("압축하는 중", pct))
                self.archiveDone.emit(True, f"압축했습니다: {os.path.basename(out)}", out)
            except Exception as err:
                _log(f"compress: {err!r}")
                self.archiveDone.emit(False, f"압축하지 못했습니다: {err}", "")

        threading.Thread(target=run, daemon=True).start()

    @Slot(str)
    def openArchiveApp(self, path):
        # 압축 파일 안을 풀지 않고 들여다보기 (KDE Ark)
        QProcess.startDetached("ark", [path])

    # ---------- 끌어다 놓기 ----------
    @Slot("QStringList", str, str, result=str)
    def drop(self, urls, dest, force):
        """놓은 항목을 dest로. force가 없으면 윈도우처럼: 같은 드라이브는 옮기기, 다른 드라이브 · 인터넷은 복사"""
        if not dest or not Path(dest).is_dir():
            return ""
        locals_, others = [], []
        for u in urls:
            q = QUrl(u)
            if q.isLocalFile():
                src = q.toLocalFile()
                # 자기 자신이나 자기 안으로는 못 놓음, 이미 그 폴더에 있는 것은 건너뜀
                if src == dest or dest.startswith(src.rstrip("/") + "/") or str(Path(src).parent) == dest:
                    continue
                locals_.append(src)
            elif q.isValid():
                others.append(u)
        if not locals_ and not others:
            return ""
        op = force
        if not op:
            try:
                dev = os.stat(dest).st_dev
                op = "move" if locals_ and all(os.stat(x).st_dev == dev for x in locals_) and not others else "copy"
            except OSError:
                op = "copy"
        if op == "move":
            self.move(locals_, dest)
        else:
            if locals_:
                self.copy(locals_, dest)
            if others:
                self._kio("copy", ["copy"] + others + [QUrl.fromLocalFile(dest).toString()], f"{len(others)}개 받음")
        return op

    # ---------- 폴더 색 ----------
    COLORS_FILE = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "hiyori" / "folder-colors.json"

    def _load_colors(self):
        import json
        try:
            return json.loads(self.COLORS_FILE.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            return {}

    @Slot("QStringList", str)
    def setColor(self, paths, color):
        import json
        for p in paths:
            if color:
                self.colors[p] = color
            else:
                self.colors.pop(p, None)
        self.COLORS_FILE.parent.mkdir(parents=True, exist_ok=True)
        self.COLORS_FILE.write_text(json.dumps(self.colors, ensure_ascii=False), encoding="utf-8")

    # ---------- 정보 칸 ----------
    @Slot(str, result="QVariantMap")
    def details(self, path):
        """정보 칸: 종류 · 크기 · 날짜 · 사진 해상도"""
        from PySide6.QtGui import QImageReader
        p = Path(path)
        try:
            st = p.stat()
        except OSError as err:
            return {"error": friendly(err)}
        is_dir = p.is_dir()
        m = None if is_dir else self.mime.mimeTypeForFile(path)
        out = {
            "name": p.name or path, "path": path, "dir": is_dir,
            "kind": "폴더" if is_dir else (m.comment() or m.name()),
            "icon": _special_icons().get(path, "folder") if is_dir else m.iconName(),
            "size": "" if is_dir else human_size(st.st_size),
            "modified": datetime.datetime.fromtimestamp(st.st_mtime).strftime("%Y. %m. %d. %H:%M"),
            "url": QUrl.fromLocalFile(path).toString(), "image": False, "dims": "", "thumb": "",
        }
        if m is not None and m.name().startswith("image/"):
            r = QImageReader(path)
            sz = r.size()
            out["image"] = True
            if sz.isValid():
                out["dims"] = f"{sz.width()} × {sz.height()}"
        elif not is_dir:
            out["thumb"] = cached_thumb(path)
        return out

    @Slot(str, result=int)
    def folderSize(self, path):
        """폴더 크기를 뒤에서 계산 (다른 항목을 고르면 번호가 바뀌어 결과를 버림). 번호를 돌려줌"""
        self.sizeToken += 1
        token = self.sizeToken

        def run():
            total, files, dirs = 0, 0, 0
            for d, ds, fs in os.walk(path):
                if token != self.sizeToken:
                    return
                dirs += len(ds)
                for f in fs:
                    try:
                        total += os.lstat(os.path.join(d, f)).st_size
                        files += 1
                    except OSError:
                        pass
            self.sizeDone.emit(token, human_size(total), f"파일 {files}개 · 폴더 {dirs}개")

        threading.Thread(target=run, daemon=True).start()
        return token

    # ---------- 클립보드 글 · 휴대폰 ----------
    @Slot(str)
    def copyText(self, text):
        self.app.clipboard().setText(text)

    @Slot(result=str)
    def phoneId(self):
        """KDE Connect로 연결된 휴대폰 하나의 ID (없으면 빈 글)"""
        try:
            out = subprocess.run(["kdeconnect-cli", "-a", "--id-only"], capture_output=True, text=True, timeout=3, check=False).stdout
        except (OSError, subprocess.TimeoutExpired):
            return ""
        ids = [x.strip() for x in out.splitlines() if x.strip()]
        return ids[0] if ids else ""

    @Slot(str, "QStringList")
    def sendToPhone(self, device, paths):
        for p in paths:
            QProcess.startDetached("kdeconnect-cli", ["-d", device, "--share", p])
        self.jobFinished.emit("phone", True, f"{len(paths)}개를 휴대폰으로 보냈습니다")

    # ---------- 최근 항목 (freedesktop recently-used.xbel) ----------
    @Slot(int, result="QVariantList")
    def recent(self, limit):
        import xml.etree.ElementTree as ET
        f = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "recently-used.xbel"
        try:
            root = ET.parse(f).getroot()
        except (OSError, ET.ParseError):
            return []
        items = []
        for b in root.findall("bookmark"):
            href = b.get("href", "")
            if not href.startswith("file://"):
                continue
            path = to_local(href)
            if not os.path.isfile(path) or "/." in path:
                continue
            items.append((b.get("visited") or b.get("modified") or "", path))
        items.sort(reverse=True)
        out, seen = [], set()
        for _, path in items:
            if path in seen:
                continue
            seen.add(path)
            m = self.mime.mimeTypeForFile(path, QMimeDatabase.MatchMode.MatchExtension)
            out.append({"name": os.path.basename(path), "path": path, "icon": m.iconName(),
                        "image": m.name().startswith("image/"), "url": QUrl.fromLocalFile(path).toString()})
            if len(out) >= limit:
                break
        return out

    # ---------- 여러 개 이름 바꾸기 ----------
    @Slot("QStringList", str, str, str, result="QVariantList")
    def bulkRename(self, paths, mode, a, b):
        """mode=number: 'a (1).확장자'처럼 번호 (b는 시작 번호) · mode=replace: 이름의 a를 b로.
        바꾼 [원래, 새 경로] 목록을 돌려줌 (되돌리기용)"""
        done = []
        try:
            start = int(b) if mode == "number" and b.strip() else 1
        except ValueError:
            start = 1
        for i, p in enumerate(paths):
            src = Path(p)
            if mode == "number":
                base = a.strip() or "파일"
                suffix = "" if src.is_dir() else src.suffix
                new = f"{base} ({start + i}){suffix}"
            else:
                if not a:
                    continue
                new = src.name.replace(a, b)
            if not new or "/" in new or new == src.name:
                continue
            dst = src.with_name(new)
            if dst.exists():
                continue
            try:
                src.rename(dst)
                done.append([str(src), str(dst)])
            except OSError as err:
                _log(f"bulk rename {src}: {err!r}")
        return done

    # ---------- 휴지통 자동 비우기 ----------
    AUTOCLEAN = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "hiyori" / "trash-autoclean"

    @Slot(result=bool)
    def trashAutoClean(self):
        return self.AUTOCLEAN.exists()

    @Slot(bool)
    def setTrashAutoClean(self, on):
        if on:
            self.AUTOCLEAN.parent.mkdir(parents=True, exist_ok=True)
            self.AUTOCLEAN.write_text("30\n", encoding="utf-8")
        else:
            self.AUTOCLEAN.unlink(missing_ok=True)

    # ---------- 창 ----------
    @Slot(str, "QStringList")
    def newWindow(self, path, select):
        if self.manager:
            self.manager.open(path, list(select))

    @Slot(QObject)
    def closeWindow(self, window):
        if self.manager:
            self.manager.closed(window)

    # ---------- 새로 만들기 ----------
    @Slot(str, result=str)
    def newTextFile(self, parent):
        """'새 텍스트 문서.txt'를 만들고 이름을 돌려줌 (실패하면 빈 글)"""
        try:
            target = archive.unique(os.path.join(parent, "새 텍스트 문서.txt"))
            target.touch(exist_ok=False)
            return str(target)
        except OSError as err:
            _log(f"new text file: {err!r}")
            return ""

    # ---------- 되돌리기 도움 ----------
    @Slot("QStringList", result=int)
    def untrash(self, originals):
        """방금 휴지통으로 보낸 항목을 원래 경로로 되살림 (같은 원래 경로 중 가장 최근 것). 되살린 수"""
        want = set(originals)
        best = {}
        info = TRASH / "info"
        if not info.is_dir():
            return 0
        for ti in info.glob("*.trashinfo"):
            orig, when = None, ""
            try:
                for line in ti.read_text(encoding="utf-8").splitlines():
                    if line.startswith("Path="):
                        orig = urllib.parse.unquote(line[5:])
                    elif line.startswith("DeletionDate="):
                        when = line[13:]
            except OSError:
                continue
            if orig in want and (orig not in best or when > best[orig][0]):
                best[orig] = (when, ti.name[: -len(".trashinfo")])
        names = [v[1] for v in best.values()]
        failed = self.restore(names)
        return len(names) - (int(failed.split("개")[0]) if failed else 0)

    # ---------- 빠른 미리보기 ----------
    @Slot(str, result="QVariantMap")
    def peek(self, path):
        """스페이스 미리보기용: 종류(image · text · other)와 글 내용 앞부분, 자세한 정보"""
        m = self.mime.mimeTypeForFile(path)
        kind = "other"
        text = ""
        if m.name().startswith("image/"):
            kind = "image"
        elif m.inherits("text/plain"):
            kind = "text"
            try:
                with open(path, "rb") as f:
                    raw = f.read(64 * 1024)
                for enc in ("utf-8", "cp949"):
                    try:
                        text = raw.decode(enc)
                        break
                    except UnicodeDecodeError:
                        continue
                else:
                    text = raw.decode("utf-8", errors="replace")
            except OSError:
                kind = "other"
        try:
            st = os.stat(path)
            size, when = human_size(st.st_size), when_text(st.st_mtime)
        except OSError:
            size, when = "", ""
        return {"kind": kind, "text": text, "mime": m.comment() or m.name(), "icon": m.iconName(),
                "size": size, "when": when, "url": QUrl.fromLocalFile(path).toString()}

    # ---------- 다른 앱으로 열기 ----------
    def _desktop_dirs(self):
        dirs = [Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share")]
        dirs += [Path(d) for d in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if d]
        return [d / "applications" for d in dirs]

    def _read_desktop(self, f):
        e = {}
        try:
            in_main = False
            for line in f.read_text(encoding="utf-8", errors="replace").splitlines():
                line = line.strip()
                if line.startswith("["):
                    in_main = line == "[Desktop Entry]"
                    continue
                if in_main and "=" in line:
                    k, v = line.split("=", 1)
                    e.setdefault(k.strip(), v.strip())
        except OSError:
            pass
        return e

    @Slot(str, result="QVariantList")
    def appsFor(self, path):
        m = self.mime.mimeTypeForFile(path)
        wanted = [m.name()] + list(m.allAncestors())
        default = ""
        try:
            default = subprocess.run(["xdg-mime", "query", "default", m.name()], capture_output=True, text=True,
                                     check=False, timeout=5).stdout.strip()
        except (OSError, subprocess.TimeoutExpired):
            pass
        seen, apps = set(), []
        for d in self._desktop_dirs():
            if not d.is_dir():
                continue
            for f in sorted(d.rglob("*.desktop")):
                did = str(f.relative_to(d)).replace("/", "-")
                if did in seen:
                    continue
                seen.add(did)
                e = self._read_desktop(f)
                if e.get("Type") != "Application" or e.get("NoDisplay") == "true" or e.get("Hidden") == "true" or "Exec" not in e:
                    continue
                types = [t for t in e.get("MimeType", "").split(";") if t]
                rank = next((i for i, t in enumerate(wanted) if t in types), None)
                if rank is None:
                    continue
                apps.append({"id": did, "name": e.get("Name[ko]") or e.get("Name") or did,
                             "icon": e.get("Icon", "application-x-executable"), "default": did == default, "rank": rank})
        apps.sort(key=lambda a: (not a["default"], a["rank"], a["name"].casefold()))
        return apps

    @Slot(str, str, bool)
    def openWithApp(self, desktop_id, path, make_default):
        if make_default:
            m = self.mime.mimeTypeForFile(path)
            subprocess.run(["xdg-mime", "default", desktop_id, m.name()], check=False)
        # KDE 방식으로 실행 (실행 기록 · 시작 알림 포함). 실패하면 Exec 줄을 직접 풀어 실행
        if QProcess.startDetached("kioclient", ["exec", QUrl.fromLocalFile(path).toString(), desktop_id.removesuffix(".desktop")]):
            return
        for d in self._desktop_dirs():
            f = d / desktop_id
            if f.is_file():
                import shlex
                exec_line = self._read_desktop(f).get("Exec", "")
                args = []
                for tok in shlex.split(exec_line):
                    if tok in ("%f", "%F", "%u", "%U"):
                        args.append(path)
                    elif tok in ("@@", "@@u", "@@f") or (tok.startswith("%") and len(tok) == 2):
                        continue
                    else:
                        args.append(tok)
                if args:
                    QProcess.startDetached(args[0], args[1:])
                return

    @Slot(str)
    def watch(self, path):
        old = self.watcher.directories()
        if old:
            self.watcher.removePaths(old)
        if path and Path(path).is_dir():
            self.watcher.addPath(path)

    @Slot(result="QVariantMap")
    def computerInfo(self):
        c = self.computer
        try:
            return {"folders": c.folders(), "favorites": c.favorites(), "drives": c.drives()}
        except Exception as err:          # 목록 하나가 실패해도 창은 뜨게
            _log(f"computer info failed: {err!r}")
            return {"folders": [], "favorites": [], "drives": []}

    @Slot(result="QVariantList")
    def drivesOnly(self):
        try:
            return self.computer.drives()
        except Exception as err:
            _log(f"drives failed: {err!r}")
            return []

    # ---------- 즐겨찾기 ----------
    @Slot(str)
    def addFavorite(self, path):
        favs = self.computer.read_favs()
        if path and path not in favs:
            self.computer.write_favs(favs + [path])

    @Slot(str)
    def removeFavorite(self, path):
        self.computer.write_favs([p for p in self.computer.read_favs() if p != path])

    # ---------- 열기 ----------
    @Slot(str)
    def openFile(self, path):
        QDesktopServices.openUrl(QUrl.fromLocalFile(path))

    @Slot(str)
    def openTerminal(self, path):
        QProcess.startDetached("konsole", ["--workdir", path])

    @Slot(str)
    def openInDolphin(self, path):
        QProcess.startDetached("dolphin", ["--new-window", path])

    @Slot(str)
    def advancedProperties(self, path):
        # KDE의 자세한 속성 창 (소유자 · 그룹 · 세부 권한 등, 드물게 필요할 때만)
        QProcess.startDetached("kioclient", ["openProperties", QUrl.fromLocalFile(path).toString()])

    # ---------- 속성 창 (Properties.qml) ----------
    @Slot(str, result="QVariantMap")
    def props(self, path):
        import stat as st_mod
        p = Path(path)
        try:
            lst = os.lstat(path)
            st = os.stat(path)
        except OSError as err:
            return {"error": friendly(err)}
        is_dir = p.is_dir()
        m = None if is_dir else self.mime.mimeTypeForFile(path)
        fmt = lambda t: datetime.datetime.fromtimestamp(t).strftime("%Y. %m. %d. %H:%M") if t else ""
        born = 0
        try:
            born = int(subprocess.run(["stat", "-c", "%W", path], capture_output=True, text=True, timeout=3,
                                      check=False).stdout.strip() or 0)
        except (OSError, ValueError, subprocess.TimeoutExpired):
            pass
        mine = st.st_uid == os.getuid()
        default_name, default_icon = "", ""
        if not is_dir:
            apps = self.appsFor(path)
            d = next((a for a in apps if a["default"]), apps[0] if apps else None)
            if d:
                default_name, default_icon = d["name"], d["icon"]
        out = {
            "name": p.name or path, "path": path, "dir": is_dir, "parent": str(p.parent),
            "kind": "폴더" if is_dir else (m.comment() or m.name()),
            "icon": _special_icons().get(path, "folder") if is_dir else m.iconName(),
            "image": (m is not None and m.name().startswith("image/")), "url": QUrl.fromLocalFile(path).toString(),
            "size": "" if is_dir else f"{human_size(st.st_size)} ({st.st_size:,} 바이트)",
            "created": fmt(born), "modified": fmt(st.st_mtime), "accessed": fmt(st.st_atime),
            "readOnly": not (st.st_mode & st_mod.S_IWUSR),
            "executable": bool(st.st_mode & st_mod.S_IXUSR) and not is_dir,
            "mine": mine, "writableParent": os.access(str(p.parent), os.W_OK),
            "link": os.readlink(path) if st_mod.S_ISLNK(lst.st_mode) else "",
            "app": default_name, "appIcon": default_icon,
            "script": (not is_dir) and m is not None and (m.inherits("application/x-executable") or m.inherits("application/x-shellscript")
                                                           or m.name() in ("application/x-appimage", "application/vnd.appimage")),
        }
        return out

    @Slot(str, bool, result=str)
    def setReadOnly(self, path, on):
        """읽기 전용: 모든 쓰기 권한을 빼고, 풀면 내 쓰기 권한만 되돌림"""
        import stat as st_mod
        try:
            mode = os.stat(path).st_mode
            mode = mode & ~(st_mod.S_IWUSR | st_mod.S_IWGRP | st_mod.S_IWOTH) if on else mode | st_mod.S_IWUSR
            os.chmod(path, st_mod.S_IMODE(mode))
            return ""
        except OSError as err:
            return friendly(err)

    @Slot(str, bool, result=str)
    def setExecutable(self, path, on):
        """실행 허용: 읽을 수 있는 쪽(나 · 그룹 · 모두)에 실행 권한을 함께"""
        import stat as st_mod
        try:
            mode = st_mod.S_IMODE(os.stat(path).st_mode)
            if on:
                if mode & st_mod.S_IRUSR: mode |= st_mod.S_IXUSR
                if mode & st_mod.S_IRGRP: mode |= st_mod.S_IXGRP
                if mode & st_mod.S_IROTH: mode |= st_mod.S_IXOTH
            else:
                mode &= ~(st_mod.S_IXUSR | st_mod.S_IXGRP | st_mod.S_IXOTH)
            os.chmod(path, mode)
            return ""
        except OSError as err:
            return friendly(err)

    # ---------- 바꾸기 ----------
    @Slot(str, str, result=str)
    def makeDir(self, parent, name):
        name = name.strip()
        if not name or "/" in name:
            return "이름에 / 는 쓸 수 없습니다"
        target = Path(parent) / name
        if target.exists():
            return "같은 이름이 이미 있습니다"
        try:
            target.mkdir()
        except OSError as err:
            return friendly(err)
        return ""

    @Slot(str, str, result=str)
    def rename(self, path, new_name):
        new_name = new_name.strip()
        if not new_name or "/" in new_name:
            return "이름에 / 는 쓸 수 없습니다"
        src = Path(path)
        dst = src.with_name(new_name)
        if dst == src:
            return ""
        if dst.exists():
            return "같은 이름이 이미 있습니다"
        try:
            src.rename(dst)
        except OSError as err:
            return friendly(err)
        return ""

    def _kio(self, op, args, label):
        """kioclient로 작업 (진행 알림 · 같은 이름 처리 창은 KIO가 띄움). 끝나면 jobFinished"""
        p = QProcess(self)
        self.jobs.append(p)

        def done(code, _status):
            ok = code == 0
            err = bytes(p.readAllStandardError()).decode(errors="replace").strip()
            if not ok:
                _log(f"kioclient {op} failed ({code}): {err}")
            self.jobFinished.emit(op, ok, label if ok else "실패했습니다" + (f": {err.splitlines()[-1]}" if err else ""))
            self.jobs.remove(p)
            p.deleteLater()

        p.finished.connect(done)
        p.start("kioclient", args)

    @Slot("QStringList", str)
    def copy(self, paths, dest):
        if paths and dest:
            self._kio("copy", ["copy"] + [QUrl.fromLocalFile(x).toString() for x in paths] + [QUrl.fromLocalFile(dest).toString()],
                      f"{len(paths)}개 복사함")

    @Slot("QStringList", str)
    def move(self, paths, dest):
        paths = [x for x in paths if str(Path(x).parent) != dest]    # 같은 폴더로 옮기기는 건너뜀
        if paths and dest:
            self._kio("move", ["move"] + [QUrl.fromLocalFile(x).toString() for x in paths] + [QUrl.fromLocalFile(dest).toString()],
                      f"{len(paths)}개 옮김")

    @Slot("QStringList")
    def trash(self, paths):
        if paths:
            self._kio("trash", ["move"] + [QUrl.fromLocalFile(x).toString() for x in paths] + ["trash:/"],
                      f"{len(paths)}개를 휴지통으로 옮김")

    # ---------- 클립보드 (Dolphin과 주고받을 수 있게 KDE 방식 그대로) ----------
    @Slot("QStringList", bool)
    def setClipboard(self, paths, cut):
        md = QMimeData()
        md.setUrls([QUrl.fromLocalFile(x) for x in paths])
        md.setData("application/x-kde-cutselection", b"1" if cut else b"0")
        md.setText("\n".join(paths))
        self.app.clipboard().setMimeData(md)

    @Slot(result="QVariantMap")
    def clipboard(self):
        md = self.app.clipboard().mimeData()
        if md is None or not md.hasUrls():
            return {"paths": [], "cut": False}
        paths = [u.toLocalFile() for u in md.urls() if u.isLocalFile()]
        cut = bytes(md.data("application/x-kde-cutselection")).strip() == b"1"
        return {"paths": paths, "cut": cut}

    # ---------- 휴지통 ----------
    @Slot(result="QVariantList")
    def trashList(self):
        out = []
        files, info = TRASH / "files", TRASH / "info"
        if not files.is_dir():
            return out
        for e in sorted(files.iterdir(), key=lambda p: p.lstat().st_mtime, reverse=True):
            orig, when = "", ""
            ti = info / (e.name + ".trashinfo")
            try:
                for line in ti.read_text(encoding="utf-8").splitlines():
                    if line.startswith("Path="):
                        orig = urllib.parse.unquote(line[5:])
                    elif line.startswith("DeletionDate="):
                        when = when_text(datetime.datetime.fromisoformat(line[13:]).timestamp())
            except (OSError, ValueError):
                pass
            is_dir = e.is_dir()
            icon = "folder" if is_dir else self.mime.mimeTypeForFile(str(e), QMimeDatabase.MatchMode.MatchExtension).iconName()
            out.append({"name": e.name, "path": str(e), "orig": orig, "when": when, "dir": is_dir,
                        "icon": icon, "fallback": "folder" if is_dir else "text-x-generic"})
        return out

    @Slot("QStringList", result=str)
    def restore(self, names):
        """휴지통 항목을 원래 자리로. 그 자리에 같은 이름이 있으면 '(되살림)'을 붙임"""
        failed = 0
        for n in names:
            src = TRASH / "files" / n
            ti = TRASH / "info" / (n + ".trashinfo")
            orig = None
            try:
                for line in ti.read_text(encoding="utf-8").splitlines():
                    if line.startswith("Path="):
                        orig = Path(urllib.parse.unquote(line[5:]))
            except OSError:
                pass
            if orig is None:
                failed += 1
                continue
            if not orig.is_absolute():       # 다른 드라이브의 휴지통 규칙 (여기서는 홈 휴지통만 다룸)
                failed += 1
                continue
            dst = orig
            if dst.exists():
                dst = orig.with_name(f"{orig.stem} (되살림){orig.suffix}")
            try:
                dst.parent.mkdir(parents=True, exist_ok=True)
                shutil.move(str(src), str(dst))
                ti.unlink(missing_ok=True)
            except OSError as err:
                _log(f"restore {n} failed: {err!r}")
                failed += 1
        return "" if not failed else f"{failed}개는 되살리지 못했습니다"

    @Slot(result=str)
    def emptyTrash(self):
        for sub in ("files", "info"):
            d = TRASH / sub
            if not d.is_dir():
                continue
            for e in d.iterdir():
                try:
                    if e.is_dir() and not e.is_symlink():
                        shutil.rmtree(e)
                    else:
                        e.unlink()
                except OSError as err:
                    _log(f"empty trash: {e} {err!r}")
        try:
            (TRASH / "directorysizes").unlink(missing_ok=True)
        except OSError:
            pass
        return ""

    # ---------- 드라이브 ----------
    @Slot(str, result=str)
    def mount(self, device):
        """연결(마운트)하고 경로를 돌려줌. 실패하면 빈 글"""
        r = subprocess.run(["udisksctl", "mount", "-b", device], capture_output=True, text=True, check=False)
        out = r.stdout.strip()
        if " at " in out:
            return out.split(" at ", 1)[1].rstrip(".")
        return ""

    @Slot(str)
    def eject(self, disk):
        p = QProcess(self)
        self.jobs.append(p)

        def done(_code, _status):
            ok = bytes(p.readAllStandardOutput()).decode().strip() == "ok"
            self.jobFinished.emit("eject", ok, "이제 안전하게 뽑을 수 있습니다" if ok
                                  else "사용 중인 파일이 있어 꺼내지 못했습니다")
            self.jobs.remove(p)
            p.deleteLater()

        p.finished.connect(done)
        p.start("/usr/libexec/hiyori/computer", ["eject", disk])


@ClassInfo({"D-Bus Interface": "org.freedesktop.FileManager1"})
class FileManager1(QObject):
    """다른 앱의 '폴더에서 보기' 받기 (크롬 다운로드 등)"""

    def __init__(self, manager):
        super().__init__()
        self.manager = manager

    @Slot("QStringList", str)
    def ShowFolders(self, uris, _startup_id):
        for u in uris:
            self.manager.open(to_local(u), [])

    @Slot("QStringList", str)
    def ShowItems(self, uris, _startup_id):
        by_parent = {}
        for u in uris:
            p = to_local(u)
            by_parent.setdefault(str(Path(p).parent), []).append(p)
        for parent, items in by_parent.items():
            self.manager.open(parent, items)

    @Slot("QStringList", str)
    def ShowItemProperties(self, uris, _startup_id):
        # 히요리 속성 창으로: 그 파일을 골라 둔 창을 열고 속성 창을 띄움
        for u in uris:
            p = to_local(u)
            self.manager.open(str(Path(p).parent), [p], props=True)


@ClassInfo({"D-Bus Interface": "org.hiyori.Files"})
class FilesService(QObject):
    """두 번째로 실행된 hiyori-files가 창을 부탁하는 곳"""

    def __init__(self, manager):
        super().__init__()
        self.manager = manager

    @Slot("QStringList")
    def Open(self, args):
        path, select = start_args(args)
        self.manager.open(path, select)


class WindowManager(QObject):
    """창 여러 개를 한 프로세스에서. 마지막 창을 닫으면 5분 뒤 끝냄 (그 사이 새 창은 바로 뜸)"""

    LINGER_MS = 5 * 60 * 1000

    def __init__(self, app):
        super().__init__()
        self.app = app
        self.fs = Fs(app, self)
        self.engine = QQmlApplicationEngine()
        self.component = QQmlComponent(self.engine, QUrl.fromLocalFile(str(HERE / "qml" / "Main.qml")))
        if self.component.isError():
            for e in self.component.errors():
                _log(e.toString())
        self.windows = []
        self.linger = QTimer(self)
        self.linger.setSingleShot(True)
        self.linger.setInterval(self.LINGER_MS)
        self.linger.timeout.connect(app.quit)

    def open(self, path, select, props=False):
        self.linger.stop()
        win = self.component.createWithInitialProperties({"fs": self.fs, "startPath": path or "", "startSelect": select or [],
                                                          "startProps": bool(props)})
        if win is None:
            for e in self.component.errors():
                _log(e.toString())
            return
        self.windows.append(win)
        if hasattr(win, "requestActivate"):
            win.requestActivate()

    def closed(self, win):
        if win in self.windows:
            self.windows.remove(win)
            win.deleteLater()
        if not self.windows:
            self.linger.start()


def start_args(args):
    """명령줄 인자 → (열 폴더, 골라 둘 항목들)"""
    if not args:
        return "", []
    p = to_local(args[0])
    if Path(p).is_dir():
        return p, []
    if Path(p).exists():
        return str(Path(p).parent), [p]
    return "", []


def _notify(title, body):
    subprocess.run(["notify-send", "--app-name=Hiyori 탐색기", "--icon=hiyori-files", title, body], check=False)


def extract_cli(path):
    """창 없이 풀기: 암호가 필요하면 KDE 암호 창(kdialog)으로 물음"""
    password = ""
    for _ in range(3):
        try:
            out = archive.extract(path, password)
            _notify("압축을 풀었습니다", out)
            return 0
        except archive.NeedPassword as err:
            r = subprocess.run(["kdialog", "--title", "암호가 걸린 압축 파일", "--password",
                                ("암호가 틀렸습니다. 다시 입력하세요:" if err.wrong else "암호를 입력하세요:") + f"\n{os.path.basename(path)}"],
                               capture_output=True, text=True, check=False)
            if r.returncode != 0:
                return 1
            password = r.stdout.rstrip("\n")
        except Exception as err:
            _notify("압축을 풀지 못했습니다", f"{os.path.basename(path)}: {err}")
            return 1
    return 1


def main():
    def handler(_mode, _ctx, msg):
        _log(msg)
        print(msg, file=sys.stderr)

    qInstallMessageHandler(handler)
    app = QApplication(sys.argv)
    app.setApplicationName("hiyori-files")
    app.setApplicationDisplayName("Hiyori 탐색기")
    app.setOrganizationName("Hiyori")
    app.setDesktopFileName("org.hiyori.files")      # 독에서 이 앱의 이름 · 아이콘으로 묶이게
    app.setWindowIcon(QIcon.fromTheme("system-file-manager"))

    if len(sys.argv) > 2 and sys.argv[1] == "--extract":
        sys.exit(extract_cli(to_local(sys.argv[2])))

    service_only = "--service" in sys.argv[1:]
    args = [a for a in sys.argv[1:] if a != "--service"]

    bus = QDBusConnection.sessionBus()
    if bus.isConnected() and not bus.registerService("org.hiyori.Files"):
        # 이미 떠 있는 탐색기에 창을 부탁하고 끝냄 (새 창이 바로 뜸)
        if not service_only:
            msg = QDBusMessage.createMethodCall("org.hiyori.Files", "/org/hiyori/Files", "org.hiyori.Files", "Open")
            msg.setArguments([[str(Path(a).resolve()) if not a.startswith(("file://", "/")) and Path(a).exists() else a for a in args]])
            reply = bus.call(msg)
            if reply.type() != QDBusMessage.MessageType.ErrorMessage:
                sys.exit(0)
            _log(f"이미 떠 있는 탐색기에 부탁 실패: {reply.errorMessage()}")
        else:
            sys.exit(0)

    app.setQuitOnLastWindowClosed(False)
    manager = WindowManager(app)
    if manager.component.isError():
        sys.exit(1)
    if bus.isConnected():
        service = FilesService(manager)
        fm = FileManager1(manager)
        bus.registerObject("/org/hiyori/Files", service, QDBusConnection.RegisterOption.ExportAllSlots)
        bus.registerObject("/org/freedesktop/FileManager1", fm, QDBusConnection.RegisterOption.ExportAllSlots)
        if not bus.registerService("org.freedesktop.FileManager1"):
            _log("org.freedesktop.FileManager1 이름은 다른 앱이 쓰는 중 (Dolphin 등)")
        manager._keep = (service, fm)
    if service_only:
        manager.linger.start()       # D-Bus로만 깨어났으면 부탁이 없을 때 5분 뒤 끝냄
    else:
        path, select = start_args([a if a.startswith(("file://", "/")) else str(Path(a).resolve()) for a in args])
        manager.open(path, select)
    sys.exit(app.exec())


if __name__ == "__main__":
    main()
