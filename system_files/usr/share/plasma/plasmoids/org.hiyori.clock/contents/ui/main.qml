/*
 * Hiyori 시계: 위에 시간, 아래 날짜. 두 줄의 글자 크기와 굵기가 같고 오른쪽으로 정렬. 누르면 달력.
 * dalbit-os의 시계 위젯을 바탕으로 했습니다. KDE 기본 시계는 날짜를 더 작게 그리고 가운데로 맞추며,
 * 이를 바꾸는 설정이 없어 따로 둡니다.
 * 달력은 KDE 달력 부품을 별도 파일(Calendar.qml)로 불러와, 혹시 불러오지 못해도 시계는 그대로 동작.
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    property date now: new Date()
    readonly property var korean: Qt.locale("ko_KR")
    readonly property string timeText: now.toLocaleTimeString(korean, "AP h:mm")
    readonly property string dateText: now.toLocaleDateString(korean, "M월 d일 (ddd)")

    Plasmoid.icon: "preferences-system-time"
    toolTipMainText: now.toLocaleDateString(korean, "yyyy년 M월 d일 dddd")
    toolTipSubText: timeText

    Timer {
        // 분이나 날짜가 바뀌었을 때만 화면을 갱신
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const d = new Date()
            if (d.getMinutes() !== root.now.getMinutes() || d.getDate() !== root.now.getDate()) {
                root.now = d
            }
        }
    }

    compactRepresentation: MouseArea {
        id: compact
        // 위쪽 막대는 패널 테마의 안쪽 여백이 달라져도 한 줄을 유지합니다.
        readonly property bool oneLine: Plasmoid.location === PlasmaCore.Types.TopEdge
                                        || height < Kirigami.Units.gridUnit * 1.4
        // 두 줄일 때의 글자 크기: 기본 크기를 쓰되, 높이가 모자라면 두 줄이 들어가도록 줄임
        readonly property int twoLinePixelSize: Math.max(9, Math.min(Kirigami.Theme.defaultFont.pixelSize, Math.floor(height / 2.5)))
        Layout.minimumWidth: (oneLine ? line.implicitWidth : labels.implicitWidth) + Kirigami.Units.smallSpacing * 2
        Layout.preferredWidth: Layout.minimumWidth
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded

        Row {
            id: line
            visible: compact.oneLine
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing * 2

            PlasmaComponents3.Label {
                text: root.dateText
                font.weight: Font.Medium
            }
            PlasmaComponents3.Label {
                text: root.timeText
                font.weight: Font.Medium
            }
        }

        Column {
            id: labels
            visible: !compact.oneLine
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: Kirigami.Units.smallSpacing
            spacing: 0

            PlasmaComponents3.Label {
                anchors.right: parent.right
                horizontalAlignment: Text.AlignRight
                text: root.timeText
                font.weight: Font.Medium
                font.pixelSize: compact.twoLinePixelSize
                lineHeight: 1.05
            }
            PlasmaComponents3.Label {
                anchors.right: parent.right
                horizontalAlignment: Text.AlignRight
                text: root.dateText
                font.weight: Font.Medium
                font.pixelSize: compact.twoLinePixelSize
                lineHeight: 1.05
            }
        }
    }

    fullRepresentation: Item {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredHeight: Kirigami.Units.gridUnit * 21
        Layout.minimumWidth: Kirigami.Units.gridUnit * 16
        Layout.minimumHeight: Kirigami.Units.gridUnit * 17

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                text: root.now.toLocaleDateString(root.korean, "yyyy년 M월 d일 dddd")
                font.weight: Font.DemiBold
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.15
            }
            Loader {
                Layout.fillWidth: true
                Layout.fillHeight: true
                source: "Calendar.qml"
                onLoaded: item.today = Qt.binding(() => root.now)
            }
        }
    }
}
