/*
 * Hiyori 글자 탭: 열린 창을 앱 이름 글자로 나란히 (위쪽 막대용, 2026-12-08 시안)
 *  - 지금 쓰는 창은 굵은 글자 + 강조색 밑줄, 내려 둔 창은 흐리게
 *  - 누르기: 그 창으로 (지금 창이면 내려 두기). 같은 앱 창이 여럿이면 누를 때마다 다음 창으로
 *  - 가운데 버튼: 닫기 · 오른쪽 버튼: 새 창 / 내려 두기 / 닫기
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation
    Plasmoid.constraintHints: Plasmoid.CanFillArea

    readonly property real tabMax: Kirigami.Units.gridUnit * 9

    TaskManager.VirtualDesktopInfo { id: desktopInfo }
    TaskManager.ActivityInfo { id: activityInfo }

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        filterByVirtualDesktop: true
        filterByActivity: true
        filterByScreen: false
        virtualDesktop: desktopInfo.currentDesktop
        activity: activityInfo.currentActivity
    }

    function idx(row, child) {
        return child === undefined ? tasks.makeModelIndex(row) : tasks.makeModelIndex(row, child)
    }
    function childActive(row, count) {
        for (let i = 0; i < count; i++)
            if (tasks.data(idx(row, i), TaskManager.AbstractTasksModel.IsActive)) return i
        return -1
    }
    // 누르기: 창 하나면 앞으로 / 내려 두기, 여럿이면 다음 창으로 돌아가며
    function press(row, group, count, active, minimized) {
        if (!group) {
            if (active && !minimized) tasks.requestToggleMinimized(idx(row))
            else tasks.requestActivate(idx(row))
            return
        }
        const a = childActive(row, count)
        tasks.requestActivate(idx(row, a < 0 ? 0 : (a + 1) % count))
    }
    // 닫기: 창 하나면 그 창, 여럿이면 지금 창(없으면 첫 창)
    function closeOne(row, group, count) {
        if (!group) { tasks.requestClose(idx(row)); return }
        const a = childActive(row, count)
        tasks.requestClose(idx(row, a < 0 ? 0 : a))
    }

    fullRepresentation: Item {
        Layout.fillHeight: true
        Layout.preferredWidth: tabRow.implicitWidth
        Layout.minimumWidth: Math.min(tabRow.implicitWidth, Kirigami.Units.gridUnit * 4)
        Layout.maximumWidth: tabRow.implicitWidth

        Row {
            id: tabRow
            height: parent.height
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: tasks
                delegate: Item {
                    id: tab
                    required property int index
                    required property var model
                    readonly property bool isGroup: model.IsGroupParent === true
                    readonly property int count: isGroup ? (model.ChildCount || 0) : 1
                    readonly property bool active: model.IsActive === true
                    readonly property bool minimized: model.IsMinimized === true
                    readonly property bool attention: model.IsDemandingAttention === true
                    readonly property string name: (model.AppName && model.AppName !== "") ? model.AppName : (model.display || "")

                    visible: model.IsLauncher !== true
                    height: tabRow.height
                    width: visible ? Math.min(root.tabMax, label.implicitWidth + (countLabel.visible ? countLabel.implicitWidth + 4 : 0)
                                              + Kirigami.Units.gridUnit) : 0

                    Rectangle {
                        anchors { fill: parent; topMargin: 3; bottomMargin: 3 }
                        radius: 5
                        color: Kirigami.Theme.textColor
                        opacity: mouse.pressed ? 0.12 : mouse.containsMouse ? 0.07 : 0
                    }
                    Row {
                        anchors.centerIn: parent
                        spacing: 4
                        width: Math.min(implicitWidth, tab.width - Kirigami.Units.gridUnit * 0.6)
                        PlasmaComponents3.Label {
                            id: label
                            width: Math.min(implicitWidth, tab.width - Kirigami.Units.gridUnit * 0.6
                                            - (countLabel.visible ? countLabel.implicitWidth + 4 : 0))
                            text: tab.name
                            elide: Text.ElideRight
                            font.weight: tab.active ? Font.DemiBold : Font.Normal
                            opacity: tab.active ? 1 : tab.minimized ? 0.45 : 0.72
                        }
                        PlasmaComponents3.Label {
                            id: countLabel
                            visible: tab.count > 1
                            text: tab.count
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            opacity: 0.5
                            anchors.verticalCenter: label.verticalCenter
                        }
                    }
                    // 지금 창: 강조색 밑줄 · 알림이 있는 창: 강조색 점
                    Rectangle {
                        visible: tab.active && !tab.minimized
                        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                        width: Math.min(label.width + (countLabel.visible ? countLabel.width + 4 : 0), tab.width - 8)
                        height: 2
                        radius: 1
                        color: Kirigami.Theme.highlightColor
                    }
                    Rectangle {
                        visible: tab.attention && !tab.active
                        anchors { top: parent.top; right: parent.right; topMargin: 4; rightMargin: 2 }
                        width: 5; height: 5; radius: 2.5
                        color: Kirigami.Theme.highlightColor
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onClicked: mouseEvent => {
                            if (mouseEvent.button === Qt.MiddleButton) root.closeOne(tab.index, tab.isGroup, tab.count)
                            else if (mouseEvent.button === Qt.RightButton) menu.openRelative()
                            else root.press(tab.index, tab.isGroup, tab.count, tab.active, tab.minimized)
                        }
                    }
                    PlasmaComponents3.ToolTip {
                        text: tab.isGroup ? tab.name + " · 창 " + tab.count + "개" : (tab.model.display || tab.name)
                        visible: mouse.containsMouse
                    }

                    PlasmaExtras.Menu {
                        id: menu
                        visualParent: tab
                        PlasmaExtras.MenuItem {
                            text: "새 창"
                            icon: "window-new"
                            onClicked: tasks.requestNewInstance(root.idx(tab.index))
                        }
                        PlasmaExtras.MenuItem {
                            visible: !tab.isGroup
                            text: tab.minimized ? "다시 보이기" : "내려 두기"
                            icon: "window-minimize"
                            onClicked: tasks.requestToggleMinimized(root.idx(tab.index))
                        }
                        PlasmaExtras.MenuItem {
                            text: tab.isGroup ? "창 " + tab.count + "개 모두 닫기" : "닫기"
                            icon: "window-close"
                            onClicked: tasks.requestClose(root.idx(tab.index))
                        }
                    }
                }
            }
        }
    }
}
