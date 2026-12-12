#!/usr/bin/env python3
"""Hiyori 자원 위젯 (org.hiyori.monitor)

바탕화면 위에 띄워 두는 작은 자원 창: CPU · 메모리 · 그래픽 · 온도 · 네트워크 · 배터리.
- 보기: 원형 · 그래프 · 한 줄
- 항상 위 · 투명도 · 크기 · 화면 모서리 위치 · 갱신 간격 · 로그인 때 자동 실행
- 창은 테두리 없이 뜨고, 끌어서 옮깁니다. 마우스를 올리면 설정(⚙)과 닫기(✕) 단추가 보입니다.
- 항상 위 · 모서리 배치 · 작업 표시줄에서 숨기기는 Wayland에서 앱이 직접 못 하므로 KWin 스크립트로 부탁합니다.

사용: hiyori-monitor            띄우기 (이미 떠 있으면 그대로)
      hiyori-monitor --toggle   떠 있으면 닫고, 없으면 띄우기 (관리 패널 단추)
설정: ~/.config/hiyori/monitor.json   기록: ~/.local/state/hiyori/monitor.log
"""
import collections
import datetime
import glob
import json
import os
import sys
import tempfile
import time
from pathlib import Path

os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "org.kde.desktop")

from PySide6.QtCore import ClassInfo, Property, QObject, QTimer, QUrl, Signal, Slot, qInstallMessageHandler
from PySide6.QtDBus import QDBusConnection, QDBusInterface, QDBusMessage
from PySide6.QtGui import QIcon
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtWidgets import QApplication

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from miyabi import tokens

HERE = Path(__file__).resolve().parent
HOME = Path.home()
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "hiyori" / "monitor.json"
AUTOSTART = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "autostart" / "org.hiyori.monitor.desktop"
STATE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "hiyori"
SYS = os.environ.get("HIYORI_SYS", "/sys")
PROC = os.environ.get("HIYORI_PROC", "/proc")
APP_ID = "org.hiyori.monitor"
HIST = 90                        # 그래프에 남기는 점 수

DEFAULTS = {
    "view": "rings",             # rings · graphs · line
    "items": ["cpu", "mem", "gpu", "temp", "net", "bat"],
    "opacity": 0.92,
    "scale": 1.0,                # 0.85 · 1.0 · 1.25
    "corner": "tr",              # tr · tl · br · bl · free
    "above": True,
    "interval": 2,
    "autostart": False,
}


def _log(msg):
    try:
        STATE.mkdir(parents=True, exist_ok=True)
        with (STATE / "monitor.log").open("a", encoding="utf-8") as f:
            f.write(f"{datetime.datetime.now():%F %T} {msg}\n")
    except OSError:
        pass


def read(path, default=""):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            return f.read().strip()
    except OSError:
        return default


def num(path):
    try:
        return int(read(path))
    except ValueError:
        return None


# ---------------------------------------------------------------- 측정
class Sampler:
    """/proc · /sys에서 직접 읽음 (프로그램을 따로 실행하지 않아 가벼움)"""

    def __init__(self):
        self.prev_cpu = None
        self.prev_net = None
        self.gpu_dev = self._find_gpu()
        self.cpu_temp_path = self._find_cpu_temp()
        bats = sorted(glob.glob(f"{SYS}/class/power_supply/BAT*"))
        self.bat = bats[0] if bats else None

    @staticmethod
    def _find_gpu():
        for f in sorted(glob.glob(f"{SYS}/class/drm/card*/device/gpu_busy_percent")):
            return f.rsplit("/", 1)[0]
        return None

    @staticmethod
    def _find_cpu_temp():
        for h in sorted(glob.glob(f"{SYS}/class/hwmon/hwmon*")):
            name = read(f"{h}/name")
            if name in ("k10temp", "coretemp", "zenpower") and os.path.exists(f"{h}/temp1_input"):
                return f"{h}/temp1_input"
        return None

    def cpu(self):
        line = read(f"{PROC}/stat").split("\n", 1)[0].split()
        vals = [int(v) for v in line[1:]]
        idle, total = vals[3] + vals[4], sum(vals)
        out = None
        if self.prev_cpu:
            dt, di = total - self.prev_cpu[0], idle - self.prev_cpu[1]
            out = round(100 * (dt - di) / dt) if dt > 0 else 0
        self.prev_cpu = (total, idle)
        return out

    @staticmethod
    def mem():
        info = {}
        for line in read(f"{PROC}/meminfo").splitlines():
            k, _, v = line.partition(":")
            info[k] = int(v.split()[0]) if v.split() else 0
        t, a = info.get("MemTotal", 0), info.get("MemAvailable", 0)
        if not t:
            return None, None, None
        return round(100 * (t - a) / t), round((t - a) / 1048576, 1), round(t / 1048576, 1)

    def gpu(self):
        if not self.gpu_dev:
            return None, None
        busy = num(f"{self.gpu_dev}/gpu_busy_percent")
        temp = None
        for t in glob.glob(f"{self.gpu_dev}/hwmon/hwmon*/temp1_input"):
            v = num(t)
            temp = round(v / 1000) if v else None
            break
        return busy, temp

    def cpu_temp(self):
        v = num(self.cpu_temp_path) if self.cpu_temp_path else None
        return round(v / 1000) if v else None

    def net(self):
        rx = tx = 0
        for line in read(f"{PROC}/net/dev").splitlines()[2:]:
            name, _, rest = line.partition(":")
            name = name.strip()
            if name == "lo" or name.startswith(("virbr", "docker", "veth", "br-", "podman", "tun", "wg")):
                continue
            f = rest.split()
            if len(f) >= 9:
                rx += int(f[0]); tx += int(f[8])
        now = time.monotonic()
        out = (None, None)
        if self.prev_net:
            dt = now - self.prev_net[2]
            if dt > 0:
                out = (max(0, (rx - self.prev_net[0]) / dt), max(0, (tx - self.prev_net[1]) / dt))
        self.prev_net = (rx, tx, now)
        return out

    def battery(self):
        if not self.bat:
            return None, None, None
        cap = num(f"{self.bat}/capacity")
        st = read(f"{self.bat}/status")
        p = num(f"{self.bat}/power_now")
        if p is None:
            c, v = num(f"{self.bat}/current_now"), num(f"{self.bat}/voltage_now")
            p = c * v // 10**6 if c is not None and v else None
        return cap, st, round(p / 10**6, 1) if p else 0


