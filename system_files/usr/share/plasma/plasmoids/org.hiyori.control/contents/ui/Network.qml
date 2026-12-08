/*
 * Hiyori 관리의 "네트워크" 쪽 (위쪽 막대의 와이파이 아이콘을 누르면 열림)
 * KDE 네트워크 위젯과 같은 모듈(org.kde.plasma.networkmanagement)로 목록을 읽고 연결합니다.
 * 암호는 화면 안의 칸에서 받아 NetworkManager로 바로 넘김 (명령줄에 남지 않음).
 * 이 파일만 따로 불러오므로, 모듈이 없거나 바뀌어도 Hiyori 관리의 다른 부분은 그대로 동작합니다.
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.plasma.networkmanagement as PlasmaNM

ColumnLayout {
    id: net
    property var ui                  // main.qml의 root (tint · unit · run · collapse)
    property bool shown: false       // 이 쪽이 보이는 동안만 주기적으로 다시 찾기
    spacing: ui.unit * 2

    PlasmaNM.Handler { id: handler }
    PlasmaNM.EnabledConnections { id: enabledConns }
    PlasmaNM.AvailableDevices { id: devices }
    PlasmaNM.NetworkModel { id: netModel }
    PlasmaNM.AppletProxyModel { id: proxy; sourceModel: netModel }

    Timer {
        interval: 10000; repeat: true; triggeredOnStart: true
        running: net.shown && enabledConns.wirelessEnabled
        onTriggered: handler.requestScan()
    }
    property string askFor: ""       // 암호 칸을 펼친 네트워크 (ItemUniqueName)

    // ----- 와이파이 켜기 / 끄기 -----
    Rectangle {
        Layout.fillWidth: true
        radius: net.ui.unit * 3
        color: net.ui.tint(0.045)
        implicitHeight: Kirigami.Units.gridUnit * 2.6
        visible: devices.wirelessDeviceAvailable
        RowLayout {
            anchors { fill: parent; leftMargin: net.ui.unit * 3; rightMargin: net.ui.unit * 3 }
            spacing: net.ui.unit * 3
            Rectangle {
                implicitWidth: Kirigami.Units.gridUnit * 1.45
                implicitHeight: implicitWidth
                radius: width * 0.3
                color: Kirigami.Theme.highlightColor
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: Math.round(parent.width * 0.58); height: width
                    source: "network-wireless"
                    isMask: true
                    color: Kirigami.Theme.highlightedTextColor
                }
            }
            PlasmaComponents3.Label { Layout.fillWidth: true; text: "Wi-Fi"; font.weight: Font.Medium }
            PlasmaComponents3.Switch {
                checked: enabledConns.wirelessEnabled
                enabled: enabledConns.wirelessHwEnabled
                onToggled: handler.enableWireless(checked)
            }
        }
    }

    // ----- 연결 목록: 연결된 것 먼저, 그다음 신호 센 순서 (KDE 정렬 그대로) -----
    Rectangle {
        Layout.fillWidth: true
        radius: net.ui.unit * 3
        color: net.ui.tint(0.045)
        implicitHeight: list.contentHeight
        clip: true

        ListView {
            id: list
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: contentHeight
            interactive: false
            model: proxy
            delegate: Item {
                id: row
                required property var model
                required property int index
                readonly property bool connected: model.ConnectionState === PlasmaNM.Enums.Activated
                readonly property bool connecting: model.ConnectionState === PlasmaNM.Enums.Activating
                readonly property bool wifi: model.Type === PlasmaNM.Enums.Wireless
                readonly property bool needsPassword: !model.Uuid && wifi && model.SecurityType !== PlasmaNM.Enums.NONE
                readonly property bool asking: net.askFor === model.ItemUniqueName
                width: list.width
                implicitHeight: col.implicitHeight + net.ui.unit * 4
                height: implicitHeight

                Rectangle {
                    anchors.fill: parent
                    color: net.ui.tint(rowMouse.pressed ? 0.08 : 0.04)
                    visible: rowMouse.containsMouse && !row.connected
                }
                Rectangle {   // 줄 사이 가는 선
                    visible: row.index > 0
                    anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: net.ui.unit * 3 + Kirigami.Units.gridUnit * 1.45 + net.ui.unit * 3 }
                    height: 1
                    color: net.ui.tint(0.07)
                }
                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !row.connected
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (row.needsPassword) { net.askFor = row.asking ? "" : row.model.ItemUniqueName; return }
                        if (row.model.Uuid) handler.activateConnection(row.model.ConnectionPath, row.model.DevicePath, row.model.SpecificPath)
                        else handler.addAndActivateConnection(row.model.DevicePath, row.model.SpecificPath, "")
                    }
                }
                ColumnLayout {
                    id: col
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: net.ui.unit * 3; rightMargin: net.ui.unit * 3 }
                    spacing: net.ui.unit * 2
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: net.ui.unit * 3
                        Rectangle {
                            implicitWidth: Kirigami.Units.gridUnit * 1.45
                            implicitHeight: implicitWidth
                            radius: width * 0.3
                            color: row.connected ? Kirigami.Theme.highlightColor : net.ui.tint(0.08)
                            Kirigami.Icon {
                                anchors.centerIn: parent
                                width: Math.round(parent.width * 0.62); height: width
                                source: row.model.ConnectionIcon
                                isMask: true
                                color: row.connected ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                text: row.model.Name
                                font.weight: row.connected ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }
                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                text: row.connected ? "연결됨"
                                    : row.connecting ? "연결하는 중…"
                                    : [row.model.Uuid ? "저장됨" : "", row.wifi && row.model.SecurityType !== PlasmaNM.Enums.NONE ? "암호" : (row.wifi ? "공개" : "")]
                                        .filter(t => t).join(" · ")
                                visible: text !== ""
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                opacity: 0.6
                            }
                        }
                        // 와이파이 신호 막대 (연결된 줄은 "끊기")
                        PlasmaComponents3.Label {
                            visible: row.wifi && !row.connected
                            text: row.model.Signal + "%"
                            opacity: 0.5
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                        }
                        Rectangle {
                            visible: row.connected
                            implicitWidth: offLabel.implicitWidth + Kirigami.Units.gridUnit * 1.2
                            implicitHeight: Kirigami.Units.gridUnit * 1.5
                            radius: net.ui.unit * 2
                            color: net.ui.tint(offMouse.pressed ? 0.16 : offMouse.containsMouse ? 0.11 : 0.07)
                            PlasmaComponents3.Label { id: offLabel; anchors.centerIn: parent; text: "끊기"; font.weight: Font.Medium }
                            MouseArea {
                                id: offMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: handler.deactivateConnection(row.model.ConnectionPath, row.model.DevicePath)
                            }
                        }
                    }
                    // 암호 칸 (처음 연결하는 잠긴 와이파이)
                    RowLayout {
                        visible: row.asking
                        Layout.fillWidth: true
                        Layout.leftMargin: Kirigami.Units.gridUnit * 1.45 + net.ui.unit * 3
                        spacing: net.ui.unit * 2
                        PlasmaComponents3.TextField {
                            id: pw
                            Layout.fillWidth: true
                            echoMode: TextInput.Password
                            placeholderText: "암호"
                            onVisibleChanged: if (visible) { text = ""; forceActiveFocus() }
                            onAccepted: go.clicked()
                        }
                        PlasmaComponents3.Button {
                            id: go
                            text: "연결"
                            enabled: pw.text.length >= 8 || row.model.SecurityType === PlasmaNM.Enums.StaticWep
                            onClicked: {
                                handler.addAndActivateConnection(row.model.DevicePath, row.model.SpecificPath, pw.text)
                                pw.text = ""
                                net.askFor = ""
                            }
                        }
                    }
                }
            }
        }
    }

    // ----- 자세한 설정 -----
    Rectangle {
        Layout.fillWidth: true
        radius: net.ui.unit * 3
        color: net.ui.tint(moreMouse.containsMouse ? 0.07 : 0.045)
        implicitHeight: Kirigami.Units.gridUnit * 2.3
        PlasmaComponents3.Label {
            anchors { left: parent.left; leftMargin: net.ui.unit * 3; verticalCenter: parent.verticalCenter }
            text: "네트워크 설정 열기"
        }
        Kirigami.Icon {
            anchors { right: parent.right; rightMargin: net.ui.unit * 3; verticalCenter: parent.verticalCenter }
            width: Kirigami.Units.iconSizes.small; height: width
            source: "go-next-symbolic"; opacity: 0.4
        }
        MouseArea {
            id: moreMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { net.ui.collapse(); net.ui.run("systemsettings kcm_networkmanagement") }
        }
    }
}
