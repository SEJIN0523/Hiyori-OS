import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Hiyori 탐색기: 왼쪽 목록 한 줄 (가운데 단추면 새 탭, 오른쪽 단추면 메뉴, 파일을 끌어다 놓으면 그 폴더로)
Rectangle {
    property var app
    id: si
    property string label
    property string icon
    property bool current: false
    signal activated()
    signal context()
    Layout.fillWidth: true
    implicitHeight: app.sideRowHeight
    radius: miyabiTokens.radius.selection
    color: current ? Qt.alpha(Kirigami.Theme.highlightColor, 0.19)
                   : siMouse.containsMouse ? app.tint(0.08) : "transparent"
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: activated()
    Keys.onReturnPressed: activated()
    Keys.onSpacePressed: activated()
    RowLayout {
        anchors { fill: parent; leftMargin: app.unit * 2.5; rightMargin: app.unit * 2 }
        spacing: app.unit * 2.5
        Kirigami.Icon {
            source: si.icon
            isMask: true
            color: Kirigami.Theme.textColor
            implicitWidth: app.sidebarIconSize
            implicitHeight: implicitWidth
        }
        QQC2.Label { Layout.fillWidth: true; text: si.label; elide: Text.ElideRight; font.weight: si.current ? Font.Medium : Font.Normal }
    }
    MouseArea {
        id: siMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: m => m.button === Qt.RightButton ? si.context() : m.button === Qt.MiddleButton ? app.newTab(si.objectName) : si.activated()
    }
    // 파일을 끌어다 놓으면 그 폴더로 (휴지통이면 휴지통으로)
    DropArea {
        id: siDrop
        anchors.fill: parent
        enabled: si.objectName !== "computer:"
        onDropped: drop => app.dropOn(drop, si.objectName)
    }
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "transparent"
        border.width: 2
        border.color: Kirigami.Theme.highlightColor
        visible: siDrop.containsDrag || si.activeFocus
    }
}
