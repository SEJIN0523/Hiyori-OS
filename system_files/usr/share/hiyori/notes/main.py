#!/usr/bin/env python3
"""Hiyori 메모 위젯 (org.hiyori.notes) — 바탕화면에 붙이는 포스트잇

- 메모 하나 = 글 파일 하나: 문서/메모/메모 2026-12-07 0530.txt (Hiyori 메모장 등 어떤 편집기로도 열림)
- 쓰는 즉시 자동 저장(0.8초 뒤), 다른 편집기에서 파일을 고치면 메모에도 반영
- 색 · 항상 위 · 크기 · 위치는 ~/.config/hiyori/notes.json에 기억. 열어 둔 메모는 로그인하면 다시 뜸
- Wayland에서는 앱이 창 위치를 정하거나 읽을 수 없어, 위치 기억 · 항상 위 · 작업 표시줄 숨김은 KWin 스크립트로 처리
  (스크립트가 메모 창을 옮기거나 크기를 바꾼 뒤 그 자리를 D-Bus로 이 앱에 알려 줌)

사용: hiyori-notes            열어 둔 메모를 보여 주고, 하나도 없으면 새 메모
      hiyori-notes --new      새 메모
      hiyori-notes --restore  로그인 때: 열어 둔 메모만 다시 띄움 (없으면 바로 끝남)
"""
import datetime
import json
import os
import secrets
import subprocess
import sys
import tempfile
from pathlib import Path

os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "org.kde.desktop")

from PySide6.QtCore import (ClassInfo, Property, QFileSystemWatcher, QObject, QTimer, QUrl, Signal, Slot,
                            qInstallMessageHandler)
from PySide6.QtDBus import QDBusConnection, QDBusInterface, QDBusMessage
from PySide6.QtGui import QIcon
from PySide6.QtQml import QQmlApplicationEngine, QQmlComponent
from PySide6.QtWidgets import QApplication

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from miyabi import tokens

HERE = Path(__file__).resolve().parent
HOME = Path.home()
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
META = CONFIG / "hiyori" / "notes.json"
AUTOSTART = CONFIG / "autostart" / "org.hiyori.notes.desktop"
STATE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "hiyori"
APP_ID = "org.hiyori.notes"
SCRIPT_NAME = "hiyori-notes-place"
COLORS = ["#FFF1A8", "#FFD3E0", "#CFE6FF", "#D9F2CF", "#E6DAFF"]   # 노랑 · 분홍 · 하늘 · 연두 · 보라


def _log(msg):
    try:
        STATE.mkdir(parents=True, exist_ok=True)
        with (STATE / "notes.log").open("a", encoding="utf-8") as f:
            f.write(f"{datetime.datetime.now():%F %T} {msg}\n")
    except OSError:
        pass


def notes_dir():
    try:
        out = subprocess.run(["xdg-user-dir", "DOCUMENTS"], capture_output=True, text=True).stdout.strip()
    except OSError:
        out = ""
    base = Path(out) if out and Path(out).is_dir() and Path(out) != HOME else HOME / "Documents"
    d = base / "메모"
    d.mkdir(parents=True, exist_ok=True)
    return d


