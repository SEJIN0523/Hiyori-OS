#!/usr/bin/env python3
"""Hiyori 메모장 (org.hiyori.notepad)

윈도우 메모장처럼 가벼운 글 편집기. 글 상자는 큰 파일에도 빠른 QPlainTextEdit.
- 한글 인코딩 자동 인식: BOM(UTF-8 · UTF-16) → UTF-8 → CP949(EUC-KR) 순서. 저장은 연 인코딩 · 줄바꿈(LF/CRLF) 그대로
- 찾기(Ctrl+F) · 바꾸기(Ctrl+H) · 줄로 이동(Ctrl+G) · 날짜 · 시간 넣기(F5)
- 자동 줄바꿈 · 글자 크기(Ctrl+휠, Ctrl+= / Ctrl+-) · 고정폭 글꼴 · 상태 줄(줄 · 칸 · 글자 수 · 인코딩)
- 최근 파일 10개, 끌어다 놓아 열기, 저장 안 한 내용이 있으면 닫기 전에 물어봄

사용: hiyori-notepad [파일 ...]   (파일마다 창 하나)
설정: ~/.config/Hiyori/notepad.conf

창 테두리(2026-12-09, 코카게 첫 시안): 제목 표시줄 없이 한 줄 머리 = 메뉴(파일 · 편집 · 보기) · 파일 이름 · 동그라미 셋.
머리의 빈 곳을 끌면 이동, 두 번 누르면 최대화. 창 둘레 4px 띠로 크기 조절.
(투명 창 + 둥근 모서리는 Plasma Wayland에서 머리가 사라져서 쓰지 않음: 불투명한 네모 창 + 1px 테두리)
"""
import datetime
import os
import sys
from pathlib import Path

from PySide6.QtCore import QEvent, QPointF, QRectF, QSettings, Qt, QTimer, QUrl
from PySide6.QtGui import (QAction, QColor, QFont, QFontDatabase, QIcon, QKeySequence, QPainter, QPalette, QPen,
                           QTextCursor, QTextDocument)
from PySide6.QtWidgets import (QAbstractButton, QApplication, QCheckBox, QFileDialog, QHBoxLayout, QInputDialog, QLabel,
                               QLineEdit, QMainWindow, QMenuBar, QMessageBox, QPlainTextEdit, QPushButton, QToolButton,
                               QVBoxLayout, QWidget)

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from miyabi import tokens, window_surface

APP_ID = "org.hiyori.notepad"
BIG = 20 * 1024 * 1024          # 이보다 큰 파일은 읽기 전용으로 열지 물어봄
ENCODINGS = [("UTF-8", "utf-8"), ("UTF-8 (BOM)", "utf-8-sig"), ("CP949 (EUC-KR)", "cp949"),
             ("UTF-16 LE", "utf-16-le"), ("UTF-16 BE", "utf-16-be")]
WINDOWS = []


def detect(raw):
    """(글, 인코딩 이름) — BOM이 있으면 그것, 없으면 UTF-8, 안 되면 CP949, 그래도 안 되면 UTF-8(깨진 글자는 대체)"""
    if raw.startswith(b"\xef\xbb\xbf"):
        return raw[3:].decode("utf-8", "replace"), "utf-8-sig"
    if raw.startswith(b"\xff\xfe"):
        return raw[2:].decode("utf-16-le", "replace"), "utf-16-le"
    if raw.startswith(b"\xfe\xff"):
        return raw[2:].decode("utf-16-be", "replace"), "utf-16-be"
    try:
        return raw.decode("utf-8"), "utf-8"
    except UnicodeDecodeError:
        pass
    try:
        return raw.decode("cp949"), "cp949"
    except UnicodeDecodeError:
        return raw.decode("utf-8", "replace"), "utf-8"


def enc_label(enc):
    return next((n for n, e in ENCODINGS if e == enc), enc)


class Editor(QPlainTextEdit):
    """Ctrl+휠로 글자 크기, 파일을 끌어다 놓으면 열기"""

    def __init__(self, win):
        super().__init__()
        self.win = win
        self.setAcceptDrops(True)

    def wheelEvent(self, e):
        if e.modifiers() & Qt.ControlModifier:
            self.win.zoom(1 if e.angleDelta().y() > 0 else -1)
            return
        super().wheelEvent(e)

    def dragEnterEvent(self, e):
        if e.mimeData().hasUrls():
            e.acceptProposedAction()
        else:
            super().dragEnterEvent(e)

    def dragMoveEvent(self, e):
        if e.mimeData().hasUrls():
            e.acceptProposedAction()
        else:
            super().dragMoveEvent(e)

    def dropEvent(self, e):
        if e.mimeData().hasUrls():
            for u in e.mimeData().urls():
                if u.isLocalFile():
                    self.win.open_path(u.toLocalFile(), in_new=True)
            e.acceptProposedAction()
        else:
            super().dropEvent(e)


