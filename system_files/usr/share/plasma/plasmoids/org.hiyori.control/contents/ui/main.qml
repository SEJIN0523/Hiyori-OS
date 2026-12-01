/*
 * Hiyori 관리
 * 독의 Hiyori 관리 버튼을 누르면 열리는 패널: 자원 · 분위기 · 밝기 · 전원 · 배터리 보호 · 휴대폰 · 업데이트 · 되돌리기
 * dalbit-os의 컨트롤 센터를 바탕으로 했습니다.
 * 시스템 작업은 /usr/libexec/hiyori 의 도우미 스크립트와 hiyori-* 명령을 그대로 부릅니다.
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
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
        ["sunset", "노을", "#DE6636"]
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
            if (sourceName.indexOf("cc-stats") !== -1) {
                try {
                    root.stats = JSON.parse(data["stdout"])
                } catch (e) {
                    console.warn("hiyori-control: stats parse failed:", e)
                }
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
    function setPower(p) {
        patch({ power: p })
        run(helpers + "cc-power " + p)
    }
    function setBattery(on) {
        patch({ battery: on ? "on" : "off" })
        run("pkexec " + helpers + "battery-set " + (on ? "on" : "off"))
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

    onExpandedChanged: {
        if (root.expanded) {
            root.notice = ""
            root.refresh()
        }
    }
    Component.onCompleted: refresh()

    // ---------- 독의 버튼 ----------
    compactRepresentation: MouseArea {
        id: compact
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded

        Kirigami.Icon {
            anchors.fill: parent
            source: "hiyori-control-symbolic"
            active: compact.containsMouse
        }
        // 업데이트가 준비되면 작은 둥근 사각형 표시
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
        Layout.leftMargin: root.unit * 0.5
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

    // 아래 줄의 글자 버튼: 마우스를 올리면 옅은 바탕
    component FooterButton: Rectangle {
        id: fb
        property string text
        signal activated()
        Layout.fillWidth: true
        implicitHeight: Kirigami.Units.gridUnit * 1.7
        radius: root.unit * 2
        color: fbMouse.containsMouse ? root.tint(fbMouse.pressed ? 0.12 : 0.07) : "transparent"
        PlasmaComponents3.Label {
            anchors.centerIn: parent
            text: fb.text
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: fbMouse.containsMouse ? 1 : 0.7
        }
        MouseArea {
            id: fbMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: fb.activated()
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
    }

    // ---------- 패널 ----------
    fullRepresentation: Item {
        readonly property real pad: root.unit * 2
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.preferredHeight: panel.implicitHeight + pad * 2
        Layout.minimumHeight: panel.implicitHeight + pad * 2

        // 위에 붙여 쌓음 (창이 커져도 사이가 벌어지지 않게)
        ColumnLayout {
            id: panel
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: parent.pad }
            spacing: root.unit * 2

            // 머리: 강조색 칸 안의 日 마크 + 이름 + 배터리
            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: root.unit
                spacing: root.unit * 2.5
                Rectangle {
                    readonly property color hl: Kirigami.Theme.highlightColor
                    implicitWidth: Kirigami.Units.gridUnit * 1.9
                    implicitHeight: implicitWidth
                    radius: width * 0.3
                    color: Qt.rgba(hl.r, hl.g, hl.b, 0.14)
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: Kirigami.Units.iconSizes.small
                        height: width
                        source: "hiyori-symbolic"
                        isMask: true
                        color: Kirigami.Theme.highlightColor
                    }
                }
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: "Hiyori 관리"
                    font.weight: Font.DemiBold
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
                }
                PlasmaComponents3.Label {
                    text: root.batteryText()
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.6
                }
            }

            // 자원: 제목 없이 고리 네 개만. 여백을 넉넉히 두어 한눈에 보이게
            Tile {
                implicitHeight: resCol.implicitHeight + root.unit * 8
                ColumnLayout {
                    id: resCol
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: root.unit * 4 }
                    spacing: root.unit * 3
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.unit * 2
                        Gauge { label: "CPU"; value: root.frac(root.stats.cpu, 100); valueText: root.stats.cpu }
                        Gauge { label: "메모리"; value: root.frac(root.memPercent(), 100); valueText: root.memPercent() }
                        Gauge { label: "그래픽"; value: root.frac(root.stats.gpu, 100); valueText: root.stats.gpu }
                        Gauge { label: "온도"; value: root.frac(root.stats.temp, 100); valueText: root.stats.temp; unit: "°" }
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

            // 분위기: 강조색 견본 다섯 개. 고른 것은 같은 색 테두리로 감쌈
            SectionLabel { text: "분위기" }
            RowLayout {
                Layout.fillWidth: true
                spacing: 0
                Repeater {
                    model: root.moods
                    delegate: Item {
                        id: chip
                        required property var modelData
                        readonly property bool selected: root.st.mood === modelData[0]
                        readonly property real size: Kirigami.Units.gridUnit * 1.8
                        Layout.fillWidth: true
                        implicitHeight: ring.height + chipLabel.implicitHeight + root.unit * 1.5

                        Rectangle {
                            id: ring
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: chip.size + 8
                            height: width
                            radius: chip.size * 0.3 + 4
                            color: "transparent"
                            border.width: 2
                            border.color: chip.selected ? chip.modelData[2] : "transparent"

                            Rectangle {
                                anchors.centerIn: parent
                                width: chip.size
                                height: width
                                radius: width * 0.3
                                color: chip.modelData[2]
                                scale: chipMouse.containsMouse && !chip.selected ? 1.07 : 1
                                Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                            }
                        }
                        PlasmaComponents3.Label {
                            id: chipLabel
                            anchors { top: ring.bottom; topMargin: root.unit * 1.5; horizontalCenter: parent.horizontalCenter }
                            text: chip.modelData[1]
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.weight: chip.selected ? Font.DemiBold : Font.Normal
                            opacity: chip.selected ? 1 : 0.6
                        }
                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setMood(chip.modelData[0])
                        }
                    }
                }
            }
            Segmented {
                Layout.topMargin: root.unit
                options: [["light", "밝게"], ["dark", "어둡게"]]
                current: root.st.mode
                onPicked: key => root.setMode(key)
            }

            // 전원
            SectionLabel { text: "전원" }
            Segmented {
                options: [["save", "절전"], ["balanced", "균형"], ["perf", "성능"]]
                current: root.st.power
                onPicked: key => root.setPower(key)
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                Layout.leftMargin: root.unit * 0.5
                wrapMode: Text.Wrap
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.6
                text: root.st.power === "save" ? "전력을 아끼고 조용하게"
                    : root.st.power === "perf" ? "빠른 반응 우선 · 게임할 때"
                    : "평소 사용에 맞춘 기본값"
            }

            // 배터리 보호 (지원하는 노트북에서만 보임)
            Tile {
                visible: root.st.battery !== "unsupported"
                implicitHeight: batteryRow.implicitHeight + root.unit * 6
                TileRow {
                    id: batteryRow
                    title: "배터리 보호"
                    subtitle: "충전을 일정 수준에서 멈춰 수명을 늘립니다"
                    PlasmaComponents3.Switch {
                        checked: root.st.battery === "on"
                        onToggled: root.setBattery(checked)
                    }
                }
            }

            // 휴대폰 (KDE Connect로 연결된 기기가 있을 때만 보임)
            SectionLabel { text: "휴대폰"; visible: root.st.phoneId !== "" }
            Tile {
                visible: root.st.phoneId !== ""
                implicitHeight: phoneRow.implicitHeight + root.unit * 6
                TileRow {
                    id: phoneRow
                    title: root.st.phone
                    subtitle: root.st.phoneBattery !== "" ? "배터리 " + root.st.phoneBattery + "% · 연결됨" : "연결됨"
                    PillButton {
                        text: "보내기"
                        onActivated: { root.expanded = false; root.run(root.helpers + "cc-phone send " + root.st.phoneId) }
                    }
                    PillButton {
                        text: "찾기"
                        onActivated: root.run(root.helpers + "cc-phone ring " + root.st.phoneId)
                    }
                }
            }

            // 업데이트: 준비되면 강조색이 옅게 깔림
            SectionLabel { text: "업데이트" }
            Tile {
                readonly property color hl: Kirigami.Theme.highlightColor
                implicitHeight: updRow.implicitHeight + root.unit * 6
                color: root.st.update === "ready" ? Qt.rgba(hl.r, hl.g, hl.b, 0.13) : root.tint(0.045)
                TileRow {
                    id: updRow
                    title: root.st.update === "ready" ? "업데이트 준비됨" : "최신 상태"
                    subtitle: root.st.update === "ready"
                        ? "Hiyori " + root.st.stagedVersion + " · 다시 시작하면 적용"
                        : (root.st.version ? "Hiyori " + root.st.version : "")
                    PillButton {
                        visible: root.st.update === "ready"
                        accent: true
                        text: "다시 시작"
                        // KDE 기본 "다시 시작할까요?" 확인 창
                        onActivated: root.run("dbus-send --session --type=method_call --dest=org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt.promptReboot")
                    }
                }
            }

            // 되돌리기 (돌아갈 이전 버전이 있을 때만 보임)
            Tile {
                visible: !!root.st.rollbackVersion && root.st.update !== "ready"
                implicitHeight: rbRow.implicitHeight + root.unit * 6
                TileRow {
                    id: rbRow
                    title: "문제가 생겼나요?"
                    subtitle: root.notice ? root.notice : "이전 버전 " + root.st.rollbackVersion + "(으)로 돌아갈 수 있습니다"
                    PillButton {
                        text: "되돌리기"
                        onActivated: root.rollback()
                    }
                }
            }

            // 아래 줄
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: root.unit
                implicitHeight: 1
                color: root.tint(0.08)
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: root.unit
                FooterButton {
                    text: "시스템 점검"
                    onActivated: { root.expanded = false; root.run("konsole --hold -e hiyori-check") }
                }
                FooterButton {
                    text: "작업 관리자"
                    onActivated: { root.expanded = false; root.run("plasma-systemmonitor") }
                }
                FooterButton {
                    text: "설정"
                    onActivated: { root.expanded = false; root.run("systemsettings") }
                }
            }
        }
    }
}