class Note(QObject):
    textChanged = Signal()
    colorChanged = Signal()
    pinnedChanged = Signal()

    def __init__(self, app, nid, info):
        super().__init__()
        self.app = app
        self.nid = nid
        self.info = info                     # {"file", "color", "pinned", "geo", "open"}
        self._text = ""
        self._dirty = False
        self.window = None
        self.save_timer = QTimer(self, singleShot=True, interval=800, timeout=self.save)
        self.reload()

    @property
    def path(self):
        return Path(self.info["file"])

    def reload(self):
        try:
            self._text = self.path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            self._text = ""
        self.textChanged.emit()

    def _get_text(self):
        return self._text

    @Slot(str)
    def setText(self, t):
        if t == self._text:
            return
        self._text = t
        self._dirty = True
        self.save_timer.start()

    text = Property(str, _get_text, notify=textChanged)

    def _get_color(self):
        return self.info.get("color", COLORS[0])

    color = Property(str, _get_color, notify=colorChanged)

    def _get_pinned(self):
        return bool(self.info.get("pinned", False))

    pinned = Property(bool, _get_pinned, notify=pinnedChanged)

    def _get_id(self):
        return self.nid

    noteId = Property(str, _get_id, constant=True)

    def _get_title(self):
        return f"Hiyori 메모 · {self.nid}"

    title = Property(str, _get_title, constant=True)

    @Slot()
    def save(self):
        if not self._dirty:
            return
        try:
            self.app.ignore_change(self.path)
            tmp = self.path.with_suffix(".txt.hiyori-save")
            tmp.write_text(self._text, encoding="utf-8")
            os.replace(tmp, self.path)
            self._dirty = False
        except OSError as err:
            _log(f"save failed {self.path}: {err!r}")

    @Slot(str)
    def setColor(self, c):
        self.info["color"] = c
        self.colorChanged.emit()
        self.app.save_meta()

    @Slot()
    def togglePin(self):
        self.info["pinned"] = not self.info.get("pinned", False)
        self.pinnedChanged.emit()
        self.app.save_meta()
        self.app.run_place(only=self.nid)

    @Slot()
    def openInNotepad(self):
        self.save()
        subprocess.Popen(["hiyori-notepad", str(self.path)], start_new_session=True)

    @Slot()
    def showFolder(self):
        subprocess.Popen(["hiyori-files", str(self.path.parent)], start_new_session=True)

    @Slot()
    def close(self):
        """창만 닫음 (파일은 남음 · 다음에 '메모 모두 보기'로 다시 열 수 있음)"""
        self.save()
        self.info["open"] = False
        self.app.save_meta()
        self.app.drop_window(self)

    @Slot()
    def remove(self):
        """메모를 휴지통으로"""
        self.save_timer.stop()
        self._dirty = False
        if self.path.exists():
            r = subprocess.run(["kioclient", "move", str(self.path), "trash:/"], capture_output=True, check=False)
            if r.returncode != 0:
                subprocess.run(["gio", "trash", str(self.path)], capture_output=True, check=False)
        self.app.forget(self)