class FindBar(QWidget):
    """아래쪽 찾기 · 바꾸기 줄"""

    def __init__(self, win):
        super().__init__()
        self.win = win
        lay = QVBoxLayout(self)
        lay.setContentsMargins(8, 4, 8, 6)
        lay.setSpacing(4)
        row1 = QHBoxLayout()
        self.find = QLineEdit(placeholderText="찾을 글")
        self.find.returnPressed.connect(lambda: self.next(False))
        self.find.textChanged.connect(lambda: self.next(False, from_start=True))
        self.case = QCheckBox("대소문자 구분")
        prev = QPushButton("이전", clicked=lambda: self.next(True))
        nxt = QPushButton("다음", clicked=lambda: self.next(False))
        close = QToolButton(icon=QIcon.fromTheme("window-close"), autoRaise=True, clicked=self.hide_bar)
        self.status = QLabel()
        for w in (self.find, prev, nxt, self.case, self.status):
            row1.addWidget(w)
        row1.addStretch(1)
        row1.addWidget(close)
        row2 = QHBoxLayout()
        self.repl = QLineEdit(placeholderText="바꿀 글")
        self.repl.returnPressed.connect(self.replace_one)
        one = QPushButton("바꾸기", clicked=self.replace_one)
        allb = QPushButton("모두 바꾸기", clicked=self.replace_all)
        for w in (self.repl, one, allb):
            row2.addWidget(w)
        row2.addStretch(1)
        self.row2 = QWidget()
        self.row2.setLayout(row2)
        row2.setContentsMargins(0, 0, 0, 0)
        lay.addLayout(row1)
        lay.addWidget(self.row2)
        self.hide()

    def open(self, replace=False):
        sel = self.win.edit.textCursor().selectedText()
        if sel and " " not in sel:
            self.find.setText(sel)
        self.row2.setVisible(replace)
        self.show()
        (self.repl if replace and self.find.text() else self.find).setFocus()
        self.find.selectAll()

    def hide_bar(self):
        self.hide()
        self.win.edit.setFocus()

    def flags(self, back=False):
        f = QTextDocument.FindFlag(0)
        if back:
            f |= QTextDocument.FindBackward
        if self.case.isChecked():
            f |= QTextDocument.FindCaseSensitively
        return f

    def next(self, back, from_start=False):
        text = self.find.text()
        ed = self.win.edit
        if not text:
            self.status.setText("")
            return False
        if from_start:
            c = ed.textCursor()
            c.setPosition(c.selectionStart())
            ed.setTextCursor(c)
        if ed.find(text, self.flags(back)):
            self.status.setText("")
            return True
        # 끝까지 갔으면 처음(또는 끝)부터 다시
        c = ed.textCursor()
        c.movePosition(QTextCursor.End if back else QTextCursor.Start)
        ed.setTextCursor(c)
        if ed.find(text, self.flags(back)):
            self.status.setText("처음부터 다시 찾음" if not back else "끝에서부터 다시 찾음")
            return True
        self.status.setText("찾지 못했습니다")
        return False

    def replace_one(self):
        ed = self.win.edit
        c = ed.textCursor()
        same = (c.selectedText() == self.find.text()) if self.case.isChecked() else \
            (c.selectedText().lower() == self.find.text().lower())
        if c.hasSelection() and same:
            c.insertText(self.repl.text())
        self.next(False)

    def replace_all(self):
        text = self.find.text()
        if not text:
            return
        ed = self.win.edit
        c = ed.textCursor()
        c.beginEditBlock()          # 한 번에 되돌릴 수 있게
        cur = QTextCursor(ed.document())
        n = 0
        while True:
            cur = ed.document().find(text, cur, self.flags())
            if cur.isNull():
                break
            cur.insertText(self.repl.text())
            n += 1
        c.endEditBlock()
        self.status.setText(f"{n}곳을 바꿨습니다")


EDGE = 4          # 크기 조절 띠 (창 바탕색)