def human_rate(bps):
    if bps is None:
        return ""
    for unit, size in (("MB/s", 1 << 20), ("KB/s", 1 << 10)):
        if bps >= size:
            v = bps / size
            return f"{v:.1f} {unit}" if v < 10 else f"{v:.0f} {unit}"
    return f"{bps:.0f} B/s"


BATTERY_INTERVAL = 5   # 배터리로 쓰는 동안의 새로 고침 간격(초)


# ---------------------------------------------------------------- 화면과 잇기
class Monitor(QObject):
    statsChanged = Signal()
    settingsChanged = Signal()

    def __init__(self):
        super().__init__()
        self.sampler = Sampler()
        self._stats = {}
        self._hist = {k: collections.deque(maxlen=HIST) for k in ("cpu", "mem", "gpu", "temp", "gpuTemp", "rx", "tx", "bat")}
        self._settings = dict(DEFAULTS)
        try:
            self._settings.update(json.loads(CONF.read_text(encoding="utf-8")))
        except (OSError, ValueError):
            pass
        self.timer = QTimer(self)
        self.timer.timeout.connect(self.sample)
        self.sample()
        self.timer.start(int(self._settings["interval"]) * 1000)

    # ----- 측정 -----
    @Slot()
    def sample(self):
        s = self.sampler
        cpu = s.cpu()
        mem, mem_used, mem_total = s.mem()
        gpu, gpu_temp = s.gpu()
        temp = s.cpu_temp()
        rx, tx = s.net()
        cap, bstat, power = s.battery()
        for k, v in (("cpu", cpu), ("mem", mem), ("gpu", gpu), ("temp", temp), ("gpuTemp", gpu_temp),
                     ("rx", rx), ("tx", tx), ("bat", cap)):
            self._hist[k].append(v if v is not None else float("nan"))
        self._stats = {
            "cpu": cpu, "mem": mem, "memText": f"{mem_used} / {mem_total} GB" if mem_total else "",
            "gpu": gpu, "temp": temp, "gpuTemp": gpu_temp,
            "rx": rx, "tx": tx, "rxText": human_rate(rx), "txText": human_rate(tx),
            "hasGpu": s.gpu_dev is not None, "hasBattery": s.bat is not None,
            "bat": cap, "batStatus": bstat, "power": power,
        }
        self.statsChanged.emit()
        # 배터리로 쓰는 동안은 5초마다만 읽음 (CPU가 덜 깨어나 배터리를 아낌). 전원을 꽂으면 설정한 간격으로 돌아감
        want = int(self._settings["interval"])
        if bstat == "Discharging":
            want = max(want, BATTERY_INTERVAL)
        if self.timer.interval() != want * 1000:
            self.timer.setInterval(want * 1000)

    def _get_stats(self):
        return self._stats

    def _get_hist(self):
        return {k: list(v) for k, v in self._hist.items()}

    stats = Property("QVariantMap", _get_stats, notify=statsChanged)
    hist = Property("QVariantMap", _get_hist, notify=statsChanged)

    # ----- 설정 -----
    def _get_settings(self):
        return self._settings

    settings = Property("QVariantMap", _get_settings, notify=settingsChanged)

    @Slot(str, "QVariant")
    def set(self, key, value):
        if key not in DEFAULTS:
            return
        # QML의 배열은 QJSValue로 넘어올 수 있음 → 보통 값으로 풀어서 저장
        if hasattr(value, "toVariant"):
            value = value.toVariant()
        if key == "items":
            if isinstance(value, str):
                value = json.loads(value)
            value = [str(v) for v in value]
        self._settings[key] = value
        try:
            CONF.parent.mkdir(parents=True, exist_ok=True)
            CONF.write_text(json.dumps(self._settings, ensure_ascii=False, indent=1), encoding="utf-8")
        except OSError as err:
            _log(f"settings save failed: {err!r}")
        if key == "interval":
            self.timer.start(int(value) * 1000)
            self.sample()          # 배터리 중이면 바로 5초로 맞춤
        if key == "autostart":
            self._autostart(bool(value))
        if key in ("above", "corner"):
            QTimer.singleShot(150, self.place)
        self.settingsChanged.emit()

    @Slot("QVariantList")
    def setItems(self, items):
        """보일 항목 (QML 배열을 목록으로 바로 받음)"""
        self.set("items", [str(v) for v in items])

    @staticmethod
    def _autostart(on):
        try:
            if on:
                AUTOSTART.parent.mkdir(parents=True, exist_ok=True)
                AUTOSTART.write_text("[Desktop Entry]\nType=Application\nName=Hiyori 자원 위젯\n"
                                     "Exec=hiyori-monitor\nIcon=hiyori-monitor\nX-KDE-autostart-phase=2\n", encoding="utf-8")
            else:
                AUTOSTART.unlink(missing_ok=True)
        except OSError as err:
            _log(f"autostart failed: {err!r}")

    # ----- 창 배치 (KWin 스크립트) -----
    @Slot()
    def place(self):
        """항상 위 · 모서리 배치 · 작업 표시줄/창 전환에서 숨기기 · 모든 데스크톱에 표시"""
        corner = self._settings.get("corner", "tr")
        above = "true" if self._settings.get("above", True) else "false"
        script = f"""
const want = "{APP_ID}";
const corner = "{corner}";
for (const w of workspace.windowList()) {{
    if (w.resourceClass !== want && w.resourceName !== want) continue;
    if ((w.caption || "").indexOf("설정") !== -1) continue;     // 설정 창은 그대로
    try {{ w.keepAbove = {above}; }} catch (e) {{}}
    try {{ w.skipTaskbar = true; w.skipSwitcher = true; w.skipPager = true; }} catch (e) {{}}
    try {{ w.onAllDesktops = true; }} catch (e) {{}}
    if (corner !== "free") {{
        const a = workspace.clientArea(KWin.MaximizeArea, w);
        const g = w.frameGeometry;
        const m = 16;
        const x = corner[1] === "r" ? a.x + a.width - g.width - m : a.x + m;
        const y = corner[0] === "b" ? a.y + a.height - g.height - m : a.y + m;
        w.frameGeometry = {{ x: x, y: y, width: g.width, height: g.height }};
    }}
}}
"""
        name = "hiyori-monitor-place"
        try:
            fd, path = tempfile.mkstemp(prefix="hiyori-monitor-", suffix=".js")
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                f.write(script)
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
            QTimer.singleShot(1000, lambda: (kwin.call("unloadScript", name), os.unlink(path) if os.path.exists(path) else None))
        except Exception as err:      # 배치에 실패해도 위젯은 그대로 씀
            _log(f"place failed: {err!r}")

    @Slot()
    def openSystemMonitor(self):
        os.spawnlp(os.P_NOWAIT, "plasma-systemmonitor", "plasma-systemmonitor")


