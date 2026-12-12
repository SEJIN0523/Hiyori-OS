/*
 * Hiyori 자원 위젯: 바탕화면 위에 띄워 두는 작은 자원 창
 * 보기 세 가지(원형 · 그래프 · 한 줄), 두 번 누르면 보기 바꾸기, 끌어서 옮기기,
 * 마우스를 올리면 ⚙(설정) · ✕(닫기). 색은 지금 Hiyori 테마의 강조색을 따름.
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Window {
    id: win
    property var monitor
    readonly property var cfg: monitor ? monitor.settings : ({})
    readonly property var st: monitor ? monitor.stats : ({})
    readonly property var hs: monitor ? monitor.hist : ({})
    readonly property real k: cfg.scale || 1
    readonly property real u: 4 * k
    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property color fg: Kirigami.Theme.textColor
    function tint(a) { return Qt.rgba(fg.r, fg.g, fg.b, a) }

    // 보이는 항목: 고른 것 중 이 기기에 있는 것만
    readonly property var keys: {
        const all = cfg.items || []
        return all.filter(k => (k !== "gpu" || st.hasGpu) && (k !== "bat" || st.hasBattery)
                               && (k !== "temp" || (st.temp !== null && st.temp !== undefined)))
    }
    function maxOf(arr, floor) {
        let m = floor
        for (const v of (arr || [])) if (!isNaN(v) && v > m) m = v
        return m
    }
    // 항목별 표시: 이름, 0~1 비율, 값 글자, 단위, 보조 글, 그래프 값들(0~1)
    function info(key) {
        const pct = v => (v === null || v === undefined) ? NaN : v
        const norm = (arr, max) => (arr || []).map(v => isNaN(v) ? NaN : Math.min(1, v / max))
        switch (key) {
        case "cpu": return { label: "CPU", frac: pct(st.cpu) / 100, text: st.cpu ?? "–", unit: "%", sub: "", data: norm(hs.cpu, 100) }
        case "mem": return { label: "메모리", frac: pct(st.mem) / 100, text: st.mem ?? "–", unit: "%", sub: st.memText || "", data: norm(hs.mem, 100) }
        case "gpu": return { label: "그래픽", frac: pct(st.gpu) / 100, text: st.gpu ?? "–", unit: "%",
                             sub: st.gpuTemp ? st.gpuTemp + "°" : "", data: norm(hs.gpu, 100) }
        case "temp": return { label: "온도", frac: pct(st.temp) / 100, text: st.temp ?? "–", unit: "°",
                              sub: st.gpuTemp ? "그래픽 " + st.gpuTemp + "°" : "", data: norm(hs.temp, 100) }
        case "net": {
            const m = maxOf(hs.rx, 256 * 1024)
            const short = t => (t || "").replace(" MB/s", "M").replace(" KB/s", "K").replace(" B/s", "B")
            return { label: "네트워크", frac: (st.rx || 0) / m, text: "↓" + short(st.rxText), unit: "",
                     sub: "↑ " + (st.txText || "–"), data: norm(hs.rx, m), data2: norm(hs.tx, maxOf(hs.tx, m)) }
        }
        case "bat": {
            const s = st.batStatus === "Charging" ? "충전 중" : st.batStatus === "Discharging" ? (st.power ? st.power + "W 사용" : "")
                    : st.batStatus === "Not charging" ? "충전 멈춤" : st.batStatus === "Full" ? "완충" : ""
            return { label: "배터리", frac: pct(st.bat) / 100, text: st.bat ?? "–", unit: "%", sub: s, data: norm(hs.bat, 100) }
        }
        }
        return { label: key, frac: 0, text: "", unit: "", sub: "", data: [] }
    }

    title: "Hiyori 자원 위젯"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    visible: true
    width: Math.ceil(card.implicitWidth)
    height: Math.ceil(card.implicitHeight)

    // 크기가 바뀌면(보기 · 항목 · 크기) 모서리 자리로 다시 맞춤
    onWidthChanged: placeTimer.restart()
    onHeightChanged: placeTimer.restart()
    Timer { id: placeTimer; interval: 250; onTriggered: if (win.cfg.corner !== "free") win.monitor.place() }

    Rectangle {
        id: card
        anchors.fill: parent
        readonly property real pad: win.u * 3
        implicitWidth: body.implicitWidth + pad * 2
        implicitHeight: body.implicitHeight + pad * 2
        radius: miyabiTokens.radius.window * win.k
        color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g, Kirigami.Theme.backgroundColor.b, miyabiTokens.opacity.rail * (win.cfg.opacity ?? 0.92))
        border.width: 1
        border.color: win.tint(0.20)

        // 끌어서 옮기기 · 두 번 눌러 보기 바꾸기 · 오른쪽 단추로 설정
        MouseArea {
            id: drag
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property point start
            onPressed: mouse => { start = Qt.point(mouse.x, mouse.y) }
            onPositionChanged: mouse => {
                if ((mouse.buttons & Qt.LeftButton) && Math.abs(mouse.x - start.x) + Math.abs(mouse.y - start.y) > 4) {
                    if (win.cfg.corner !== "free") win.monitor.set("corner", "free")   // 직접 옮기면 모서리 고정을 풂
                    win.startSystemMove()
                }
            }
            onClicked: mouse => { if (mouse.button === Qt.RightButton) settings.open() }
            onDoubleClicked: mouse => {
                if (mouse.button !== Qt.LeftButton) return
                const order = ["rings", "graphs", "line"]
                win.monitor.set("view", order[(order.indexOf(win.cfg.view) + 1) % order.length])
            }
        }
        HoverHandler { id: hover }

        Loader {
            id: body
            anchors.centerIn: parent
            sourceComponent: win.cfg.view === "graphs" ? graphsView : win.cfg.view === "line" ? lineView : ringsView
        }

        // 마우스를 올리면 오른쪽 위에 ⚙ · ✕
        Row {
            anchors { top: parent.top; right: parent.right; margins: win.u }
            spacing: win.u
            visible: hover.hovered
            Repeater {
                model: [["configure", "설정"], ["window-close", "닫기"]]
                delegate: Rectangle {
                    required property var modelData
                    width: Math.max(miyabiTokens.size.windowTarget, win.u * 5); height: width
                    radius: width * 0.3
                    color: btnMouse.containsMouse ? win.tint(0.15) : win.tint(0.07)
                    Kirigami.Icon { anchors.centerIn: parent; width: miyabiTokens.size.toolIcon; height: width; source: modelData[0] }
                    MouseArea {
                        id: btnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: modelData[0] === "configure" ? settings.open() : Qt.quit()
                    }
                    QQC2.ToolTip.visible: btnMouse.containsMouse
                    QQC2.ToolTip.text: modelData[1]
                    QQC2.ToolTip.delay: 600
                }
            }
        }
    }

    // ---------- 원형 ----------
    Component {
        id: ringsView
        RowLayout {
            spacing: win.u * 3
            Repeater {
                model: win.keys
                delegate: ColumnLayout {
                    required property string modelData
                    readonly property var d: win.info(modelData)
                    readonly property real size: 52 * win.k
                    spacing: win.u
                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: size; implicitHeight: size
                        Shape {
                            anchors.fill: parent
                            layer.enabled: true
                            layer.samples: 4
                            ShapePath {
                                strokeColor: win.tint(0.1); strokeWidth: 3.5 * win.k; fillColor: "transparent"
                                PathAngleArc { centerX: size / 2; centerY: size / 2; radiusX: (size - 3.5 * win.k) / 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
                            }
                            ShapePath {
                                strokeColor: win.accent; strokeWidth: 3.5 * win.k; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                PathAngleArc {
                                    centerX: size / 2; centerY: size / 2; radiusX: (size - 3.5 * win.k) / 2; radiusY: radiusX
                                    startAngle: -90
                                    sweepAngle: isNaN(d.frac) ? 0.5 : Math.max(0.5, 360 * Math.min(1, d.frac))
                                    Behavior on sweepAngle { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                                }
                            }
                        }
                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 1
                            QQC2.Label { Layout.alignment: Qt.AlignBaseline; text: d.text; font.weight: Font.DemiBold; font.pixelSize: 13 * win.k }
                            QQC2.Label { Layout.alignment: Qt.AlignBaseline; visible: d.unit !== ""; text: d.unit; font.pixelSize: 9 * win.k; opacity: 0.55 }
                        }
                    }
                    QQC2.Label { Layout.alignment: Qt.AlignHCenter; text: d.label; font.pixelSize: 11 * win.k; opacity: 0.65 }
                }
            }
        }
    }

    // ---------- 그래프 ----------
    Component {
        id: graphsView
        ColumnLayout {
            spacing: win.u * 2
            Repeater {
                model: win.keys
                delegate: ColumnLayout {
                    required property string modelData
                    readonly property var d: win.info(modelData)
                    Layout.preferredWidth: 230 * win.k
                    spacing: win.u * 0.5
                    RowLayout {
                        Layout.fillWidth: true
                        QQC2.Label { text: d.label; font.pixelSize: 12 * win.k; font.weight: Font.Medium }
                        QQC2.Label { Layout.fillWidth: true; text: d.sub; font.pixelSize: 10 * win.k; opacity: 0.55; elide: Text.ElideRight }
                        QQC2.Label { text: d.text + d.unit; font.pixelSize: 13 * win.k; font.weight: Font.DemiBold }
                    }
                    Canvas {
                        id: cv
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30 * win.k
                        property var vals: d.data
                        property var vals2: d.data2 || []
                        onValsChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.reset()
                            const w = width, h = height, n = 90
                            ctx.strokeStyle = win.tint(0.1); ctx.lineWidth = 1
                            ctx.beginPath(); ctx.moveTo(0, h - 0.5); ctx.lineTo(w, h - 0.5); ctx.stroke()
                            const draw = (arr, col, fill) => {
                                if (!arr || arr.length < 2) return
                                const step = w / (n - 1), x0 = w - (arr.length - 1) * step
                                const pts = []
                                for (let i = 0; i < arr.length; i++) if (!isNaN(arr[i])) pts.push([x0 + i * step, h - 1 - arr[i] * (h - 3)])
                                if (pts.length < 2) return
                                if (fill) {
                                    ctx.beginPath(); ctx.moveTo(pts[0][0], h)
                                    for (const p of pts) ctx.lineTo(p[0], p[1])
                                    ctx.lineTo(pts[pts.length - 1][0], h); ctx.closePath()
                                    ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, 0.16); ctx.fill()
                                }
                                ctx.beginPath(); ctx.moveTo(pts[0][0], pts[0][1])
                                for (const p of pts) ctx.lineTo(p[0], p[1])
                                ctx.strokeStyle = col; ctx.lineWidth = 1.5 * win.k; ctx.lineJoin = "round"; ctx.stroke()
                            }
                            draw(vals2, win.tint(0.45), false)
                            draw(vals, win.accent, true)
                        }
                    }
                }
            }
        }
    }

    // ---------- 한 줄 (게임 옆에 작게) ----------
    Component {
        id: lineView
        RowLayout {
            spacing: win.u * 3
            Repeater {
                model: win.keys
                delegate: RowLayout {
                    required property string modelData
                    required property int index
                    readonly property var d: win.info(modelData)
                    spacing: win.u
                    Rectangle { visible: index > 0; implicitWidth: 1; implicitHeight: 14 * win.k; color: win.tint(0.15); Layout.rightMargin: win.u * 2 }
                    QQC2.Label { text: d.label; font.pixelSize: 11 * win.k; opacity: 0.6 }
                    QQC2.Label {
                        text: d.text + d.unit
                        font.pixelSize: 13 * win.k
                        font.weight: Font.DemiBold
                        color: (modelData === "temp" && win.st.temp >= 85) ? Kirigami.Theme.negativeTextColor : win.fg
                    }
                }
            }
        }
    }

    MonitorSettings { id: settings; monitor: win.monitor }
}