class CircleButton(QAbstractButton):
    """창 단추: 작은 동그라미. 마우스를 올리면 안에 표시(— □ ×). 닫기는 강조색."""

    def __init__(self, kind, tip, parent=None):
        super().__init__(parent)
        self.kind = kind
        self.setToolTip(tip)
        self.setAccessibleName(tip)
        target = tokens()["size"]["windowTarget"]
        self.setFixedSize(target, target)
        self.setFocusPolicy(Qt.StrongFocus)
        self.setCursor(Qt.PointingHandCursor)
        self.setAttribute(Qt.WA_Hover)

    def paintEvent(self, _):
        p = QPainter(self)
        p.setRenderHint(QPainter.Antialiasing)
        pal = self.palette()
        d = 12
        r = QRectF((self.width() - d) / 2, (self.height() - d) / 2, d, d)
        hover = self.underMouse() or self.hasFocus()
        if self.kind == "close":
            c = QColor(pal.highlight().color())
            mark = QColor(pal.highlightedText().color())
        else:
            c = QColor(pal.windowText().color())
            c.setAlphaF(0.3 if hover else 0.18)
            mark = QColor(pal.windowText().color())
        if not self.window().isActiveWindow() and not hover:
            c.setAlphaF(c.alphaF() * 0.55)
        p.setPen(Qt.NoPen)
        p.setBrush(c)
        p.drawEllipse(r)
        if self.hasFocus():
            p.setPen(QPen(pal.highlight().color(), tokens()["size"]["focus"]))
            p.setBrush(Qt.NoBrush)
            p.drawRoundedRect(QRectF(self.rect()).adjusted(2, 2, -2, -2), 6, 6)
        if hover:
            p.setPen(QPen(mark, 1.3, Qt.SolidLine, Qt.RoundCap))
            p.setBrush(Qt.NoBrush)
            cx, cy, k = r.center().x(), r.center().y(), 2.6
            if self.kind == "min":
                p.drawLine(QPointF(cx - k, cy), QPointF(cx + k, cy))
            elif self.kind == "max":
                p.drawRect(QRectF(cx - k, cy - k, 2 * k, 2 * k))
            else:
                p.drawLine(QPointF(cx - k, cy - k), QPointF(cx + k, cy + k))
                p.drawLine(QPointF(cx - k, cy + k), QPointF(cx + k, cy - k))


class TitleBar(QWidget):
    """한 줄 머리: 메뉴 · (가운데) 파일 이름 + "메모장" · 동그라미 셋. 빈 곳을 끌면 창 이동, 두 번 누르면 최대화."""

    def __init__(self, win, menubar):
        super().__init__(win)
        self.win = win
        self.press = None
        self.setMinimumHeight(tokens()["size"]["toolbar"])
        h = QHBoxLayout(self)
        h.setContentsMargins(12, 4, 12, 4)
        h.setSpacing(4)
        menubar.setNativeMenuBar(False)
        menubar.setStyleSheet("QMenuBar { background: transparent; }")
        h.addWidget(menubar)
        h.addStretch(1)
        self.name = QLabel()
        f = self.name.font()
        f.setWeight(QFont.DemiBold)
        self.name.setFont(f)
        self.app = QLabel("메모장")
        h.addWidget(self.name)
        h.addWidget(self.app)
        h.addStretch(1)
        for kind, tip, slot in (("min", "내리기", win.showMinimized), ("max", "최대화", win.toggle_max), ("close", "닫기", win.close)):
            b = CircleButton(kind, tip, self)
            b.clicked.connect(slot)
            h.addWidget(b)

    def paintEvent(self, _):
        painter = QPainter(self)
        palette = self.palette()
        painter.fillRect(self.rect(), window_surface(palette))
        border = palette.color(QPalette.WindowText)
        border.setAlphaF(0.20)
        painter.setPen(border)
        painter.drawLine(0, self.height() - 1, self.width(), self.height() - 1)

    def mousePressEvent(self, e):
        if e.button() == Qt.LeftButton:
            self.press = e.position()

    def mouseMoveEvent(self, e):
        if self.press is not None and (e.position() - self.press).manhattanLength() > 6:
            self.press = None
            self.win.windowHandle().startSystemMove()

    def mouseReleaseEvent(self, _):
        self.press = None

    def mouseDoubleClickEvent(self, e):
        if e.button() == Qt.LeftButton:
            self.win.toggle_max()