class NotesApp(QObject):
    def __init__(self, qapp):
        super().__init__()
        self.qapp = qapp
        self.dir = notes_dir()
        self.meta = {}
        try:
            self.meta = json.loads(META.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            pass
        self.notes = {}
        self.engine = QQmlApplicationEngine()
        self.engine.rootContext().setContextProperty("miyabiTokens", tokens())
        self.engine.warnings.connect(lambda ws: [_log(w.toString()) for w in ws])
        self.component = QQmlComponent(self.engine, QUrl.fromLocalFile(str(HERE / "qml" / "Note.qml")))
        if self.component.isError():
            for e in self.component.errors():
                _log(e.toString())
                print(e.toString(), file=sys.stderr)
        self.watcher = QFileSystemWatcher(self)
        self.watcher.fileChanged.connect(self.file_changed)
        self._ignore = {}
        self.place_timer = QTimer(self, singleShot=True, interval=400, timeout=self.run_place)

    # ----- 기록 -----
    def save_meta(self):
        data = {nid: n.info for nid, n in self.notes.items()}
        # 닫아 둔 메모 정보(색 등)도 남겨 둠
        for nid, info in self.meta.items():
            if nid not in data and Path(info.get("file", "")).exists():
                data[nid] = info
        self.meta = data
        try:
            META.parent.mkdir(parents=True, exist_ok=True)
            tmp = META.with_suffix(".tmp")
            tmp.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
            os.replace(tmp, META)
        except OSError as err:
            _log(f"meta save failed: {err!r}")
        self.update_autostart()

    def update_autostart(self):
        """열어 둔 메모가 있으면 로그인 때 다시 띄우기"""
        any_open = any(n.info.get("open") for n in self.notes.values())
        try:
            if any_open:
                AUTOSTART.parent.mkdir(parents=True, exist_ok=True)
                AUTOSTART.write_text("[Desktop Entry]\nType=Application\nName=Hiyori 메모\n"
                                     "Exec=hiyori-notes --restore\nIcon=hiyori-notes\nX-KDE-autostart-phase=2\n",
                                     encoding="utf-8")
            else:
                AUTOSTART.unlink(missing_ok=True)
        except OSError:
            pass

    # ----- 파일 감시 (다른 편집기에서 고친 내용 반영) -----
    def ignore_change(self, path):
        self._ignore[str(path)] = 2

    def file_changed(self, p):
        if self._ignore.get(p, 0) > 0:
            self._ignore[p] -= 1
        else:
            for n in self.notes.values():
                if str(n.path) == p and not n._dirty:
                    n.reload()
        if Path(p).exists() and p not in self.watcher.files():
            self.watcher.addPath(p)      # 저장 프로그램이 파일을 바꿔치기하면 감시가 풀리므로 다시

    # ----- 메모 -----
    def show_note(self, nid, info):
        if nid in self.notes:
            w = self.notes[nid].window
            if w:
                w.show(); w.raise_(); w.requestActivate()
            return
        info["open"] = True
        n = Note(self, nid, info)
        self.notes[nid] = n
        geo = info.get("geo") or [0, 0, 260, 240]
        w = self.component.createWithInitialProperties({"note": n, "app": self, "w0": geo[2], "h0": geo[3]})
        if w is None:
            _log("note window failed")
            return
        n.window = w
        if n.path.exists():
            self.watcher.addPath(str(n.path))
        self.place_timer.start()

    @Slot()
    def newNote(self):
        now = datetime.datetime.now()
        name = f"메모 {now:%Y-%m-%d %H%M}.txt"
        path = self.dir / name
        i = 2
        while path.exists():
            path = self.dir / f"메모 {now:%Y-%m-%d %H%M} ({i}).txt"
            i += 1
        path.write_text("", encoding="utf-8")
        used = [n.info.get("color") for n in self.notes.values()]
        color = next((c for c in COLORS if c not in used), COLORS[0])
        nid = secrets.token_hex(4)
        self.show_note(nid, {"file": str(path), "color": color, "pinned": False, "geo": None, "open": True})
        self.save_meta()

    @Slot()
    def showAll(self):
        """닫아 둔 메모까지 모두 다시 열기 (메뉴 '메모 모두 보기')"""
        for nid, info in list(self.meta.items()):
            if Path(info.get("file", "")).exists():
                self.show_note(nid, info)
        self.save_meta()

    def drop_window(self, n):
        if n.window:
            n.window.close()
            n.window.deleteLater()
            n.window = None
        self.notes.pop(n.nid, None)
        self.meta[n.nid] = n.info
        self.save_meta()
        self.quit_if_empty()

    def forget(self, n):
        if n.window:
            n.window.close()
            n.window.deleteLater()
            n.window = None
        self.notes.pop(n.nid, None)
        self.meta.pop(n.nid, None)
        self.save_meta()
        self.quit_if_empty()

    def quit_if_empty(self):
        if not self.notes:
            QTimer.singleShot(300, self.qapp.quit)

    @Slot(result="QStringList")
    def colors(self):
        return COLORS

    # ----- KWin: 위치 · 항상 위 · 작업 표시줄 -----
    @Slot(str, float, float, float, float)
    def Geometry(self, nid, x, y, w, h):
        """KWin 스크립트가 메모 창의 자리를 알려 줌 (옮기거나 크기를 바꾼 뒤)"""
        n = self.notes.get(nid)
        if n:
            n.info["geo"] = [int(x), int(y), int(w), int(h)]
            self.save_meta()

    def run_place(self, only=None):
        saved = {nid: {"geo": n.info.get("geo"), "pinned": bool(n.info.get("pinned"))}
                 for nid, n in self.notes.items() if only is None or nid == only}
        script = """
const saved = %s;
const firstTime = %s;
function idOf(w) {
    const m = (w.caption || "").match(/Hiyori 메모 · ([0-9a-f]+)/);
    return m ? m[1] : "";
}
function report(w, id) {
    const g = w.frameGeometry;
    callDBus("org.hiyori.Notes", "/org/hiyori/Notes", "org.hiyori.Notes", "Geometry", id, g.x, g.y, g.width, g.height);
}
for (const w of workspace.windowList()) {
    const id = idOf(w);
    if (!id || !(id in saved)) continue;
    const s = saved[id];
    try { w.keepAbove = s.pinned; } catch (e) {}
    try { w.skipTaskbar = true; w.skipSwitcher = true; w.skipPager = true; } catch (e) {}
    if (firstTime) {
        if (s.geo) w.frameGeometry = { x: s.geo[0], y: s.geo[1], width: s.geo[2], height: s.geo[3] };
        if (!w.hiyoriHooked) {
            w.hiyoriHooked = true;
            w.interactiveMoveResizeFinished.connect(function () { report(w, id); });
        }
        if (!s.geo) report(w, id);
    }
}
""" % (json.dumps(saved), "false" if only else "true")
        try:
            fd, path = tempfile.mkstemp(prefix="hiyori-notes-", suffix=".js")
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                f.write(script)
            name = SCRIPT_NAME + ("-" + only if only else "")
            kwin = QDBusInterface("org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting", QDBusConnection.sessionBus())
            kwin.call("unloadScript", name)
            reply = kwin.call("loadScript", path, name)
            args = reply.arguments()
            if reply.type() == QDBusMessage.MessageType.ErrorMessage or not args:
                _log(f"kwin loadScript failed: {reply.errorMessage()}")
                return
            sid = int(args[0])
            for obj in (f"/Scripting/Script{sid}", f"/{sid}"):
                r = QDBusInterface("org.kde.KWin", obj, "org.kde.kwin.Script", QDBusConnection.sessionBus()).call("run")
                if r.type() != QDBusMessage.MessageType.ErrorMessage:
                    break
            # 옮김 신호를 받는 스크립트는 남겨 두고(끝낼 때 내림), 한 번짜리는 바로 내림
            if only:
                QTimer.singleShot(1000, lambda: kwin.call("unloadScript", name))
            QTimer.singleShot(1500, lambda: os.path.exists(path) and os.unlink(path))
        except Exception as err:
            _log(f"place failed: {err!r}")

    def shutdown(self):
        for n in self.notes.values():
            n.save()
        try:
            QDBusInterface("org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting",
                           QDBusConnection.sessionBus()).call("unloadScript", SCRIPT_NAME)
        except Exception:
            pass


@ClassInfo({"D-Bus Interface": "org.hiyori.Notes"})
class Service(QObject):
    def __init__(self, app):
        super().__init__()
        self.app = app

    @Slot()
    def NewNote(self):
        self.app.newNote()

    @Slot()
    def ShowAll(self):
        self.app.showAll()
        if not self.app.notes:
            self.app.newNote()

    @Slot(str, float, float, float, float)
    def Geometry(self, nid, x, y, w, h):
        self.app.Geometry(nid, x, y, w, h)


def main():
    def handler(_mode, _ctx, msg):
        _log(msg)

    qInstallMessageHandler(handler)
    qapp = QApplication(sys.argv)
    qapp.setApplicationName("hiyori-notes")
    qapp.setApplicationDisplayName("Hiyori 메모")
    qapp.setOrganizationName("Hiyori")
    qapp.setDesktopFileName(APP_ID)
    qapp.setWindowIcon(QIcon.fromTheme("hiyori-notes", QIcon.fromTheme("knotes")))
    qapp.setQuitOnLastWindowClosed(False)
    args = sys.argv[1:]

    bus = QDBusConnection.sessionBus()
    if bus.isConnected() and not bus.registerService("org.hiyori.Notes"):
        if "--restore" not in args:
            method = "NewNote" if "--new" in args else "ShowAll"
            bus.call(QDBusMessage.createMethodCall("org.hiyori.Notes", "/org/hiyori/Notes", "org.hiyori.Notes", method))
        sys.exit(0)

    app = NotesApp(qapp)
    service = Service(app)
    if bus.isConnected():
        bus.registerObject("/org/hiyori/Notes", service, QDBusConnection.RegisterOption.ExportAllSlots)
    qapp.aboutToQuit.connect(app.shutdown)

    opened = [(nid, info) for nid, info in app.meta.items()
              if info.get("open") and Path(info.get("file", "")).exists()]
    if "--restore" in args and not opened:
        app.update_autostart()
        sys.exit(0)
    for nid, info in opened:
        app.show_note(nid, info)
    if "--new" in args or not opened:
        app.newNote()
    sys.exit(qapp.exec())


if __name__ == "__main__":
    main()