@ClassInfo({"D-Bus Interface": "org.hiyori.Monitor"})
class Service(QObject):
    """두 번째 실행(--toggle)이 부르는 D-Bus 창구"""

    def __init__(self, app):
        super().__init__()
        self.app = app

    @Slot()
    def Quit(self):
        self.app.quit()


def main():
    def handler(_mode, _ctx, msg):
        _log(msg)
        print(msg, file=sys.stderr)

    qInstallMessageHandler(handler)
    app = QApplication(sys.argv)
    app.setApplicationName("hiyori-monitor")
    app.setApplicationDisplayName("Hiyori 자원 위젯")
    app.setOrganizationName("Hiyori")
    app.setDesktopFileName(APP_ID)
    app.setWindowIcon(QIcon.fromTheme("hiyori-monitor", QIcon.fromTheme("utilities-system-monitor")))

    bus = QDBusConnection.sessionBus()
    if bus.isConnected() and not bus.registerService("org.hiyori.Monitor"):
        if "--toggle" in sys.argv[1:]:
            bus.call(QDBusMessage.createMethodCall("org.hiyori.Monitor", "/org/hiyori/Monitor", "org.hiyori.Monitor", "Quit"))
        sys.exit(0)

    monitor = Monitor()
    service = Service(app)
    if bus.isConnected():
        bus.registerObject("/org/hiyori/Monitor", service, QDBusConnection.RegisterOption.ExportAllSlots)

    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("miyabiTokens", tokens())
    engine.setInitialProperties({"monitor": monitor})
    engine.load(QUrl.fromLocalFile(str(HERE / "qml" / "Monitor.qml")))
    if not engine.rootObjects():
        sys.exit(1)
    # 창이 화면에 붙은 뒤 KWin에 배치를 부탁 (크기가 정해질 시간을 조금 줌)
    QTimer.singleShot(400, monitor.place)
    sys.exit(app.exec())


if __name__ == "__main__":
    main()
