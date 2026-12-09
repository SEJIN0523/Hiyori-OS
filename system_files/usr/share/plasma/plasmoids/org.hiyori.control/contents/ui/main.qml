/*
 * Hiyori 관리
 * 독의 Hiyori 관리 버튼을 누르면 열리는 패널: 큰 제목 아래 자원 고리, 그리고 아이폰 설정 앱 같은 묶음 목록
 * (모양: 분위기 · 어둡게 / 전원: 절전·균형·성능 · 배터리 보호 / 기기: 휴대폰 · 업데이트 · 되돌리기 · 점검 · 작업 관리자 · 설정)
 * dalbit-os의 컨트롤 센터를 바탕으로 했습니다.
 * 시스템 작업은 /usr/libexec/hiyori 의 도우미 스크립트와 hiyori-* 명령을 그대로 부릅니다.
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Window
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    readonly property string helpers: "/usr/libexec/hiyori/"
    // 분위기 목록: [이름표, 표시 이름, 강조색]. 색은 build_files/themes.sh의 표와 같은 값.
    readonly property var moods: [
        ["sky", "맑은 날", "#2F7FE0"],
        ["sakura", "벚꽃", "#DD5A80"],
        ["mist", "새벽 안개", "#5F7388"],
        ["matcha", "말차", "#2F8F5F"],
        ["sunset", "노을", "#DE6636"],
        ["kokage", "코카게", "#2F6DB8"]
    ]
    property var st: ({
        mood: "sky", mode: "light", power: "balanced", battery: "unsupported",
        capacity: "", batteryStatus: "",
        phone: "", phoneId: "", phoneBattery: "",
        update: "ok", version: "", stagedVersion: "", rollbackVersion: ""
    })
    // 자원 칸 (패널이 열려 있을 때만 2초마다 cc-stats로 읽음)
    property var stats: ({ cpu: "", memUsed: "", memTotal: "", gpu: "", temp: "", power: "", minutes: "", batteryStatus: "" })
    property int nonce: 0
    property string notice: ""
    // 고정(핀): 켜면 다른 곳을 눌러도 패널이 닫히지 않음 (게임 옆에 띄워 두고 보기용). 독 버튼을 다시 누르면 닫힘
    property bool pinned: false
    // 업데이트 "확인" 버튼: 받는 중 표시와 결과 한 줄
    property bool updating: false
    property string updateMsg: ""
    // 진행 상황 (cc-update status): 0~100, 단계 글자, 지난 시간(초)
    property int updatePct: 0
    property string updateStep: ""
    property int updateElapsed: 0
    hideOnWindowDeactivate: !pinned
    // 자원 그래프: 최근 기록 (2초 간격 × 150 = 5분). 패널이 열려 있는 동안만 쌓임
    // 관리 탭의 작은 그래프는 마지막 60개(2분), 자원 탭의 큰 그래프는 전부(5분)를 그림
    readonly property int histLen: 150
    readonly property int sparkLen: 60
    property var hist: ({ cpu: [], mem: [], gpu: [], temp: [], gpuTemp: [] })
    // 탭: manage(관리) · res(자원) · bat(배터리, 노트북만) · sys(시스템) · net(네트워크) · sound(소리)
    property string tab: "manage"
    // 위쪽 막대의 와이파이 · 소리 · 배터리를 눌러 열면 그 쪽 하나만 보여 줌 (탭 막대 없이). ""이면 보통의 관리 창
    property string page: ""
    readonly property bool statusIcons: Plasmoid.configuration.statusIcons
    // 소리 (cc-sound) · 배터리 알약 (cc-pill)
    property var snd: ({ volume: 0, muted: false, sink: "", sinks: [] })
    property var pill: ({})
    readonly property var pageTitles: ({ net: "네트워크", sound: "소리", bat: "배터리" })
    // 위쪽 막대 배치의 아래 큰 아이콘 줄 이름 (사용자가 이름을 정하면 여기만 바꿈)
    readonly property string dockName: "마루"   // 2026-12-09 사용자가 고른 이름 (볕 드는 마루 · 日和)
    // 배터리 탭 (cc-battery): 지금 상태 · 건강 · 충전 한도 · 최근 24시간 기록
    property var bat: ({ present: false, limit: { kind: "unsupported" }, charge: [], rate: [] })
    // 방금 고른 충전 한도: 암호 확인 · 적용이 끝나기 전에 읽은 예전 값이 화면을 되돌리지 않게 붙잡아 둠
    property int pendingLimit: -1
    readonly property bool hasBattery: st.capacity !== "" && st.capacity !== undefined

    Plasmoid.icon: "hiyori-control-symbolic"
    toolTipMainText: "Hiyori 관리"
    toolTipSubText: st.update === "ready"
        ? "업데이트 준비됨 · 다시 시작하면 적용됩니다"
        : "테마 · 전원 · 업데이트"

    // ---------- 명령 실행 ----------
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName)
            if (sourceName.indexOf("cc-battery") !== -1) {
                let b = null
                try { b = JSON.parse(data["stdout"]) } catch (e) { console.warn("hiyori-control: battery parse failed:", e); return }
                if (root.pendingLimit >= 0 && b.limit && b.limit.limit !== undefined) {
                    if (b.limit.limit === root.pendingLimit) root.pendingLimit = -1
                    else b.limit.limit = root.pendingLimit
                }
                root.bat = b
            } else if (sourceName.indexOf("battery-set") !== -1) {
                // 적용이 끝났거나 취소됨: 이제 읽는 값이 진짜
                root.pendingLimit = -1
                root.run(root.helpers + "cc-battery")
                refreshTimer.restart()
            } else if (sourceName.indexOf("cc-stats") !== -1) {
                try {
                    root.stats = JSON.parse(data["stdout"])
                    root.pushHist()
                } catch (e) {
                    console.warn("hiyori-control: stats parse failed:", e)
                }
            } else if (sourceName.indexOf("cc-update status") !== -1) {
                let u = null
                try { u = JSON.parse(data["stdout"]) } catch (e) { return }
                if (u.state === "running") {
                    root.updating = true
                    root.updatePct = u.percent
                    root.updateStep = u.text
                    root.updateElapsed = u.elapsed
                } else if (root.updating) {
                    // 이 패널에서 지켜보던 업데이트가 끝났을 때만 결과를 알림
                    root.updating = false
                    root.updateMsg = u.state === "latest" ? "이미 최신 버전입니다"
                                   : u.state === "staged" ? ""
                                   : u.state === "clock" ? "받지 못했습니다 · 컴퓨터 시계가 맞지 않아요 (설정 → 날짜와 시간에서 자동 설정)"
                                   : "받지 못했습니다 · 인터넷 연결을 확인하세요"
                    root.refresh()
                }
            } else if (sourceName.indexOf("cc-sound") !== -1) {
                try { root.snd = JSON.parse(data["stdout"]) } catch (e) { console.warn("hiyori-control: sound parse failed:", e) }
            } else if (sourceName.indexOf("cc-pill") !== -1) {
                try { root.pill = JSON.parse(data["stdout"]) } catch (e) { console.warn("hiyori-control: pill parse failed:", e) }
            } else if (sourceName.indexOf("cc-status") !== -1) {
                try {
                    root.st = JSON.parse(data["stdout"])
                } catch (e) {
                    console.warn("hiyori-control: status parse failed:", e)
                }
            } else {
                refreshTimer.restart()
            }
        }
    }

    function run(cmd) {
        nonce += 1
        // 같은 명령을 다시 실행할 수 있도록 끝에 셸 주석으로 번호를 붙임
        exec.connectSource(cmd + " #" + nonce)
    }
    function refresh() { run(helpers + "cc-status") }
    // 앱을 여는 줄을 누르면 패널을 닫음. 단, 고정해 둔 동안은 그대로 둠
    function checkUpdate() {
        if (updating) return
        updating = true
        updateMsg = ""
        updatePct = 0
        updateStep = "새 버전 확인 중"
        updateElapsed = 0
        run(helpers + "cc-update start")
    }
    function collapse() { if (!pinned) expanded = false }
    function sound(args) { run("/usr/bin/python3 " + helpers + "cc-sound " + args) }
    function volumeIcon() {
        if (snd.muted || snd.volume === 0) return "audio-volume-muted"
        return snd.volume < 34 ? "audio-volume-low" : snd.volume < 67 ? "audio-volume-medium" : "audio-volume-high"
    }
    function pillText() {
        if (!pill.capacity) return ""
        const parts = [pill.capacity + "%"]
        if (pill.status === "Discharging") {
            if (pill.watts) parts.push(pill.watts + "W")
            if (pill.minutes) parts.push(minutesText(parseInt(pill.minutes)))
        } else if (pill.status === "Charging") {
            parts.push("충전 중")
        } else {
            parts.push("전원 연결")
        }
        return parts.join("  ")
    }
    function pillIcon() {
        const c = Math.max(0, Math.min(100, Math.round(parseInt(pill.capacity || "0") / 10) * 10))
        const n = (c < 10 ? "00" : c < 100 ? "0" : "") + c
        return "battery-" + n + (pill.status === "Charging" || pill.status === "Full" || pill.status === "Not charging" ? "-charging" : "")
    }
    function pushHist() {
        const add = (arr, v) => {
            const n = parseFloat(v)
            const out = arr.concat([isNaN(n) ? NaN : n])
            return out.length > histLen ? out.slice(out.length - histLen) : out
        }
        hist = { cpu: add(hist.cpu, stats.cpu), mem: add(hist.mem, memPercent()),
                 gpu: add(hist.gpu, stats.gpu), temp: add(hist.temp, stats.temp),
                 gpuTemp: add(hist.gpuTemp, stats.gpuTemp) }
    }
    function patch(changes) { st = Object.assign({}, st, changes) }

    function setMood(m) {
        if (st.mood === m) return
        patch({ mood: m })
        run("hiyori-theme " + m)
    }
    function setMode(m) {
        if (st.mode === m) return
        patch({ mode: m })
        run("hiyori-theme " + m)
    }
    function setLayout(l) {
        if (st.layout === l) return
        patch({ layout: l })
        // 패널을 다시 만들면 이 위젯도 사라지므로, 명령은 따로 떼어 실행
        run("setsid -f /usr/bin/hiyori-layout " + l)
    }
    function setPower(p) {
        patch({ power: p })
        run(helpers + "cc-power " + p)
    }
    function setBattery(on) {
        patch({ battery: on ? "on" : "off" })
        run("pkexec " + helpers + "battery-set " + (on ? "on" : "off"))
    }
    function setLimit(n) {
        pendingLimit = n
        bat = Object.assign({}, bat, { limit: Object.assign({}, bat.limit, { limit: n }) })
        patch({ battery: n < 100 ? "on" : "off" })
        run("pkexec " + helpers + "battery-set limit " + n)
    }
    function limitText() {
        const l = bat.limit || {}
        if (l.kind === "unsupported" || l.limit === undefined) return ""
        if (l.limit >= 100) return "한도 없음 · 100%까지 충전"
        if (l.kind !== "native" && l.limit <= l.fwLevel) return "보호 모드 · 약 " + l.fwLevel + "%에서 멈춤"
        return l.limit + "%에서 멈춤"
    }
    function minutesText(m) {
        if (m === null || m === undefined || m <= 0) return ""
        const h = Math.floor(m / 60), mm = m % 60
        return (h > 0 ? h + "시간 " : "") + mm + "분"
    }
    function rollback() {
        // 관리자 암호를 묻는 창이 확인 절차를 겸함. 성공하면 다시 시작할 때 이전 버전으로 돌아감.
        notice = "암호를 입력하면 이전 버전으로 되돌립니다. 그 뒤 다시 시작하세요."
        run("pkexec rpm-ostree rollback")
    }
    function batteryText() {
        if (!st.capacity) return ""
        const s = st.batteryStatus === "Charging" ? " · 충전 중"
                : st.batteryStatus === "Full" ? " · 충전 완료"
                : st.batteryStatus === "Not charging" ? " · 충전 멈춤" : ""
        return "배터리 " + st.capacity + "%" + s
    }
    // 자원 칸의 숫자 (0~1 비율과 표시 글자)
    function frac(v, max) {
        const n = parseFloat(v)
        return isNaN(n) ? 0 : Math.max(0, Math.min(1, n / max))
    }
    function memPercent() {
        const u = parseFloat(stats.memUsed), t = parseFloat(stats.memTotal)
        return (isNaN(u) || isNaN(t) || t <= 0) ? "" : String(Math.round(100 * u / t))
    }
    function powerText() {
        if (!stats.power) return ""
        let t = "배터리 소모 " + stats.power + "W"
        const m = parseInt(stats.minutes)
        if (!isNaN(m) && m > 0) {
            const h = Math.floor(m / 60), mm = m % 60
            const left = (h > 0 ? h + "시간 " : "") + mm + "분"
            t += stats.batteryStatus === "Charging" ? " · 완충까지 " + left : " · 약 " + left + " 남음"
        }
        return t
    }
    function tint(alpha) {
        const c = Kirigami.Theme.textColor
        return Qt.rgba(c.r, c.g, c.b, alpha)
    }

    // 업데이트 상태가 바뀌었을 수 있으니 가끔 확인 (독의 점 표시용)
    Timer { interval: 10 * 60 * 1000; running: true; repeat: true; onTriggered: root.refresh() }
    // 명령 실행 직후 상태 다시 읽기
    Timer { id: refreshTimer; interval: 1500; onTriggered: root.refresh() }
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: root.expanded
        onTriggered: root.run(root.helpers + "cc-stats")
    }

    // 위쪽 막대의 소리 아이콘 · 배터리 알약 (막대에 보일 때만). 소리 쪽이 열려 있으면 더 자주
    Timer {
        interval: root.expanded && root.tab === "sound" ? 1500 : 5000
        repeat: true; triggeredOnStart: true
        running: root.statusIcons
        onTriggered: root.run("/usr/bin/python3 " + root.helpers + "cc-sound")
    }
    Timer {
        interval: 30000; repeat: true; triggeredOnStart: true
        running: root.statusIcons
        onTriggered: root.run(root.helpers + "cc-pill")
    }

    // 배터리 탭이 열려 있을 때만 5초마다
    Timer {
        id: batTimer
        interval: 5000; repeat: true; triggeredOnStart: true
        running: root.expanded && root.tab === "bat"
        onTriggered: root.run(root.helpers + "cc-battery")
    }

    // 업데이트를 받는 동안 1초마다 진행 상황 읽기
    Timer {
        interval: 1000; repeat: true
        running: root.updating && root.expanded
        onTriggered: root.run(root.helpers + "cc-update status")
    }
    function elapsedText(sec) {
        const m = Math.floor(sec / 60), s = sec % 60
        return m > 0 ? m + "분 " + s + "초" : s + "초"
    }

    onExpandedChanged: {
        if (!root.expanded) {
            // 다음에 관리 버튼으로 열면 보통의 관리 창
            root.page = ""
        }
        if (root.expanded) {
            // 패널을 닫았다 열어도 받는 중이던 업데이트의 진행 상황을 이어서 보여 줌
            root.run(root.helpers + "cc-update status")
            root.notice = ""
            root.refresh()
        }
    }
    Component.onCompleted: refresh()

    // ---------- 막대의 버튼 ----------
    // 독: 관리 아이콘 하나. 위쪽 막대(statusIcons): 와이파이 · 소리 · 배터리 알약 · 관리 아이콘을 나란히, 누르면 각자의 쪽이 열림
    property bool wasOpenOn: false     // 누르기 직전에 이미 그 쪽이 열려 있었는지 (누르면 닫히도록)
    function pressed(p) { wasOpenOn = expanded && page === p }
    function clicked(p) {
        if (wasOpenOn) { expanded = false; return }
        page = p
        tab = p === "" ? "manage" : p
        expanded = true
        if (p === "sound") run("/usr/bin/python3 " + helpers + "cc-sound")
    }

    component BarButton: MouseArea {
        id: bb
        property string page: ""
        default property alias content: bbRow.data
        hoverEnabled: true
        Layout.fillHeight: true
        Layout.preferredWidth: bbRow.implicitWidth + Kirigami.Units.smallSpacing * 3
        onPressed: root.pressed(bb.page)
        onClicked: root.clicked(bb.page)
        Rectangle {
            anchors { fill: parent; topMargin: 3; bottomMargin: 3 }
            radius: 6
            color: Kirigami.Theme.textColor
            opacity: (root.expanded && root.page === bb.page) ? 0.12 : bb.containsMouse ? 0.07 : 0
        }
        Row {
            id: bbRow
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing * 1.5
        }
    }

    compactRepresentation: Item {
        Layout.minimumWidth: root.statusIcons ? bar.implicitWidth : Kirigami.Units.iconSizes.small
        Layout.preferredWidth: Layout.minimumWidth

        // 독: 예전처럼 아이콘 하나
        MouseArea {
            id: compact
            visible: !root.statusIcons
            anchors.fill: parent
            hoverEnabled: true
            onPressed: root.pressed("")
            onClicked: root.clicked("")
            Kirigami.Icon {
                anchors.fill: parent
                // 이름으로 찾다가 못 찾으면 KDE가 "hiyori"(로고)까지 거슬러 올라가므로 파일을 바로 씀 (2026-12-09 실기기)
                source: "file:///usr/share/icons/hiyori/apps/scalable/hiyori-control-symbolic.svg"
                isMask: true
                color: Kirigami.Theme.textColor
                active: compact.containsMouse
            }
            Rectangle {
                visible: root.st.update === "ready"
                width: Math.max(6, Math.round(parent.width * 0.26))
                height: width
                radius: width * 0.3
                anchors.right: parent.right
                anchors.top: parent.top
                color: Kirigami.Theme.highlightColor
                border.width: 1
                border.color: Kirigami.Theme.backgroundColor
            }
        }

        // 위쪽 막대: 와이파이 · 소리 · 배터리 알약 · 관리
        RowLayout {
            id: bar
            visible: root.statusIcons
            anchors.fill: parent
            spacing: 0
            readonly property real icon: Kirigami.Units.iconSizes.small

            BarButton {
                page: "net"
                Loader {
                    id: netIcon
                    width: bar.icon; height: bar.icon
                    source: "NetIcon.qml"
                    onLoaded: item.hovered = Qt.binding(() => parent.parent.containsMouse)
                }
                Kirigami.Icon {
                    visible: netIcon.status === Loader.Error
                    width: bar.icon; height: bar.icon
                    source: "network-wireless"
                }
            }
            BarButton {
                page: "sound"
                onWheel: wheel => root.sound("step " + (wheel.angleDelta.y > 0 ? "+5" : "-5"))
                Kirigami.Icon {
                    width: bar.icon; height: bar.icon
                    source: root.volumeIcon()
                }
            }
            // 배터리 알약: 노트북에서만 (잔량 · 소모 전력 · 남은 시간)
            BarButton {
                page: "bat"
                visible: root.pillText() !== ""
                Rectangle {
                    width: pillRow.implicitWidth + Kirigami.Units.gridUnit * 0.9
                    height: Kirigami.Units.gridUnit * 1.15
                    radius: height / 2
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.22)
                    Row {
                        id: pillRow
                        anchors.centerIn: parent
                        spacing: Kirigami.Units.smallSpacing * 1.5
                        Kirigami.Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            width: bar.icon; height: bar.icon
                            source: root.pillIcon()
                        }
                        PlasmaComponents3.Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.pillText()
                            font.weight: Font.Medium
                        }
                    }
                }
            }
            BarButton {
                page: ""
                Item {
                    width: bar.icon; height: bar.icon
                    Kirigami.Icon {
                        anchors.fill: parent
                        // 이름으로 찾다가 못 찾으면 KDE가 "hiyori"(로고)까지 거슬러 올라가므로 파일을 바로 씀 (2026-12-09 실기기)
                source: "file:///usr/share/icons/hiyori/apps/scalable/hiyori-control-symbolic.svg"
                isMask: true
                color: Kirigami.Theme.textColor
                    }
                    Rectangle {
                        visible: root.st.update === "ready"
                        width: 6; height: 6; radius: 2
                        anchors { right: parent.right; top: parent.top }
                        color: Kirigami.Theme.highlightColor
                    }
                }
            }
        }
    }

    // ---------- 공용 부품 ----------
    // 모든 부품은 로고와 같은 둥근 사각형 하나의 꼴, 색은 글자색의 옅은 농도와 강조색 하나만 씁니다.
    readonly property real unit: Kirigami.Units.smallSpacing      // 보통 4px
    readonly property real tileRadius: unit * 3                    // 칸
    readonly property real segRadius: unit * 2.5                   // 고르기 막대

    component SectionLabel: PlasmaComponents3.Label {
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        font.weight: Font.Medium
        opacity: 0.55
        Layout.topMargin: root.unit * 2
        // 묶음 안 아이콘 칸의 왼쪽 선에 맞춤 (제목 · 묶음 이름 · 아이콘이 한 줄로 서도록)
        Layout.leftMargin: root.unit * 3
    }

    // 정보 칸: 옅은 바탕의 둥근 사각형
    component Tile: Rectangle {
        Layout.fillWidth: true
        radius: root.tileRadius
        color: root.tint(0.045)
    }

    // 고르기 막대: 하나를 고르면 강조색 조각이 그 자리로 미끄러져 감
    component Segmented: Rectangle {
        id: seg
        property var options: []        // [[값, 표시 이름], ...]
        property string current: ""
        signal picked(string key)
        readonly property int idx: {
            for (let i = 0; i < options.length; i++)
                if (options[i][0] === current) return i
            return -1
        }
        readonly property real pad: 3
        readonly property real cellWidth: (width - pad * 2) / Math.max(1, options.length)

        Layout.fillWidth: true
        implicitHeight: Kirigami.Units.gridUnit * 1.9
        radius: root.segRadius
        color: root.tint(0.06)

        Rectangle {
            visible: seg.idx >= 0
            x: seg.pad + seg.cellWidth * Math.max(0, seg.idx)
            y: seg.pad
            width: seg.cellWidth
            height: seg.height - seg.pad * 2
            radius: seg.radius - seg.pad
            color: Kirigami.Theme.highlightColor
            Behavior on x { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
        }
        Row {
            anchors { fill: parent; margins: seg.pad }
            Repeater {
                model: seg.options
                delegate: Item {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool on: index === seg.idx
                    width: seg.cellWidth
                    height: parent.height
                    Rectangle {
                        anchors.fill: parent
                        radius: seg.radius - seg.pad
                        color: root.tint(0.07)
                        visible: cellMouse.containsMouse && !cell.on
                    }
                    PlasmaComponents3.Label {
                        anchors.centerIn: parent
                        text: cell.modelData[1]
                        color: cell.on ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                        font.weight: cell.on ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        id: cellMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: seg.picked(cell.modelData[0])
                    }
                }
            }
        }
    }

    // 작은 버튼: 기본은 옅은 바탕, accent면 강조색
    component PillButton: Rectangle {
        id: pill
        property string text
        property bool accent: false
        signal activated()
        readonly property color hl: Kirigami.Theme.highlightColor
        implicitWidth: pillLabel.implicitWidth + Kirigami.Units.gridUnit * 1.4
        implicitHeight: Kirigami.Units.gridUnit * 1.6
        radius: root.unit * 2
        color: accent
            ? (pillMouse.pressed ? Qt.darker(hl, 1.12) : pillMouse.containsMouse ? Qt.lighter(hl, 1.08) : hl)
            : root.tint(pillMouse.pressed ? 0.16 : pillMouse.containsMouse ? 0.11 : 0.07)
        PlasmaComponents3.Label {
            id: pillLabel
            anchors.centerIn: parent
            text: pill.text
            font.weight: Font.Medium
            color: pill.accent ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
        }
        MouseArea {
            id: pillMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.activated()
        }
    }

    // 묶음 목록 (아이폰 설정처럼): 둥근 칸 하나에 줄을 쌓고 줄 사이는 가는 선
    component Group: Tile {
        default property alias rows: groupCol.data
        implicitHeight: groupCol.implicitHeight
        clip: true
        ColumnLayout {
            id: groupCol
            anchors { left: parent.left; right: parent.right; top: parent.top }
            spacing: 0
        }
    }
    component RowSep: Rectangle {
        Layout.fillWidth: true
        Layout.leftMargin: root.unit * 3 + root.iconBox + root.unit * 3
        implicitHeight: 1
        color: root.tint(0.07)
    }

    // 묶음 안의 한 줄: 강조색 아이콘 칸 + 제목/설명 + 오른쪽 조작. clickable이면 › 표시와 눌림 효과
    readonly property real iconBox: Kirigami.Units.gridUnit * 1.45
    component ListRow: Item {
        id: lr
        property string icon: ""
        property string title: ""
        property string subtitle: ""
        property string value: ""          // 오른쪽 회색 글자
        property bool clickable: false
        default property alias trailing: trailingRow.data
        signal activated()
        Layout.fillWidth: true
        implicitHeight: Math.max(Kirigami.Units.gridUnit * 2.5, lrCol.implicitHeight + root.unit * 5)

        Rectangle {
            anchors.fill: parent
            color: root.tint(lrMouse.pressed ? 0.08 : 0.04)
            visible: lr.clickable && lrMouse.containsMouse
        }
        MouseArea {
            id: lrMouse
            anchors.fill: parent
            enabled: lr.clickable
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: lr.activated()
        }
        RowLayout {
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: root.unit * 3; rightMargin: root.unit * 3 }
            spacing: root.unit * 3
            Rectangle {
                implicitWidth: root.iconBox
                implicitHeight: root.iconBox
                radius: width * 0.3
                color: Kirigami.Theme.highlightColor
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Math.round(root.iconBox * 0.58)
                    height: width
                    source: lr.icon
                    isMask: true
                    color: Kirigami.Theme.highlightedTextColor
                }
            }
            ColumnLayout {
                id: lrCol
                Layout.fillWidth: true
                spacing: 1
                PlasmaComponents3.Label { Layout.fillWidth: true; text: lr.title; elide: Text.ElideRight }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    visible: lr.subtitle !== ""
                    text: lr.subtitle
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.6
                    wrapMode: Text.Wrap
                }
            }
            PlasmaComponents3.Label {
                visible: lr.value !== ""
                text: lr.value
                opacity: 0.55
            }
            RowLayout { id: trailingRow; spacing: root.unit * 1.5 }
            Kirigami.Icon {
                visible: lr.clickable
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: implicitWidth
                source: "go-next-symbolic"
                opacity: 0.4
            }
        }
    }

    // 칸 안의 한 줄: 제목 + 설명 + 오른쪽 조작
    component TileRow: RowLayout {
        property alias title: rowTitle.text
        property alias subtitle: rowSub.text
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: root.unit * 3 }
        spacing: root.unit * 3
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            PlasmaComponents3.Label { id: rowTitle; Layout.fillWidth: true; font.weight: Font.Medium; elide: Text.ElideRight }
            PlasmaComponents3.Label {
                id: rowSub
                Layout.fillWidth: true
                visible: text !== ""
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.6
                wrapMode: Text.Wrap
            }
        }
    }

    // 자원 고리: 가는 고리 하나에 강조색이 차오름. 가운데 숫자, 아래 이름
    component Gauge: ColumnLayout {
        id: gauge
        property real value: 0          // 0~1
        property string valueText: ""
        property string unit: "%"
        property string label: ""
        property var history: []        // 최근 값들 (0~100). 고리 아래 작은 그래프
        readonly property real size: Kirigami.Units.gridUnit * 2.7
        readonly property real stroke: 3.5
        // 레이아웃의 최대 폭은 안쪽 부품에서 정해지므로, 넓어질 수 있게 따로 풀어 줌 (네 고리가 칸 전체에 고르게 퍼지도록)
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.maximumWidth: Number.POSITIVE_INFINITY
        spacing: root.unit * 2

        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: gauge.size
            implicitHeight: gauge.size
            Shape {
                anchors.fill: parent
                layer.enabled: true
                layer.samples: 4
                ShapePath {
                    strokeColor: root.tint(0.09)
                    strokeWidth: gauge.stroke
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: gauge.size / 2; centerY: gauge.size / 2
                        radiusX: (gauge.size - gauge.stroke) / 2; radiusY: radiusX
                        startAngle: 0; sweepAngle: 360
                    }
                }
                ShapePath {
                    strokeColor: Kirigami.Theme.highlightColor
                    strokeWidth: gauge.stroke
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        id: arc
                        centerX: gauge.size / 2; centerY: gauge.size / 2
                        radiusX: (gauge.size - gauge.stroke) / 2; radiusY: radiusX
                        startAngle: -90
                        sweepAngle: Math.max(0.5, 360 * gauge.value)
                        Behavior on sweepAngle { NumberAnimation { duration: Kirigami.Units.longDuration * 2; easing.type: Easing.OutCubic } }
                    }
                }
            }
            RowLayout {
                anchors.centerIn: parent
                spacing: 1
                PlasmaComponents3.Label {
                    Layout.alignment: Qt.AlignBaseline
                    text: gauge.valueText !== "" ? gauge.valueText : "–"
                    font.weight: Font.DemiBold
                }
                PlasmaComponents3.Label {
                    Layout.alignment: Qt.AlignBaseline
                    visible: gauge.valueText !== ""
                    text: gauge.unit
                    font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.9
                    opacity: 0.55
                }
            }
        }
        PlasmaComponents3.Label {
            Layout.alignment: Qt.AlignHCenter
            text: gauge.label
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.6
        }
        // 작은 그래프: 왼쪽이 2분 전, 오른쪽이 지금. 선은 강조색, 아래는 옅게 채움
        Canvas {
            id: spark
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 1.6
            readonly property color line: Kirigami.Theme.highlightColor
            readonly property color base: root.tint(0.09)
            onLineChanged: requestPaint()
            onWidthChanged: requestPaint()
            Connections { target: gauge; function onHistoryChanged() { spark.requestPaint() } }
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                const w = width, h = height, pad = 2
                // 바닥선
                ctx.strokeStyle = base
                ctx.lineWidth = 1
                ctx.beginPath(); ctx.moveTo(0, h - 0.5); ctx.lineTo(w, h - 0.5); ctx.stroke()
                const d = gauge.history
                if (!d || d.length < 2) return
                const step = w / (root.sparkLen - 1)
                const x0 = w - (d.length - 1) * step
                const y = v => h - pad - (Math.max(0, Math.min(100, v)) / 100) * (h - pad * 2)
                const pts = []
                for (let i = 0; i < d.length; i++) if (!isNaN(d[i])) pts.push([x0 + i * step, y(d[i])])
                if (pts.length < 2) return
                ctx.beginPath()
                ctx.moveTo(pts[0][0], h)
                for (const p of pts) ctx.lineTo(p[0], p[1])
                ctx.lineTo(pts[pts.length - 1][0], h)
                ctx.closePath()
                ctx.fillStyle = Qt.rgba(line.r, line.g, line.b, 0.16)
                ctx.fill()
                ctx.beginPath()
                ctx.moveTo(pts[0][0], pts[0][1])
                for (const p of pts) ctx.lineTo(p[0], p[1])
                ctx.strokeStyle = line
                ctx.lineWidth = 1.5
                ctx.lineJoin = "round"
                ctx.stroke()
            }
        }
    }

    // 자원 탭의 큰 그래프 칸: 이름 · 보조 정보 · 지금 값, 아래에 5분 흐름 (눈금 25 · 50 · 75 %)
    // history2가 있으면 두 번째 선(옅은 글자색)을 함께 그림 (온도: CPU · 그래픽)
    component BigGraph: Tile {
        id: bg
        property string title: ""
        property string detail: ""
        property string valueText: ""
        property string unit: "%"
        property real maxValue: 100
        property var history: []
        property var history2: []
        property string label1: ""
        property string label2: ""
        readonly property color c1: Kirigami.Theme.highlightColor
        readonly property color c2: root.tint(0.5)
        implicitHeight: bgCol.implicitHeight + root.unit * 6

        ColumnLayout {
            id: bgCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: root.unit * 3 }
            spacing: root.unit * 1.5
            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    // 보조 정보가 없을 때도 이 칸이 넓어져 값이 오른쪽 끝에 붙도록 이름에도 fillWidth
                    PlasmaComponents3.Label { Layout.fillWidth: true; text: bg.title; font.weight: Font.Medium }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: bg.detail
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.6
                        elide: Text.ElideRight
                    }
                }
                RowLayout {
                    spacing: 1
                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignBaseline
                        text: bg.valueText !== "" ? bg.valueText : "–"
                        font.weight: Font.DemiBold
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.7
                    }
                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignBaseline
                        visible: bg.valueText !== ""
                        text: bg.unit
                        opacity: 0.55
                    }
                }
            }
            Canvas {
                id: bgc
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 3.6
                readonly property color grid: root.tint(0.08)
                onWidthChanged: requestPaint()
                onGridChanged: requestPaint()
                Connections {
                    target: bg
                    function onHistoryChanged() { bgc.requestPaint() }
                    function onHistory2Changed() { bgc.requestPaint() }
                    function onC1Changed() { bgc.requestPaint() }
                }
                function series(ctx, d, col, fill) {
                    const w = width, h = height, pad = 2
                    if (!d || d.length < 2) return
                    const step = w / (root.histLen - 1)
                    const x0 = w - (d.length - 1) * step
                    const y = v => h - pad - (Math.max(0, Math.min(bg.maxValue, v)) / bg.maxValue) * (h - pad * 2)
                    const pts = []
                    for (let i = 0; i < d.length; i++) if (!isNaN(d[i])) pts.push([x0 + i * step, y(d[i])])
                    if (pts.length < 2) return
                    if (fill) {
                        ctx.beginPath()
                        ctx.moveTo(pts[0][0], h)
                        for (const p of pts) ctx.lineTo(p[0], p[1])
                        ctx.lineTo(pts[pts.length - 1][0], h)
                        ctx.closePath()
                        ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, 0.14)
                        ctx.fill()
                    }
                    ctx.beginPath()
                    ctx.moveTo(pts[0][0], pts[0][1])
                    for (const p of pts) ctx.lineTo(p[0], p[1])
                    ctx.strokeStyle = col
                    ctx.lineWidth = 1.75
                    ctx.lineJoin = "round"
                    ctx.stroke()
                }
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const w = width, h = height
                    ctx.strokeStyle = grid
                    ctx.lineWidth = 1
                    for (const f of [0.25, 0.5, 0.75]) {
                        const yy = Math.round(h * (1 - f)) + 0.5
                        ctx.beginPath(); ctx.moveTo(0, yy); ctx.lineTo(w, yy); ctx.stroke()
                    }
                    ctx.beginPath(); ctx.moveTo(0, h - 0.5); ctx.lineTo(w, h - 0.5); ctx.stroke()
                    series(ctx, bg.history2, bg.c2, false)
                    series(ctx, bg.history, bg.c1, true)
                }
            }
            // 아래 줄: 5분 전 · (범례) · 지금
            RowLayout {
                Layout.fillWidth: true
                spacing: root.unit * 2
                PlasmaComponents3.Label { text: "5분 전"; font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.9; opacity: 0.45 }
                Item { Layout.fillWidth: true }
                Repeater {
                    model: bg.label2 !== "" ? [[bg.label1, bg.c1], [bg.label2, bg.c2]] : []
                    delegate: RowLayout {
                        required property var modelData
                        spacing: root.unit
                        Rectangle { implicitWidth: 8; implicitHeight: 8; radius: 2.5; color: modelData[1] }
                        PlasmaComponents3.Label { text: modelData[0]; font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.9; opacity: 0.6 }
                    }
                }
                Item { Layout.fillWidth: true }
                PlasmaComponents3.Label { text: "지금"; font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.9; opacity: 0.45 }
            }
        }
    }

    // 배터리 탭의 24시간 그래프: points = [[분(지금=0, 24시간 전=-1440), 값], ...]
    component DayGraph: Tile {
        id: dg
        property string title: ""
        property string detail: ""
        property string valueText: ""
        property string unit: "%"
        property real maxValue: 100
        property var points: []
        property real marker: -1          // 가로 점선 (충전 한도)
        readonly property color c1: Kirigami.Theme.highlightColor
        implicitHeight: dgCol.implicitHeight + root.unit * 6
        ColumnLayout {
            id: dgCol
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: root.unit * 3 }
            spacing: root.unit * 1.5
            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PlasmaComponents3.Label { Layout.fillWidth: true; text: dg.title; font.weight: Font.Medium }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: dg.detail
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.6
                        elide: Text.ElideRight
                    }
                }
                RowLayout {
                    spacing: 1
                    PlasmaComponents3.Label {
                        Layout.alignment: Qt.AlignBaseline
                        text: dg.valueText !== "" ? dg.valueText : "–"
                        font.weight: Font.DemiBold
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.7
                    }
                    PlasmaComponents3.Label { Layout.alignment: Qt.AlignBaseline; visible: dg.valueText !== ""; text: dg.unit; opacity: 0.55 }
                }
            }
            Canvas {
                id: dgc
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 3.6
                readonly property color grid: root.tint(0.08)
                onWidthChanged: requestPaint()
                Connections {
                    target: dg
                    function onPointsChanged() { dgc.requestPaint() }
                    function onMarkerChanged() { dgc.requestPaint() }
                    function onC1Changed() { dgc.requestPaint() }
                }
                PlasmaComponents3.Label {
                    anchors.centerIn: parent
                    visible: !dg.points || dg.points.length < 2
                    text: "기록을 모으는 중 · 쓰다 보면 채워집니다"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.45
                }
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const w = width, h = height, pad = 2
                    ctx.strokeStyle = grid
                    ctx.lineWidth = 1
                    for (const f of [0.25, 0.5, 0.75]) {          // 6시간마다 세로선
                        const xx = Math.round(w * f) + 0.5
                        ctx.beginPath(); ctx.moveTo(xx, 0); ctx.lineTo(xx, h); ctx.stroke()
                    }
                    ctx.beginPath(); ctx.moveTo(0, h - 0.5); ctx.lineTo(w, h - 0.5); ctx.stroke()
                    const y = v => h - pad - (Math.max(0, Math.min(dg.maxValue, v)) / dg.maxValue) * (h - pad * 2)
                    if (dg.marker > 0 && dg.marker < dg.maxValue) {
                        ctx.setLineDash([3, 3])
                        ctx.strokeStyle = root.tint(0.35)
                        const ym = Math.round(y(dg.marker)) + 0.5
                        ctx.beginPath(); ctx.moveTo(0, ym); ctx.lineTo(w, ym); ctx.stroke()
                        ctx.setLineDash([])
                    }
                    const d = dg.points
                    if (!d || d.length < 2) return
                    const pts = d.map(p => [w * (1440 + p[0]) / 1440, y(p[1])])
                    ctx.beginPath()
                    ctx.moveTo(pts[0][0], h)
                    for (const p of pts) ctx.lineTo(p[0], p[1])
                    ctx.lineTo(pts[pts.length - 1][0], h)
                    ctx.closePath()
                    ctx.fillStyle = Qt.rgba(dg.c1.r, dg.c1.g, dg.c1.b, 0.14)
                    ctx.fill()
                    ctx.beginPath()
                    ctx.moveTo(pts[0][0], pts[0][1])
                    for (const p of pts) ctx.lineTo(p[0], p[1])
                    ctx.strokeStyle = dg.c1
                    ctx.lineWidth = 1.75
                    ctx.lineJoin = "round"
                    ctx.stroke()
                }
            }
            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents3.Label { text: "24시간 전"; font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.9; opacity: 0.45 }
                Item { Layout.fillWidth: true }
                PlasmaComponents3.Label { text: "12시간 전"; font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.9; opacity: 0.45 }
                Item { Layout.fillWidth: true }
                PlasmaComponents3.Label { text: "지금"; font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.9; opacity: 0.45 }
            }
        }
    }

    // ---------- 패널 ----------
    fullRepresentation: Item {
        readonly property real pad: root.unit * 2
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.preferredHeight: panel.implicitHeight + pad * 2
        Layout.minimumHeight: Kirigami.Units.gridUnit * 18

        // 위에 붙여 쌓음 (창이 커져도 사이가 벌어지지 않게)
        ColumnLayout {
            id: panel
            anchors { fill: parent; margins: parent.pad }
            spacing: root.unit * 2

            // 머리: 큰 제목 + 상태 한 줄 (아이폰 설정 앱처럼)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: root.unit * 3      // 아이콘 칸의 왼쪽 선에 맞춤
                Layout.topMargin: root.unit
                Layout.bottomMargin: root.unit
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    // 와이파이 · 소리 · 배터리 쪽에서는 "‹" 로 관리 전체로 갈 수 있음
                    PlasmaComponents3.ToolButton {
                        visible: root.page !== ""
                        icon.name: "go-previous"
                        display: QQC2.AbstractButton.IconOnly
                        text: "Hiyori 관리"
                        onClicked: { root.page = ""; root.tab = "manage" }
                        PlasmaComponents3.ToolTip { text: "Hiyori 관리 전체" }
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: root.page !== "" ? root.pageTitles[root.page] : "Hiyori 관리"
                        font.weight: Font.Bold
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6
                    }
                    // 고정 버튼: 켜 두면 게임이나 다른 창을 눌러도 패널이 떠 있음
                    PlasmaComponents3.ToolButton {
                        id: pinButton
                        icon.name: "window-pin"
                        checkable: true
                        checked: root.pinned
                        onToggled: root.pinned = checked
                        display: QQC2.AbstractButton.IconOnly
                        text: root.pinned ? "고정 풀기" : "열어 두기"
                        PlasmaComponents3.ToolTip { text: root.pinned ? "고정 풀기" : "열어 두기 (다른 곳을 눌러도 닫히지 않음)" }
                    }
                }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    visible: root.page === ""
                    text: [root.st.version ? "Hiyori " + root.st.version : "",
                           root.st.update === "ready" ? "업데이트 준비됨" : "최신 상태",
                           root.batteryText()].filter(t => t !== "").join(" · ")
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.6
                    elide: Text.ElideRight
                }
            }

            // 탭: 관리 · 자원 (와이파이 · 소리 · 배터리 쪽으로 열었을 때는 숨김)
            Segmented {
                visible: root.page === ""
                options: {
                    const sys = ["sys", root.st.update === "ready" ? "시스템 •" : "시스템"]
                    return root.hasBattery ? [["manage", "관리"], ["res", "자원"], ["bat", "배터리"], sys]
                                           : [["manage", "관리"], ["res", "자원"], sys]
                }
                current: root.tab
                onPicked: key => root.tab = key
            }

            // 탭 내용: 높이를 고정하고 넘치면 안에서 스크롤 (탭마다 창 크기가 바뀌거나 화면 밖으로 잘리지 않도록)
            QQC2.ScrollView {
                id: tabScroll
                Layout.fillWidth: true
                // 화면 높이에 맞춤: 노트북처럼 낮은 화면에서는 작게 떠서 독을 가리거나 화면 가운데로 밀려나지 않음
                // (화면의 약 58%에서 머리 · 탭 막대 자리를 뺀 만큼, 최소 14줄 · 최대 27줄)
                Layout.preferredHeight: Math.max(Kirigami.Units.gridUnit * 14,
                                                 Math.min(Kirigami.Units.gridUnit * 27,
                                                          Screen.height * 0.58 - Kirigami.Units.gridUnit * 7))
                Layout.minimumHeight: Kirigami.Units.gridUnit * 10
                Layout.fillHeight: true
                contentWidth: availableWidth
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
                Connections {
                    target: root
                    function onTabChanged() { tabScroll.contentItem.contentY = 0 }
                }
            ColumnLayout {
                width: tabScroll.availableWidth
                spacing: 0

            // ===== 네트워크 (위쪽 막대의 와이파이 아이콘) =====
            Loader {
                id: netPage
                Layout.fillWidth: true
                visible: root.tab === "net"
                active: root.tab === "net" || item !== null
                source: "Network.qml"
                onLoaded: {
                    item.ui = root
                    item.shown = Qt.binding(() => root.expanded && root.tab === "net")
                }
            }
            Group {
                visible: root.tab === "net" && netPage.status === Loader.Error
                ListRow {
                    icon: "network-wireless"
                    title: "네트워크 설정"
                    subtitle: "목록을 불러오지 못했어요"
                    clickable: true
                    onActivated: { root.collapse(); root.run("systemsettings kcm_networkmanagement") }
                }
            }

            // ===== 소리 (위쪽 막대의 소리 아이콘) =====
            ColumnLayout {
                visible: root.tab === "sound"
                Layout.fillWidth: true
                spacing: root.unit * 2
                Group {
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.margins: root.unit * 3
                        spacing: root.unit * 2
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: root.unit * 3
                            // 아이콘 칸을 누르면 음소거
                            Rectangle {
                                implicitWidth: root.iconBox
                                implicitHeight: root.iconBox
                                radius: width * 0.3
                                color: root.snd.muted ? root.tint(0.12) : Kirigami.Theme.highlightColor
                                Kirigami.Icon {
                                    anchors.centerIn: parent
                                    width: Math.round(root.iconBox * 0.58); height: width
                                    source: root.volumeIcon()
                                    isMask: true
                                    color: root.snd.muted ? Kirigami.Theme.textColor : Kirigami.Theme.highlightedTextColor
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { root.snd = Object.assign({}, root.snd, { muted: !root.snd.muted }); root.sound("mute") }
                                }
                            }
                            PlasmaComponents3.Label { Layout.fillWidth: true; text: root.snd.muted ? "소리 꺼짐" : "소리 크기"; font.weight: Font.Medium }
                            PlasmaComponents3.Label { text: root.snd.volume + "%"; opacity: 0.6 }
                        }
                        PlasmaComponents3.Slider {
                            id: volSlider
                            Layout.fillWidth: true
                            from: 0; to: 100; stepSize: 1
                            value: root.snd.volume
                            onMoved: {
                                root.snd = Object.assign({}, root.snd, { volume: Math.round(value) })
                                volApply.restart()
                            }
                            Timer { id: volApply; interval: 120; onTriggered: root.sound("set " + Math.round(volSlider.value)) }
                        }
                    }
                }
                SectionLabel { text: "출력 장치"; visible: root.snd.sinks.length > 1 }
                Group {
                    visible: root.snd.sinks.length > 1
                    Repeater {
                        model: root.snd.sinks
                        delegate: ListRow {
                            required property var modelData
                            required property int index
                            icon: modelData.name === root.snd.sink ? "checkmark" : "audio-speakers-symbolic"
                            title: modelData.desc
                            clickable: modelData.name !== root.snd.sink
                            onActivated: { root.snd = Object.assign({}, root.snd, { sink: modelData.name }); root.sound("sink '" + String(modelData.name).replace(/'/g, "") + "'") }
                        }
                    }
                }
                Group {
                    ListRow {
                        icon: "configure"
                        title: "소리 설정 열기"
                        clickable: true
                        onActivated: { root.collapse(); root.run("systemsettings kcm_pulseaudio") }
                    }
                }
            }

            // ===== 자원 탭: 큰 그래프 네 칸 =====
            ColumnLayout {
                visible: root.tab === "res"
                Layout.fillWidth: true
                spacing: root.unit * 2
                // 자원 위젯: 바탕화면 위에 따로 띄워 두는 작은 창 (원형 · 그래프 · 한 줄, 항상 위, 투명도)
                Group {
                    ListRow {
                        icon: "office-chart-line"
                        title: "자원 위젯"
                        subtitle: "바탕화면에 작게 띄워 두기 · 항상 위 · 투명도 조절"
                        PillButton {
                            text: "띄우기 / 닫기"
                            onActivated: { root.collapse(); root.run("hiyori-monitor --toggle") }
                        }
                    }
                }
                BigGraph {
                    title: "CPU"
                    detail: root.stats.cpuGhz ? "평균 " + root.stats.cpuGhz + " GHz" : ""
                    valueText: root.stats.cpu
                    history: root.hist.cpu
                }
                BigGraph {
                    title: "그래픽"
                    detail: root.stats.vramTotal ? "VRAM " + root.stats.vramUsed + " / " + root.stats.vramTotal + " GB" : ""
                    valueText: root.stats.gpu
                    history: root.hist.gpu
                }
                BigGraph {
                    title: "메모리"
                    detail: root.stats.memTotal ? root.stats.memUsed + " / " + root.stats.memTotal + " GB" : ""
                    valueText: root.memPercent()
                    history: root.hist.mem
                }
                BigGraph {
                    title: "온도"
                    detail: root.stats.gpuTemp ? "그래픽 " + root.stats.gpuTemp + "°" : ""
                    valueText: root.stats.temp
                    unit: "°"
                    history: root.hist.temp
                    history2: root.hist.gpuTemp
                    label1: "CPU"
                    label2: root.stats.gpuTemp ? "그래픽" : ""
                }
            }

            // ===== 배터리 탭 (노트북) =====
            ColumnLayout {
                visible: root.tab === "bat"
                Layout.fillWidth: true
                spacing: root.unit * 2

                // 지금: 큰 숫자 + 상태 + 한도 표시가 있는 막대
                Tile {
                    implicitHeight: nowCol.implicitHeight + root.unit * 6
                    ColumnLayout {
                        id: nowCol
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: root.unit * 3 }
                        spacing: root.unit * 2
                        RowLayout {
                            Layout.fillWidth: true
                            RowLayout {
                                spacing: 1
                                PlasmaComponents3.Label {
                                    Layout.alignment: Qt.AlignBaseline
                                    text: root.bat.capacity !== undefined && root.bat.capacity !== null ? root.bat.capacity : (root.st.capacity || "–")
                                    font.weight: Font.Bold
                                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 2.4
                                }
                                PlasmaComponents3.Label { Layout.alignment: Qt.AlignBaseline; text: "%"; opacity: 0.55 }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: root.unit * 3
                                spacing: 1
                                PlasmaComponents3.Label {
                                    Layout.fillWidth: true
                                    font.weight: Font.Medium
                                    text: {
                                        const s = root.bat.status
                                        return s === "Charging" ? "충전 중"
                                             : s === "Discharging" ? "배터리 사용 중"
                                             : s === "Full" ? "충전 완료"
                                             : s === "Not charging" ? "충전 멈춤 · 어댑터 전원으로 동작" : (s || "")
                                    }
                                    elide: Text.ElideRight
                                }
                                PlasmaComponents3.Label {
                                    Layout.fillWidth: true
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    opacity: 0.6
                                    elide: Text.ElideRight
                                    text: {
                                        const t = root.minutesText(root.bat.minutes)
                                        const parts = []
                                        if (root.bat.power) parts.push((root.bat.status === "Charging" ? "충전 " : "소모 ") + root.bat.power + "W")
                                        if (t) parts.push(root.bat.status === "Charging" ? "완충까지 " + t : "약 " + t + " 남음")
                                        return parts.join(" · ")
                                    }
                                }
                            }
                        }
                        // 잔량 막대 + 충전 한도 눈금
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 10
                            Rectangle {
                                id: lvlTrack
                                anchors.fill: parent
                                radius: 5
                                color: root.tint(0.09)
                                Rectangle {
                                    width: Math.max(height, parent.width * (root.bat.capacity || 0) / 100)
                                    height: parent.height
                                    radius: 5
                                    color: Kirigami.Theme.highlightColor
                                    Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                                }
                            }
                            Rectangle {
                                readonly property int lim: (root.bat.limit && root.bat.limit.limit) || 100
                                visible: lim < 100
                                x: parent.width * lim / 100 - 1
                                y: -3
                                width: 2
                                height: parent.height + 6
                                radius: 1
                                color: Kirigami.Theme.textColor
                                opacity: 0.6
                            }
                        }
                    }
                }

                DayGraph {
                    title: "잔량"
                    detail: "최근 24시간 · 점선은 충전 한도"
                    valueText: root.bat.capacity !== undefined && root.bat.capacity !== null ? String(root.bat.capacity) : ""
                    points: root.bat.charge || []
                    marker: (root.bat.limit && root.bat.limit.limit) || -1
                }
                DayGraph {
                    title: "소모 전력"
                    detail: "최근 24시간"
                    unit: "W"
                    valueText: root.bat.power ? String(root.bat.power) : ""
                    points: root.bat.rate || []
                    maxValue: {
                        let m = 10
                        for (const p of (root.bat.rate || [])) m = Math.max(m, p[1] * 1.2)
                        return Math.ceil(m / 5) * 5
                    }
                }

                // 충전 한도
                SectionLabel { text: "충전 한도"; visible: !!root.bat.limit && root.bat.limit.kind !== "unsupported" }
                Group {
                    visible: !!root.bat.limit && root.bat.limit.kind !== "unsupported"
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.margins: root.unit * 3
                        spacing: root.unit * 2
                        Segmented {
                            options: (root.bat.limit && root.bat.limit.kind === "native")
                                ? [["100", "끄기"], ["90", "90%"], ["80", "80%"], ["70", "70%"], ["60", "60%"]]
                                : [["100", "끄기"], ["95", "95%"], ["90", "90%"], ["85", "85%"], ["80", "80%"]]
                            current: root.bat.limit ? String(root.bat.limit.limit) : ""
                            onPicked: key => root.setLimit(parseInt(key))
                        }
                        PlasmaComponents3.Label {
                            Layout.fillWidth: true
                            Layout.leftMargin: root.unit * 0.5
                            wrapMode: Text.Wrap
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            opacity: 0.6
                            text: {
                                const l = root.bat.limit || {}
                                let t = root.limitText()
                                if (l.kind !== "native" && l.limit > l.fwLevel && l.limit < 100)
                                    t += " · 이 기기는 " + l.fwLevel + "% 보호만 지원해서, 더 높은 값은 Hiyori가 1분마다 잔량을 보고 맞춥니다"
                                if (l.limit < 100)
                                    t += "\n한도에 닿으면 충전을 멈추고 어댑터 전원으로 바로 동작합니다 (배터리는 쉬고, 게임 중 발열도 줄어듦)"
                                return t
                            }
                        }
                    }
                }

                // 건강
                SectionLabel { text: "건강" }
                Group {
                    ListRow {
                        icon: "battery-good"
                        title: "배터리 건강"
                        subtitle: root.bat.energyDesign ? "처음 " + root.bat.energyDesign + "Wh → 지금 " + root.bat.energyFull + "Wh까지 충전" : "기기가 알려 주지 않음"
                        value: root.bat.health ? root.bat.health + "%" : ""
                    }
                    RowSep {}
                    ListRow {
                        icon: "view-refresh"
                        title: "충전 횟수"
                        subtitle: "완충 1번 분량을 1회로 셈"
                        value: root.bat.cycles ? root.bat.cycles + "회" : "–"
                    }
                    RowSep {}
                    ListRow {
                        icon: "documentinfo"
                        title: "배터리 정보"
                        subtitle: [root.bat.vendor, root.bat.model, root.bat.tech, root.bat.voltage ? root.bat.voltage + "V" : ""].filter(t => t).join(" · ")
                    }
                }
            }

            // ===== 관리 탭 =====
            ColumnLayout {
            visible: root.tab === "manage"
            Layout.fillWidth: true
            spacing: root.unit * 2

            // 자원: 제목 없이 고리 네 개만 (누르면 자원 탭으로)
            Tile {
                implicitHeight: resCol.implicitHeight + root.unit * 8
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.tab = "res"
                }
                ColumnLayout {
                    id: resCol
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: root.unit * 4 }
                    spacing: root.unit * 3
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.unit * 2
                        Gauge { label: "CPU"; value: root.frac(root.stats.cpu, 100); valueText: root.stats.cpu; history: root.hist.cpu.slice(-root.sparkLen) }
                        Gauge { label: "메모리"; value: root.frac(root.memPercent(), 100); valueText: root.memPercent(); history: root.hist.mem.slice(-root.sparkLen) }
                        Gauge { label: "그래픽"; value: root.frac(root.stats.gpu, 100); valueText: root.stats.gpu; history: root.hist.gpu.slice(-root.sparkLen) }
                        Gauge { label: "온도"; value: root.frac(root.stats.temp, 100); valueText: root.stats.temp; unit: "°"; history: root.hist.temp.slice(-root.sparkLen) }
                    }
                    PlasmaComponents3.Label {
                        visible: text !== ""
                        Layout.alignment: Qt.AlignHCenter
                        text: root.powerText()
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.6
                    }
                }
            }

            // 모양: 분위기 줄(오른쪽에 강조색 견본) + 어둡게 스위치
            SectionLabel { text: "모양" }
            Group {
                ListRow {
                    icon: "color-picker"
                    title: "분위기"
                    subtitle: { for (const m of root.moods) if (m[0] === root.st.mood) return m[1]; return "" }
                    Repeater {
                        model: root.moods
                        delegate: Item {
                            id: chip
                            required property var modelData
                            readonly property bool selected: root.st.mood === modelData[0]
                            readonly property real size: Kirigami.Units.gridUnit * 0.95
                            implicitWidth: size + 6
                            implicitHeight: size + 6
                            Rectangle {
                                anchors.fill: parent
                                radius: width * 0.3
                                color: "transparent"
                                border.width: 1.5
                                border.color: chip.selected ? chip.modelData[2] : "transparent"
                            }
                            Rectangle {
                                anchors.centerIn: parent
                                width: chip.size
                                height: width
                                radius: width * 0.3
                                color: chip.modelData[2]
                                scale: chipMouse.containsMouse && !chip.selected ? 1.12 : 1
                                Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                            }
                            MouseArea {
                                id: chipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setMood(chip.modelData[0])
                            }
                            PlasmaComponents3.ToolTip { text: chip.modelData[1]; visible: chipMouse.containsMouse }
                        }
                    }
                }
                RowSep {}
                ListRow {
                    icon: "contrast"
                    title: "어둡게"
                    PlasmaComponents3.Switch {
                        checked: root.st.mode === "dark"
                        onToggled: root.setMode(checked ? "dark" : "light")
                    }
                }
                RowSep {}
                ListRow {
                    icon: "view-split-top-bottom"
                    title: "위쪽 막대"
                    subtitle: "맥처럼 위에 얇은 막대 한 줄 · 끄면 독"
                    PlasmaComponents3.Switch {
                        checked: root.st.layout === "topbar"
                        onToggled: root.setLayout(checked ? "topbar" : "dock")
                    }
                }
                RowSep {}
                ListRow {
                    icon: "clock"
                    title: "바탕화면 시계"
                    subtitle: "왼쪽 아래 큰 시각 + 배터리 한 줄 · 1분에 한 번만 깨어남"
                    PlasmaComponents3.Switch {
                        checked: root.st.deskclock === "on"
                        onToggled: {
                            root.patch({ deskclock: checked ? "on" : "off" })
                            root.run("/usr/bin/hiyori-layout deskclock " + (checked ? "on" : "off"))
                        }
                    }
                }
                RowSep { visible: root.st.layout === "topbar" }
                ListRow {
                    visible: root.st.layout === "topbar"
                    icon: "format-text-bold"
                    title: "HIYORI 글자"
                    subtitle: "오른쪽 아래 작은 이름 · 멈춰 있는 글자라 자원은 거의 안 씀"
                    PlasmaComponents3.Switch {
                        checked: root.st.wordmark !== "off"
                        onToggled: {
                            root.patch({ wordmark: checked ? "on" : "off" })
                            root.run("/usr/bin/hiyori-layout wordmark " + (checked ? "on" : "off"))
                        }
                    }
                }
            }

            // 아래 독 (위쪽 막대 배치에서만): 끄기 · 창 피하기(켤 때 기본) · 숨김 · 항상
            SectionLabel { text: root.dockName; visible: root.st.layout === "topbar" }
            Group {
                visible: root.st.layout === "topbar"
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.margins: root.unit * 3
                    spacing: root.unit * 2
                    Segmented {
                        options: [["off", "끄기"], ["dodge", "창 피하기"], ["autohide", "숨김"], ["always", "항상"]]
                        current: root.st.bottomdock || "off"
                        onPicked: key => {
                            root.patch({ bottomdock: key })
                            root.run("/usr/bin/hiyori-layout bottomdock " + key)
                        }
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        Layout.leftMargin: root.unit * 0.5
                        wrapMode: Text.Wrap
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.6
                        text: ({
                            off: "화면 아래에 큰 아이콘 줄을 두지 않아요",
                            dodge: "평소엔 보이고, 창이 " + root.dockName + " 자리까지 오면 숨어요",
                            autohide: "마우스를 화면 맨 아래로 내리면 올라오고, " + root.dockName + " 밖으로 나가면 내려가요",
                            always: "늘 보이고, 창은 " + root.dockName + " 위까지만 커져요"
                        })[root.st.bottomdock || "off"]
                    }
                }
            }

            // 전원: 고르기 막대 + 한 줄 설명. 노트북이면 배터리 보호 줄
            SectionLabel { text: "전원" }
            Group {
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.margins: root.unit * 3
                    spacing: root.unit * 2
                    Segmented {
                        options: [["save", "절전"], ["light", "가볍게"], ["balanced", "균형"], ["perf", "성능"]]
                        current: root.st.power
                        onPicked: key => root.setPower(key)
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        Layout.leftMargin: root.unit * 0.5
                        wrapMode: Text.Wrap
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.6
                        text: root.st.power === "save" ? "최대 절약 · CPU와 그래픽을 낮게 묶고 화면 60Hz · 효과 줄임 (영상 · 문서용)"
                            : root.st.power === "light" ? "부스트 끔 · 화면 60Hz · 흐림 효과 끔 · 평소 작업은 거의 그대로, 배터리 · 발열은 줄어듦"
                            : root.st.power === "perf" ? "빠른 반응 우선 · 게임할 때"
                            : "평소 사용에 맞춘 기본값"
                    }
                }
            }

            }   // 관리 탭 끝

            // ===== 시스템 탭: 휴대폰 · 업데이트 · 되돌리기 · 게임 표시 · 점검 · 작업 관리자 · 설정 =====
            ColumnLayout {
            visible: root.tab === "sys"
            Layout.fillWidth: true
            spacing: root.unit * 2
            // 기기: 휴대폰 · 업데이트 · 되돌리기 · 점검 · 작업 관리자 · 설정
            Group {
                ListRow {
                    visible: root.st.phoneId !== ""
                    icon: "smartphone"
                    title: root.st.phone
                    subtitle: root.st.phoneBattery !== "" ? "배터리 " + root.st.phoneBattery + "%" : "연결됨"
                    PillButton {
                        text: "보내기"
                        onActivated: { root.collapse(); root.run(root.helpers + "cc-phone send " + root.st.phoneId) }
                    }
                    PillButton {
                        text: "찾기"
                        onActivated: root.run(root.helpers + "cc-phone ring " + root.st.phoneId)
                    }
                }
                RowSep { visible: root.st.phoneId !== "" }
                ListRow {
                    icon: "view-refresh"
                    title: "업데이트"
                    subtitle: root.st.update === "ready" ? "Hiyori " + root.st.stagedVersion + " · 다시 시작하면 적용"
                            : root.updating ? root.updateStep + " · " + root.updatePct + "% · " + root.elapsedText(root.updateElapsed)
                            : root.updateMsg !== "" ? root.updateMsg
                            : "하루 한 번 자동으로 받아 둡니다"
                    PillButton {
                        visible: root.st.update !== "ready" && !root.updating
                        text: "지금 확인"
                        onActivated: root.checkUpdate()
                    }
                    PillButton {
                        visible: root.st.update === "ready"
                        accent: true
                        text: "다시 시작"
                        // KDE 기본 "다시 시작할까요?" 확인 창
                        onActivated: root.run("dbus-send --session --type=method_call --dest=org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt.promptReboot")
                    }
                }
                // 업데이트 진행 막대 (받는 동안만): 아이콘 칸 오른쪽에 맞춤
                Item {
                    visible: root.updating
                    Layout.fillWidth: true
                    implicitHeight: 6 + root.unit * 3
                    Rectangle {
                        anchors { left: parent.left; right: parent.right; top: parent.top
                                  leftMargin: root.unit * 3 + root.iconBox + root.unit * 3; rightMargin: root.unit * 3 }
                        height: 6
                        radius: 3
                        color: root.tint(0.09)
                        Rectangle {
                            width: Math.max(height, parent.width * root.updatePct / 100)
                            height: parent.height
                            radius: 3
                            color: Kirigami.Theme.highlightColor
                            Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
                        }
                    }
                }
                RowSep { visible: rbRow.visible }
                ListRow {
                    id: rbRow
                    // 되돌리기 (돌아갈 이전 버전이 있을 때만 보임)
                    visible: !!root.st.rollbackVersion && root.st.update !== "ready"
                    icon: "edit-undo"
                    title: "이전 버전으로"
                    subtitle: root.notice ? root.notice : "Hiyori " + root.st.rollbackVersion
                    PillButton {
                        text: "되돌리기"
                        onActivated: root.rollback()
                    }
                }
                RowSep {}
                ListRow {
                    icon: "input-gaming"
                    title: "게임 중 성능 표시"
                    subtitle: "게임 화면 위에 CPU · 그래픽 · 메모리 · 온도 그래프"
                    value: "Shift+F12"
                }
                RowSep {}
                ListRow {
                    icon: "checkmark"
                    title: "시스템 점검"
                    clickable: true
                    onActivated: { root.collapse(); root.run("konsole --hold -e hiyori-check") }
                }
                RowSep {}
                ListRow {
                    icon: "view-statistics"
                    title: "작업 관리자"
                    clickable: true
                    onActivated: { root.collapse(); root.run("plasma-systemmonitor") }
                }
                RowSep {}
                ListRow {
                    icon: "configure"
                    title: "설정"
                    clickable: true
                    onActivated: { root.collapse(); root.run("systemsettings") }
                }
            }
            }   // 시스템 탭 끝
            }   // 탭 내용 ColumnLayout
            }   // ScrollView
        }
    }
}
