/*
 * 내 컴퓨터
 * 독의 파일 탐색기 자리에서 여는 시작 화면 (윈도우의 "내 PC"처럼): 사용자 폴더, 드라이브와 남은 용량, 네트워크.
 * plasmawindowed로 창을 띄웁니다 (/usr/share/applications/org.hiyori.computer.desktop).
 * 목록과 동작은 /usr/libexec/hiyori/computer 도우미가 맡습니다 (lsblk · udisksctl · dolphin).
 * 모양은 Hiyori 관리 패널과 같은 규칙: 둥근 사각형, 옅은 바탕, 강조색 하나.
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    readonly property string helper: "/usr/libexec/hiyori/computer"
    property var folders: []
    property var favorites: []
    property var drives: []
    property string notice: ""
    property int nonce: 0

    Plasmoid.icon: "hiyori-computer"
    toolTipMainText: "내 컴퓨터"
    toolTipSubText: "폴더 · 드라이브 · 네트워크"

    // ---------- 명령 실행 ----------
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName)
            const out = (data["stdout"] || "").trim()
            if (sourceName.indexOf(" list") !== -1) {
                try {
                    const j = JSON.parse(out)
                    root.folders = j.folders || []
                    root.favorites = j.favorites || []
                    root.drives = j.drives || []
                } catch (e) {
                    console.warn("hiyori-computer: list parse failed:", e)
                }
            } else if (sourceName.indexOf(" eject ") !== -1) {
                root.notice = out === "ok" ? "이제 안전하게 뽑을 수 있습니다"
                            : "사용 중인 파일이 있어 꺼내지 못했습니다 · 열린 파일을 닫고 다시 시도하세요"
                root.refresh()
            } else if (sourceName.indexOf(" fav-") !== -1) {
                root.refresh()
            } else if (sourceName.indexOf(" mount ") !== -1) {
                root.notice = out === "ok" ? "" : "연결하지 못했습니다"
                root.refresh()
            }
        }
    }
    function run(args) {
        nonce += 1
        exec.connectSource(helper + " " + args + " #" + nonce)
    }
    function q(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function refresh() { run("list") }
    function openPath(p) { run("open " + q(p)) }
    function activate(d) {
        notice = ""
        if (d.mounted) openPath(d.path)
        else run("mount " + q(d.device))
    }
    function eject(d) {
        notice = "꺼내는 중…"
        run("eject " + q(d.disk))
    }

    // 창이 떠 있는 동안 3초마다 다시 읽음 (USB를 꽂거나 뽑으면 바로 반영)
    Timer { interval: 3000; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.refresh() }

    // 용량 글자: 1000GB 이상은 TB, 100GB 이상은 정수, 그 아래는 소수 한 자리
    function size(bytes) {
        const g = bytes / 1073741824
        if (g >= 1000) return (g / 1024).toFixed(2) + "TB"
        if (g >= 100) return Math.round(g) + "GB"
        return g.toFixed(1) + "GB"
    }
    function tint(alpha) {
        const c = Kirigami.Theme.textColor
        return Qt.rgba(c.r, c.g, c.b, alpha)
    }

    // ---------- 공용 부품 ----------
    readonly property real unit: Kirigami.Units.smallSpacing
    readonly property real iconBox: Kirigami.Units.gridUnit * 1.6

    component SectionLabel: PlasmaComponents3.Label {
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        font.weight: Font.Medium
        opacity: 0.55
        Layout.topMargin: root.unit * 2
        Layout.leftMargin: root.unit * 3
    }
    component Group: Rectangle {
        default property alias rows: groupCol.data
        Layout.fillWidth: true
        implicitHeight: groupCol.implicitHeight
        radius: root.unit * 3
        color: root.tint(0.045)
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
    component PillButton: Rectangle {
        id: pill
        property string text
        signal activated()
        implicitWidth: pillLabel.implicitWidth + Kirigami.Units.gridUnit * 1.4
        implicitHeight: Kirigami.Units.gridUnit * 1.6
        radius: root.unit * 2
        color: root.tint(pillMouse.pressed ? 0.16 : pillMouse.containsMouse ? 0.11 : 0.07)
        PlasmaComponents3.Label { id: pillLabel; anchors.centerIn: parent; text: pill.text; font.weight: Font.Medium }
        MouseArea {
            id: pillMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.activated()
        }
    }
    // 폴더 칸: 큰 폴더 그림 + 이름. removable이면 마우스를 올렸을 때 오른쪽 위에 × (즐겨찾기에서 빼기)
    component FolderTile: Rectangle {
        id: ft
        property string name: ""
        property string icon: "folder"
        property bool removable: false
        property bool dim: false
        signal activated()
        signal removeRequested()
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: ftCol.implicitHeight + root.unit * 5
        radius: root.unit * 3
        color: root.tint(ftMouse.pressed ? 0.1 : ftMouse.containsMouse ? 0.07 : 0.045)
        ColumnLayout {
            id: ftCol
            anchors.centerIn: parent
            width: parent.width - root.unit * 2
            spacing: root.unit
            opacity: ft.dim ? 0.45 : 1
            Kirigami.Icon {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Kirigami.Units.iconSizes.large
                implicitHeight: implicitWidth
                source: ft.icon
            }
            PlasmaComponents3.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: ft.name
                elide: Text.ElideMiddle
            }
        }
        MouseArea {
            id: ftMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ft.activated()
        }
        // 빼기 버튼 (MouseArea 위에 있어 먼저 눌림)
        Rectangle {
            visible: ft.removable && (ftMouse.containsMouse || xMouse.containsMouse)
            anchors { top: parent.top; right: parent.right; margins: root.unit * 1.5 }
            width: Kirigami.Units.gridUnit * 1.1
            height: width
            radius: width * 0.3
            color: root.tint(xMouse.containsMouse ? 0.18 : 0.1)
            Kirigami.Icon {
                anchors.centerIn: parent
                width: parent.width * 0.6
                height: width
                source: "window-close-symbolic"
            }
            MouseArea {
                id: xMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: ft.removeRequested()
            }
            PlasmaComponents3.ToolTip { text: "즐겨찾기에서 빼기 (폴더는 그대로)"; visible: xMouse.containsMouse }
        }
    }

    // 강조색 둥근 칸 안의 흰 그림
    component IconBox: Rectangle {
        property string icon: ""
        implicitWidth: root.iconBox
        implicitHeight: root.iconBox
        radius: width * 0.3
        color: Kirigami.Theme.highlightColor
        Kirigami.Icon {
            anchors.centerIn: parent
            width: Math.round(root.iconBox * 0.58)
            height: width
            source: parent.icon
            isMask: true
            color: Kirigami.Theme.highlightedTextColor
        }
    }

    // ---------- 창 ----------
    fullRepresentation: Item {
        readonly property real pad: root.unit * 3
        Layout.preferredWidth: Kirigami.Units.gridUnit * 26
        Layout.minimumWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredHeight: body.implicitHeight + pad * 2
        Layout.minimumHeight: body.implicitHeight + pad * 2

        ColumnLayout {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: parent.pad }
            spacing: root.unit * 2

            // 머리: 큰 제목 + 새로 고침
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: root.unit * 3
                Layout.topMargin: root.unit
                PlasmaComponents3.Label {
                    Layout.fillWidth: true
                    text: "내 컴퓨터"
                    font.weight: Font.Bold
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.6
                }
                PlasmaComponents3.ToolButton {
                    icon.name: "view-refresh"
                    onClicked: { root.notice = ""; root.refresh() }
                    PlasmaComponents3.ToolTip { text: "새로 고침" }
                }
            }

            // 폴더: 네 칸씩, 누르면 파일 탐색기로
            SectionLabel { text: "폴더" }
            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: root.unit * 2
                rowSpacing: root.unit * 2
                Repeater {
                    model: root.folders
                    delegate: FolderTile {
                        required property var modelData
                        name: modelData.name
                        icon: modelData.icon
                        onActivated: root.openPath(modelData.path)
                    }
                }
            }

            // 즐겨찾기: 내가 고른 폴더 바로 가기 + 마지막 칸은 "추가"
            SectionLabel { text: "즐겨찾기" }
            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: root.unit * 2
                rowSpacing: root.unit * 2
                Repeater {
                    model: root.favorites
                    delegate: FolderTile {
                        required property var modelData
                        name: modelData.name
                        icon: modelData.icon
                        dim: modelData.missing
                        removable: true
                        onActivated: {
                            if (modelData.missing) root.notice = "폴더를 찾을 수 없습니다: " + modelData.path
                            else root.openPath(modelData.path)
                        }
                        onRemoveRequested: root.run("fav-remove " + root.q(modelData.path))
                    }
                }
                FolderTile {
                    name: "추가"
                    icon: "list-add"
                    onActivated: root.run("fav-add")
                }
                // 칸 너비를 일정하게: 4칸이 안 차면 빈 자리로 채움
                Repeater {
                    model: Math.max(0, 3 - root.favorites.length % 4)
                    delegate: Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }
                }
            }

            // 장치 및 드라이브: 이름 · 용량 막대 · 남은 용량 / 전체 · 연결 방식과 파일 시스템
            SectionLabel { text: "장치 및 드라이브" }
            Group {
                Repeater {
                    model: root.drives
                    delegate: ColumnLayout {
                        id: dr
                        required property var modelData
                        required property int index
                        readonly property var d: modelData
                        readonly property real used: d.mounted && d.size > 0 ? Math.max(0, Math.min(1, 1 - d.avail / d.size)) : 0
                        Layout.fillWidth: true
                        spacing: 0
                        RowSep { visible: dr.index > 0 }
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: drRow.implicitHeight + root.unit * 5
                            Rectangle {
                                anchors.fill: parent
                                color: root.tint(drMouse.pressed ? 0.08 : 0.04)
                                visible: drMouse.containsMouse
                            }
                            MouseArea {
                                id: drMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activate(dr.d)
                            }
                            RowLayout {
                                id: drRow
                                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: root.unit * 3; rightMargin: root.unit * 3 }
                                spacing: root.unit * 3
                                IconBox {
                                    icon: dr.d.kind === "usb" ? "drive-removable-media-usb"
                                        : dr.d.kind === "system" ? "drive-harddisk-root" : "drive-harddisk"
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: root.unit
                                    PlasmaComponents3.Label {
                                        Layout.fillWidth: true
                                        text: dr.d.title
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }
                                    // 용량 막대: 남은 공간이 10% 아래면 경고색
                                    Rectangle {
                                        Layout.fillWidth: true
                                        visible: dr.d.mounted
                                        implicitHeight: 6
                                        radius: 3
                                        color: root.tint(0.09)
                                        Rectangle {
                                            width: Math.max(height, parent.width * dr.used)
                                            height: parent.height
                                            radius: 3
                                            color: dr.used > 0.9 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.highlightColor
                                        }
                                    }
                                    PlasmaComponents3.Label {
                                        Layout.fillWidth: true
                                        text: dr.d.mounted
                                            ? root.size(dr.d.avail) + " 사용 가능 / " + root.size(dr.d.size)
                                            : root.size(dr.d.size) + " · 연결 안 됨 (누르면 엽니다)"
                                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                                        opacity: 0.75
                                        elide: Text.ElideRight
                                    }
                                    PlasmaComponents3.Label {
                                        Layout.fillWidth: true
                                        visible: text !== ""
                                        text: [dr.d.bus, dr.d.fs].filter(t => t).join(" · ")
                                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                                        opacity: 0.5
                                        elide: Text.ElideRight
                                    }
                                }
                                PillButton {
                                    visible: dr.d.kind === "usb"
                                    text: "꺼내기"
                                    onActivated: root.eject(dr.d)
                                }
                            }
                        }
                    }
                }
                PlasmaComponents3.Label {
                    visible: root.drives.length === 0
                    Layout.fillWidth: true
                    Layout.margins: root.unit * 3
                    text: "드라이브 목록을 읽는 중…"
                    opacity: 0.6
                }
            }

            // 네트워크 위치
            SectionLabel { text: "네트워크" }
            Group {
                Item {
                    Layout.fillWidth: true
                    implicitHeight: Kirigami.Units.gridUnit * 2.6
                    Rectangle {
                        anchors.fill: parent
                        color: root.tint(netMouse.pressed ? 0.08 : 0.04)
                        visible: netMouse.containsMouse
                    }
                    MouseArea {
                        id: netMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openPath("remote:/")
                    }
                    RowLayout {
                        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: root.unit * 3; rightMargin: root.unit * 3 }
                        spacing: root.unit * 3
                        IconBox { icon: "network-workgroup" }
                        PlasmaComponents3.Label { Layout.fillWidth: true; text: "네트워크 공유 폴더" }
                        Kirigami.Icon {
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: implicitWidth
                            source: "go-next-symbolic"
                            opacity: 0.4
                        }
                    }
                }
            }

            PlasmaComponents3.Label {
                visible: root.notice !== ""
                Layout.fillWidth: true
                Layout.leftMargin: root.unit * 3
                text: root.notice
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.7
                wrapMode: Text.Wrap
            }
        }
    }
}