class Window(QMainWindow):
    def __init__(self, path=None):
        super().__init__()
        self.setWindowFlags(Qt.Window | Qt.FramelessWindowHint)
        self.setMouseTracking(True)
        self.menu_bar = QMenuBar()
        self.titlebar = TitleBar(self, self.menu_bar)
        self.apply_frame()
        self.settings = QSettings("Hiyori", "notepad")
        self.path = None
        self.encoding = "utf-8"
        self.crlf = False
        self.readonly = False
        self.setWindowIcon(QIcon.fromTheme("hiyori-notepad", QIcon.fromTheme("accessories-text-editor")))

        self.edit = Editor(self)
        self.edit.setFrameShape(QPlainTextEdit.NoFrame)
        self.edit.document().modificationChanged.connect(self.update_title)
        self.edit.cursorPositionChanged.connect(self.update_status)
        self.edit.textChanged.connect(self.count_later)
        self.findbar = FindBar(self)
        central = QWidget()
        v = QVBoxLayout(central)
        v.setContentsMargins(0, 0, 0, 0)
        v.setSpacing(0)
        v.addWidget(self.titlebar)          # 창 머리는 본문 맨 위에 (메뉴 위젯 자리를 쓰지 않음)
        v.addWidget(self.edit, 1)
        v.addWidget(self.findbar)
        self.setCentralWidget(central)

        self.pos_label = QLabel()
        self.count_label = QLabel()
        self.enc_label = QLabel()
        for w in (self.pos_label, self.count_label, self.enc_label):
            w.setContentsMargins(8, 0, 8, 0)
            self.statusBar().addPermanentWidget(w)
        self.count_timer = QTimer(self, singleShot=True, interval=300, timeout=self.update_count)

        self.build_menus()
        self.apply_settings()
        size = self.settings.value("size")
        if size is not None and hasattr(size, "width") and size.width() > 200:
            self.resize(size)
        else:
            self.resize(820, 600)
        if path:
            self.load(path)
        self.update_title()
        self.update_status()
        self.update_count()
        self.edit.setFocus(Qt.OtherFocusReason)

    # ---------- 메뉴 ----------
    def act(self, menu, text, slot, keys=None, icon=None, checkable=False):
        a = QAction(text, self)
        if icon:
            a.setIcon(QIcon.fromTheme(icon))
        if keys is not None:
            if isinstance(keys, list):
                a.setShortcuts(keys)
            else:
                a.setShortcuts(keys)        # QKeySequence.StandardKey (Ctrl+S 등 KDE 설정을 따름)
        a.setCheckable(checkable)
        a.triggered.connect(slot)
        menu.addAction(a)
        return a

    def build_menus(self):
        mb = self.menu_bar
        f = mb.addMenu("파일(&F)")
        self.act(f, "새로 만들기", lambda: new_window(), QKeySequence.New, "document-new")
        self.act(f, "열기…", self.open_dialog, QKeySequence.Open, "document-open")
        self.recent_menu = f.addMenu(QIcon.fromTheme("document-open-recent"), "최근 파일")
        self.recent_menu.aboutToShow.connect(self.fill_recent)
        f.addSeparator()
        self.act(f, "저장", self.save, QKeySequence.Save, "document-save")
        self.act(f, "다른 이름으로 저장…", self.save_as, QKeySequence.SaveAs, "document-save-as")
        enc = f.addMenu("인코딩")
        self.enc_actions = {}
        reopen = enc.addMenu("이 인코딩으로 다시 열기")
        for name, e in ENCODINGS:
            reopen.addAction(name, lambda e=e: self.reload_as(e))
        enc.addSeparator()
        save_enc = enc.addMenu("저장할 인코딩")
        for name, e in ENCODINGS:
            a = save_enc.addAction(name, lambda e=e: self.set_save_encoding(e))
            a.setCheckable(True)
            self.enc_actions[e] = a
        self.crlf_act = enc.addAction("윈도우 줄바꿈(CRLF)으로 저장")
        self.crlf_act.setCheckable(True)
        self.crlf_act.toggled.connect(self.set_crlf)
        f.addSeparator()
        self.act(f, "폴더에서 보기", self.show_in_folder, None, "folder-open")
        f.addSeparator()
        self.act(f, "닫기", self.close, QKeySequence.Close, "window-close")

        e = mb.addMenu("편집(&E)")
        self.act(e, "되돌리기", self.edit.undo, QKeySequence.Undo, "edit-undo")
        self.act(e, "다시 하기", self.edit.redo, QKeySequence.Redo, "edit-redo")
        e.addSeparator()
        self.act(e, "잘라내기", self.edit.cut, QKeySequence.Cut, "edit-cut")
        self.act(e, "복사", self.edit.copy, QKeySequence.Copy, "edit-copy")
        self.act(e, "붙여넣기", self.edit.paste, QKeySequence.Paste, "edit-paste")
        self.act(e, "모두 고르기", self.edit.selectAll, QKeySequence.SelectAll, "edit-select-all")
        e.addSeparator()
        self.act(e, "찾기…", lambda: self.findbar.open(False), QKeySequence.Find, "edit-find")
        self.act(e, "다음 찾기", lambda: self.findbar.next(False), [QKeySequence("F3")])
        self.act(e, "이전 찾기", lambda: self.findbar.next(True), [QKeySequence("Shift+F3")])
        self.act(e, "바꾸기…", lambda: self.findbar.open(True), [QKeySequence("Ctrl+H")], "edit-find-replace")
        self.act(e, "줄로 이동…", self.goto_line, [QKeySequence("Ctrl+G")], "go-jump")
        e.addSeparator()
        self.act(e, "날짜 · 시간 넣기", self.insert_time, [QKeySequence("F5")], "view-calendar-day")

        v = mb.addMenu("보기(&V)")
        self.wrap_act = self.act(v, "자동 줄바꿈", self.set_wrap, None, checkable=True)
        self.mono_act = self.act(v, "고정폭 글꼴", self.set_mono, None, checkable=True)
        v.addSeparator()
        self.act(v, "글자 크게", lambda: self.zoom(1), [QKeySequence(QKeySequence.ZoomIn), QKeySequence("Ctrl+=")], "zoom-in")
        self.act(v, "글자 작게", lambda: self.zoom(-1), QKeySequence.ZoomOut, "zoom-out")
        self.act(v, "글자 크기 원래대로", lambda: self.zoom(0), [QKeySequence("Ctrl+0")], "zoom-original")
        v.addSeparator()
        self.status_act = self.act(v, "상태 표시줄", self.set_statusbar, None, checkable=True)

    # ---------- 설정 ----------
    def apply_settings(self):
        s = self.settings
        wrap = s.value("wrap", True, type=bool)
        mono = s.value("mono", False, type=bool)
        self.size_delta = s.value("zoom", 0, type=int)
        status = s.value("statusbar", True, type=bool)
        self.wrap_act.setChecked(wrap)
        self.mono_act.setChecked(mono)
        self.status_act.setChecked(status)
        self.edit.setLineWrapMode(QPlainTextEdit.WidgetWidth if wrap else QPlainTextEdit.NoWrap)
        self.statusBar().setVisible(status)
        self.apply_font()

    def apply_font(self):
        mono = self.mono_act.isChecked()
        font = QFontDatabase.systemFont(QFontDatabase.FixedFont) if mono else QFont(QApplication.font())
        base = font.pointSizeF() if font.pointSizeF() > 0 else 10
        font.setPointSizeF(max(6.0, base + 1 + self.size_delta))
        self.edit.setFont(font)
        self.edit.setTabStopDistance(self.edit.fontMetrics().horizontalAdvance(" ") * 4)

    def set_wrap(self, on):
        self.settings.setValue("wrap", on)
        self.edit.setLineWrapMode(QPlainTextEdit.WidgetWidth if on else QPlainTextEdit.NoWrap)

    def set_mono(self, on):
        self.settings.setValue("mono", on)
        self.apply_font()

    def set_statusbar(self, on):
        self.settings.setValue("statusbar", on)
        self.statusBar().setVisible(on)

    def zoom(self, step):
        self.size_delta = 0 if step == 0 else max(-6, min(30, self.size_delta + step))
        self.settings.setValue("zoom", self.size_delta)
        self.apply_font()

    # ---------- 파일 ----------
    def load(self, path):
        p = Path(path)
        try:
            size = p.stat().st_size
        except OSError as err:
            QMessageBox.warning(self, "열 수 없음", f"{p.name}\n{err.strerror}")
            return False
        if size > BIG:
            r = QMessageBox.question(self, "큰 파일", f"{p.name}은(는) {size / 1048576:.0f}MB로 큽니다.\n읽기 전용으로 열까요?")
            if r != QMessageBox.Yes:
                return False
            self.readonly = True
        try:
            raw = p.read_bytes()
        except OSError as err:
            QMessageBox.warning(self, "열 수 없음", f"{p.name}\n{err.strerror}")
            return False
        if b"\x00" in raw[:8192] and not raw.startswith((b"\xff\xfe", b"\xfe\xff")):
            r = QMessageBox.question(self, "글 파일이 아닌 것 같음", f"{p.name}은(는) 글 파일이 아닌 것 같습니다.\n그래도 열까요?")
            if r != QMessageBox.Yes:
                return False
        text, enc = detect(raw)
        self.crlf = "\r\n" in text[:65536]
        text = text.replace("\r\n", "\n")
        self.path = str(p.resolve())
        self.encoding = enc
        self.edit.setPlainText(text)
        self.edit.document().setModified(False)
        if not os.access(self.path, os.W_OK):
            self.readonly = True
        self.edit.setReadOnly(self.readonly)
        self.sync_enc_menu()
        add_recent(self.path)
        self.update_title()
        self.update_status()
        return True

    def reload_as(self, enc):
        if not self.path:
            self.set_save_encoding(enc)
            return
        if self.edit.document().isModified() and not self.ask_discard("다른 인코딩으로 다시 열면 저장하지 않은 내용이 사라집니다."):
            return
        raw = Path(self.path).read_bytes()
        if enc == "utf-8-sig" and raw.startswith(b"\xef\xbb\xbf"):
            raw = raw[3:]
        text = raw.decode(enc, "replace").replace("\r\n", "\n")
        self.encoding = enc
        self.edit.setPlainText(text)
        self.edit.document().setModified(False)
        self.sync_enc_menu()
        self.update_status()

    def set_save_encoding(self, enc):
        self.encoding = enc
        self.sync_enc_menu()
        self.edit.document().setModified(True)
        self.update_status()

    def set_crlf(self, on):
        if on != self.crlf:
            self.crlf = on
            self.edit.document().setModified(True)
            self.update_status()

    def sync_enc_menu(self):
        for e, a in self.enc_actions.items():
            a.setChecked(e == self.encoding)
        self.crlf_act.blockSignals(True)
        self.crlf_act.setChecked(self.crlf)
        self.crlf_act.blockSignals(False)

    def write(self, path):
        text = self.edit.toPlainText()
        if self.crlf:
            text = text.replace("\n", "\r\n")
        try:
            data = text.encode(self.encoding)
        except UnicodeEncodeError:
            r = QMessageBox.question(self, "인코딩", f"{enc_label(self.encoding)}로는 저장할 수 없는 글자가 있습니다.\nUTF-8로 바꿔 저장할까요?")
            if r != QMessageBox.Yes:
                return False
            self.encoding = "utf-8"
            self.sync_enc_menu()
            data = text.encode("utf-8")
        if self.encoding.startswith("utf-16"):
            data = (b"\xff\xfe" if self.encoding.endswith("le") else b"\xfe\xff") + data
        tmp = path + ".hiyori-save"
        try:
            with open(tmp, "wb") as f:
                f.write(data)
                f.flush()
                os.fsync(f.fileno())
            if os.path.exists(path):
                try:
                    os.chmod(tmp, os.stat(path).st_mode & 0o7777)
                except OSError:
                    pass
            os.replace(tmp, path)       # 저장 중에 꺼져도 원래 파일이 깨지지 않게
        except OSError as err:
            try:
                os.unlink(tmp)
            except OSError:
                pass
            QMessageBox.warning(self, "저장하지 못함", f"{Path(path).name}\n{err.strerror}")
            return False
        self.path = str(Path(path).resolve())
        self.readonly = False
        self.edit.setReadOnly(False)
        self.edit.document().setModified(False)
        add_recent(self.path)
        self.statusBar().showMessage("저장했습니다", 2000)
        self.update_title()
        return True

    def save(self):
        if self.readonly or not self.path:
            return self.save_as()
        return self.write(self.path)

    def save_as(self):
        start = self.path or str(Path(docs_dir()) / (self.suggest_name() + ".txt"))
        path, _ = QFileDialog.getSaveFileName(self, "다른 이름으로 저장", start, "글 파일 (*.txt);;모든 파일 (*)")
        if not path:
            return False
        return self.write(path)

    def suggest_name(self):
        first = self.edit.toPlainText().strip().split("\n", 1)[0][:30].strip()
        bad = '/\\:*?"<>|'
        first = "".join(ch for ch in first if ch not in bad).strip()
        return first or "제목 없음"

    def open_dialog(self):
        start = str(Path(self.path).parent) if self.path else docs_dir()
        paths, _ = QFileDialog.getOpenFileNames(self, "열기", start, "글 파일 (*.txt *.md *.log *.csv *.ini *.conf *.json *.xml *.sh *.py);;모든 파일 (*)")
        for p in paths:
            self.open_path(p, in_new=True)

    def open_path(self, path, in_new=False):
        """빈 새 창이면 여기서 열고, 아니면 새 창에서"""
        if not in_new or (not self.path and not self.edit.document().isModified() and not self.edit.toPlainText()):
            self.load(path)
        else:
            new_window(path)

    def fill_recent(self):
        self.recent_menu.clear()
        items = recent()
        if not items:
            a = self.recent_menu.addAction("(없음)")
            a.setEnabled(False)
            return
        for p in items:
            self.recent_menu.addAction(Path(p).name + "    " + str(Path(p).parent), lambda p=p: self.open_path(p, in_new=True))
        self.recent_menu.addSeparator()
        self.recent_menu.addAction("목록 지우기", lambda: QSettings("Hiyori", "notepad").setValue("recent", []))

    def show_in_folder(self):
        if not self.path:
            return
        os.spawnlp(os.P_NOWAIT, "hiyori-files", "hiyori-files", str(Path(self.path).parent))

    # ---------- 편집 ----------
    def goto_line(self):
        doc = self.edit.document()
        cur = self.edit.textCursor().blockNumber() + 1
        n, ok = QInputDialog.getInt(self, "줄로 이동", f"줄 번호 (1 ~ {doc.blockCount()})", cur, 1, doc.blockCount())
        if ok:
            c = QTextCursor(doc.findBlockByNumber(n - 1))
            self.edit.setTextCursor(c)
            self.edit.centerCursor()

    def insert_time(self):
        now = datetime.datetime.now()
        wd = "월화수목금토일"[now.weekday()]
        self.edit.insertPlainText(now.strftime(f"%Y-%m-%d ({wd}) %H:%M"))

    # ---------- 표시 ----------
    def update_title(self, *_):
        name = Path(self.path).name if self.path else "제목 없음"
        mark = "● " if self.edit.document().isModified() else ""
        ro = " (읽기 전용)" if self.readonly else ""
        self.setWindowTitle(f"{mark}{name}{ro}")
        self.titlebar.name.setText(f"{mark}{name}{ro}")
        self.setWindowFilePath(self.path or "")

    # ---------- 창 테두리 ----------
    def maxed(self):
        return bool(self.windowState() & (Qt.WindowMaximized | Qt.WindowFullScreen))

    def toggle_max(self):
        self.showNormal() if self.maxed() else self.showMaximized()

    def apply_frame(self):
        m = 0 if self.maxed() else EDGE
        self.setContentsMargins(m, m, m, m)
        self.update()

    def changeEvent(self, e):
        super().changeEvent(e)
        # 창을 만드는 중이거나 닫는 중에도 불리므로 머리가 아직 없거나 이미 지워졌을 수 있음
        try:
            if e.type() == QEvent.Type.WindowStateChange:
                self.apply_frame()
            elif e.type() == QEvent.Type.ActivationChange and getattr(self, "titlebar", None) is not None:
                self.titlebar.update()
                self.update()
        except RuntimeError:
            pass

    def paintEvent(self, _):
        p = QPainter(self)
        pal = self.palette()
        p.fillRect(self.rect(), pal.window())
        if self.maxed():
            return
        line = QColor(pal.windowText().color())
        line.setAlphaF(0.16 if self.isActiveWindow() else 0.1)
        p.setPen(QPen(line, 1))
        p.drawRect(QRectF(self.rect()).adjusted(0.5, 0.5, -0.5, -0.5))

    def edges_at(self, pos):
        if self.maxed():
            return Qt.Edge(0)
        x, y, w, h, g = pos.x(), pos.y(), self.width(), self.height(), EDGE + 4
        e = Qt.Edge(0)
        if x < g: e |= Qt.LeftEdge
        if x > w - g: e |= Qt.RightEdge
        if y < g: e |= Qt.TopEdge
        if y > h - g: e |= Qt.BottomEdge
        return e

    def mouseMoveEvent(self, ev):
        e = self.edges_at(ev.position())
        shapes = {Qt.LeftEdge: Qt.SizeHorCursor, Qt.RightEdge: Qt.SizeHorCursor, Qt.TopEdge: Qt.SizeVerCursor,
                  Qt.BottomEdge: Qt.SizeVerCursor, Qt.LeftEdge | Qt.TopEdge: Qt.SizeFDiagCursor,
                  Qt.RightEdge | Qt.BottomEdge: Qt.SizeFDiagCursor, Qt.RightEdge | Qt.TopEdge: Qt.SizeBDiagCursor,
                  Qt.LeftEdge | Qt.BottomEdge: Qt.SizeBDiagCursor}
        shape = next((v for k, v in shapes.items() if k == e), None)
        if shape is None:
            self.unsetCursor()
        else:
            self.setCursor(shape)
        super().mouseMoveEvent(ev)

    def mousePressEvent(self, ev):
        e = self.edges_at(ev.position())
        if ev.button() == Qt.LeftButton and e:
            self.windowHandle().startSystemResize(e)
            return
        super().mousePressEvent(ev)

    def update_status(self):
        c = self.edit.textCursor()
        self.pos_label.setText(f"줄 {c.blockNumber() + 1}, 칸 {c.positionInBlock() + 1}")
        self.enc_label.setText(f"{enc_label(self.encoding)} · {'CRLF' if self.crlf else 'LF'}")

    def count_later(self):
        self.count_timer.start()

    def update_count(self):
        text = self.edit.toPlainText()
        sel = self.edit.textCursor().selectedText()
        t = f"{len(text):,}자"
        if sel:
            t = f"{len(sel):,}자 선택 · " + t
        self.count_label.setText(t)

    # ---------- 닫기 ----------
    def ask_discard(self, why=None):
        name = Path(self.path).name if self.path else "제목 없음"
        box = QMessageBox(self)
        box.setIcon(QMessageBox.Question)
        box.setWindowTitle("저장하지 않은 내용")
        box.setText(f"'{name}'에 저장하지 않은 내용이 있습니다.")
        if why:
            box.setInformativeText(why)
        save = box.addButton("저장", QMessageBox.AcceptRole)
        discard = box.addButton("저장 안 함", QMessageBox.DestructiveRole)
        box.addButton("취소", QMessageBox.RejectRole)
        box.setDefaultButton(save)
        box.exec()
        if box.clickedButton() is save:
            return self.save()
        return box.clickedButton() is discard

    def closeEvent(self, e):
        if self.edit.document().isModified() and not self.ask_discard():
            e.ignore()
            return
        self.settings.setValue("size", self.size())
        e.accept()
        if self in WINDOWS:
            WINDOWS.remove(self)


