import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Hiyori 탐색기: 내 컴퓨터 화면의 폴더 칸 (큰 폴더 그림 + 이름)
Rectangle {
    property var app
    id: ft
    property string name
    property string icon
    signal activated()
    signal middle()
    signal context()
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: ftCol.implicitHeight + app.unit * 5
    radius: app.unit * 3
    color: app.tint(ftMouse.pressed ? 0.1 : ftMouse.containsMouse ? 0.07 : 0.045)
    ColumnLayout {
        id: ftCol
        anchors.centerIn: parent
        width: parent.width - app.unit * 2
        spacing: app.unit
        Kirigami.Icon { Layout.alignment: Qt.AlignHCenter; implicitWidth: Kirigami.Units.iconSizes.large; implicitHeight: implicitWidth; source: ft.icon }
        QQC2.Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: ft.name; elide: Text.ElideMiddle }
    }
    MouseArea {
        id: ftMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => m.button === Qt.RightButton ? ft.context() : m.button === Qt.MiddleButton ? ft.middle() : ft.activated()
    }
}
