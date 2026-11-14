/*
 * Hiyori 관리
 * 독의 Hiyori 관리 버튼을 누르면 열리는 패널: 분위기 · 밝기 · 전원 · 배터리 보호 · 업데이트 · 되돌리기
 * dalbit-os의 컨트롤 센터를 바탕으로 했습니다.
 * 시스템 작업은 /usr/libexec/hiyori 의 도우미 스크립트와 hiyori-* 명령을 그대로 부릅니다.
 */
import QtQuick
import QtQuick.Layouts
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
        update: "ok", version: "", stagedVersion: "", rollbackVersion: ""
    })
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
            if (sourceName.indexOf("cc-status") !== -1) {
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
    function tint(alpha) {
        const c = Kirigami.Theme.textColor
        return Qt.rgba(c.r, c.g, c.b, alpha)
    }

    // 업데이트 상태가 바뀌었을 수 있으니 가끔 확인 (독의 점 표시용)
    Timer { interval: 10 * 60 * 1000; running: true; repeat: true; onTriggered: root.refresh() }
    // 명령 실행 직후 상태 다시 읽기
    Timer { id: refreshTimer; interval: 1500; onTriggered: root.refresh() }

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
    component SectionLabel: PlasmaComponents3.Label {
        font: Kirigami.Theme.smallFont
        opacity: 0.65
        Layout.topMargin: Kirigami.Units.smallSpacing
    }

    component Card: Rectangle {
        radius: Kirigami.Units.smallSpacing * 3
        color: root.tint(0.04)
        border.width: 1
        border.color: root.tint(0.10)
    }

    // ---------- 패널 ----------
    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 19
        Layout.minimumWidth: Kirigami.Units.gridUnit * 17
        spacing: Kirigami.Units.smallSpacing * 2

        // 머리
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing * 2
            Kirigami.Icon {
                source: "hiyori-symbolic"
                implicitWidth: Kirigami.Units.iconSizes.smallMedium
                implicitHeight: implicitWidth
            }
            PlasmaComponents3.Label {
                text: "Hiyori"
                font.weight: Font.DemiBold
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            }
            Item { Layout.fillWidth: true }
            PlasmaComponents3.Label {
                text: root.batteryText()
                font: Kirigami.Theme.smallFont
                opacity: 0.65
            }
        }

        // 분위기: 강조색 둥근 사각형 다섯 개
        SectionLabel { text: "분위기" }
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing * 1.5
            Repeater {
                model: root.moods
                delegate: Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool selected: root.st.mood === modelData[0]
                    Layout.fillWidth: true
                    implicitHeight: swatch.height + chipLabel.implicitHeight + Kirigami.Units.smallSpacing * 4
                    radius: Kirigami.Units.smallSpacing * 3
                    color: root.tint(0.04)
                    border.width: selected ? 2 : 1
                    border.color: selected ? Kirigami.Theme.highlightColor : root.tint(0.12)

                    Rectangle {
                        id: swatch
                        anchors { top: parent.top; topMargin: Kirigami.Units.smallSpacing * 1.5; horizontalCenter: parent.horizontalCenter }
                        width: Kirigami.Units.gridUnit * 1.6
                        height: width
                        radius: width * 0.3
                        color: chip.modelData[2]
                    }
                    PlasmaComponents3.Label {
                        id: chipLabel
                        anchors { top: swatch.bottom; topMargin: Kirigami.Units.smallSpacing; horizontalCenter: parent.horizontalCenter }
                        text: chip.modelData[1]
                        font: Kirigami.Theme.smallFont
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.setMood(chip.modelData[0])
                    }
                }
            }
        }

        // 밝기
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: [["light", "밝게"], ["dark", "어둡게"]]
                delegate: PlasmaComponents3.Button {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]
                    checkable: true
                    checked: root.st.mode === modelData[0]
                    onClicked: root.setMode(modelData[0])
                }
            }
        }

        // 전원
        SectionLabel { text: "전원" }
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: [["save", "절전"], ["balanced", "균형"], ["perf", "성능"]]
                delegate: PlasmaComponents3.Button {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]
                    checkable: true
                    checked: root.st.power === modelData[0]
                    onClicked: root.setPower(modelData[0])
                }
            }
        }
        PlasmaComponents3.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font: Kirigami.Theme.smallFont
            opacity: 0.65
            text: root.st.power === "save" ? "전력을 아끼고 조용하게"
                : root.st.power === "perf" ? "빠른 반응 우선 · 게임할 때"
                : "평소 사용에 맞춘 기본값"
        }

        // 배터리 보호 (지원하는 노트북에서만 보임)
        Card {
            visible: root.st.battery !== "unsupported"
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            implicitHeight: batteryRow.implicitHeight + Kirigami.Units.smallSpacing * 4

            RowLayout {
                id: batteryRow
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Kirigami.Units.smallSpacing * 2 }
                spacing: Kirigami.Units.smallSpacing * 2
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PlasmaComponents3.Label { text: "배터리 보호" }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: "충전을 일정 수준에서 멈춰 수명을 늘립니다"
                        font: Kirigami.Theme.smallFont
                        opacity: 0.65
                        wrapMode: Text.Wrap
                    }
                }
                PlasmaComponents3.Switch {
                    checked: root.st.battery === "on"
                    onToggled: root.setBattery(checked)
                }
            }
        }

        // 업데이트
        SectionLabel { text: "업데이트" }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: upd.implicitHeight + Kirigami.Units.smallSpacing * 4
            radius: Kirigami.Units.smallSpacing * 3
            readonly property color hl: Kirigami.Theme.highlightColor
            color: root.st.update === "ready" ? Qt.rgba(hl.r, hl.g, hl.b, 0.16) : root.tint(0.04)
            border.width: 1
            border.color: root.st.update === "ready" ? Qt.rgba(hl.r, hl.g, hl.b, 0.45) : root.tint(0.10)

            RowLayout {
                id: upd
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Kirigami.Units.smallSpacing * 2 }
                spacing: Kirigami.Units.smallSpacing * 2
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PlasmaComponents3.Label {
                        text: root.st.update === "ready" ? "업데이트 준비됨" : "최신 상태"
                        font.weight: Font.Medium
                    }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: root.st.update === "ready"
                            ? "Hiyori " + root.st.stagedVersion + " · 다시 시작하면 적용"
                            : (root.st.version ? "Hiyori " + root.st.version : "")
                        font: Kirigami.Theme.smallFont
                        opacity: 0.65
                        elide: Text.ElideRight
                    }
                }
                PlasmaComponents3.Button {
                    visible: root.st.update === "ready"
                    text: "다시 시작"
                    // KDE 기본 "다시 시작할까요?" 확인 창
                    onClicked: root.run("dbus-send --session --type=method_call --dest=org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt.promptReboot")
                }
            }
        }

        // 되돌리기 (돌아갈 이전 버전이 있을 때만 보임)
        Card {
            visible: !!root.st.rollbackVersion && root.st.update !== "ready"
            Layout.fillWidth: true
            implicitHeight: rb.implicitHeight + Kirigami.Units.smallSpacing * 4

            RowLayout {
                id: rb
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: Kirigami.Units.smallSpacing * 2 }
                spacing: Kirigami.Units.smallSpacing * 2
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    PlasmaComponents3.Label { text: "문제가 생겼나요?" }
                    PlasmaComponents3.Label {
                        Layout.fillWidth: true
                        text: root.notice ? root.notice : "이전 버전 " + root.st.rollbackVersion + "(으)로 돌아갈 수 있습니다"
                        font: Kirigami.Theme.smallFont
                        opacity: 0.65
                        wrapMode: Text.Wrap
                    }
                }
                PlasmaComponents3.Button {
                    text: "되돌리기"
                    onClicked: root.rollback()
                }
            }
        }

        // 아래 메뉴
        RowLayout {
            Layout.fillWidth: true
            spacing: 0
            PlasmaComponents3.ToolButton {
                text: "시스템 점검"
                onClicked: { root.expanded = false; root.run("konsole --hold -e hiyori-check") }
            }
            Item { Layout.fillWidth: true }
            PlasmaComponents3.ToolButton {
                text: "작업 관리자"
                onClicked: { root.expanded = false; root.run("plasma-systemmonitor") }
            }
            Item { Layout.fillWidth: true }
            PlasmaComponents3.ToolButton {
                text: "설정"
                onClicked: { root.expanded = false; root.run("systemsettings") }
            }
        }
    }
}