def docs_dir():
    try:
        import subprocess
        out = subprocess.run(["xdg-user-dir", "DOCUMENTS"], capture_output=True, text=True).stdout.strip()
        if out and Path(out).is_dir():
            return out
    except OSError:
        pass
    return str(Path.home())


def recent():
    items = QSettings("Hiyori", "notepad").value("recent", []) or []
    if isinstance(items, str):
        items = [items]
    return [p for p in items if Path(p).exists()][:10]


def add_recent(path):
    items = [p for p in recent() if p != path]
    QSettings("Hiyori", "notepad").setValue("recent", ([path] + items)[:10])


def new_window(path=None):
    w = Window(path)
    WINDOWS.append(w)
    w.show()
    return w


def main():
    app = QApplication(sys.argv)
    app.setApplicationName("hiyori-notepad")
    app.setApplicationDisplayName("Hiyori 메모장")
    app.setOrganizationName("Hiyori")
    app.setDesktopFileName(APP_ID)
    app.setWindowIcon(QIcon.fromTheme("hiyori-notepad", QIcon.fromTheme("accessories-text-editor")))
    files = [a for a in sys.argv[1:] if not a.startswith("-")]
    paths = []
    for a in files:
        if a.startswith("file://"):
            a = QUrl(a).toLocalFile()
        paths.append(a)
    if paths:
        for p in paths:
            if Path(p).exists():
                new_window(p)
            else:
                # 없는 파일 이름을 주면 그 이름으로 새 글 (저장하면 만들어짐)
                w = new_window()
                w.path = str(Path(p).resolve())
                w.update_title()
    else:
        new_window()
    sys.exit(app.exec())


if __name__ == "__main__":
    main()
