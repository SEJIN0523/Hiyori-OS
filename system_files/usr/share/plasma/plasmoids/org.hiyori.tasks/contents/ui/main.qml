/*
 * Hiyori 글자 탭: 열린 창을 앱 이름 글자로 나란히 (위쪽 막대용, 2026-12-08 시안)
 *  - 지금 쓰는 창은 굵은 글자 + 강조색 밑줄, 내려 둔 창은 흐리게
 *  - 누르기: 그 창으로 (지금 창이면 내려 두기). 같은 앱 창이 여럿이면 누를 때마다 다음 창으로
 *  - 가운데 버튼: 닫기 · 오른쪽 버튼: 새 창 / 이름 바꾸기 / 고정 · 고정 풀기 / 내려 두기 / 닫기
 *  - 고정한 앱(기본: 파일 · 콘솔 · 브라우저)은 안 열려 있어도 흐린 글자로 보이고, 누르면 실행 (2026-12-09)
 *  - 탭 이름은 사용자가 정함: 예) Steam → "게임". 설정 names = "앱ID=이름" 목록
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.plasma.plasma5support as P5Support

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
        launcherList: Plasmoid.configuration.launchers
        onLauncherListChanged: {
            if (JSON.stringify(launcherList) !== JSON.stringify(Plasmoid.configuration.launchers))
                Plasmoid.configuration.launchers = launcherList
        }
    }

    // ----- 탭 이름 (사용자가 정한 이름 > 앱 이름) -----
    readonly property var names: {
        const out = {}
        for (const line of Plasmoid.configuration.names) {
            const i = line.indexOf("=")
            if (i > 0) out[line.slice(0, i)] = line.slice(i + 1)
        }
        return out
    }
    function nameFor(appId, appName, title) {
        const id = String(appId || "").replace(/\.desktop$/, "")
        if (id !== "" && names[id]) return names[id]
        return (appName && appName !== "") ? appName : (title || "")
    }
    function setName(appId, label) {
        const id = String(appId || "").replace(/\.desktop$/, "")
        if (id === "") return
        const out = []
        for (const line of Plasmoid.configuration.names)
            if (!line.startsWith(id + "=")) out.push(line)
        const t = label.trim().replace(/[=,]/g, " ")
        if (t !== "") out.push(id + "=" + t)
        Plasmoid.configuration.names = out
    }
    // 이름 바꾸기 창 (kdialog). 비워 두면 원래 앱 이름으로
    property string renaming: ""
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (data["exit code"] === 0 && root.renaming !== "") root.setName(root.renaming, data["stdout"].replace(/\n$/, ""))
            root.renaming = ""
        }
    }
    function sh(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function askName(appId, appName, current) {
        renaming = String(appId || "").replace(/\.desktop$/, "")
        exec.connectSource("kdialog --title 'Hiyori 글자 탭' --inputbox "
            + sh(appName + "의 탭 이름 (비우면 원래 이름)") + " " + sh(current) + " #" + Date.now())
    }
    function pinned(url) { return url && tasks.launcherPosition(url) !== -1 }
    function togglePin(url) {
        if (!url) return
        if (pinned(url)) tasks.requestRemoveLauncher(url); else tasks.requestAddLauncher(url)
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
                    readonly property bool launcher: model.IsLauncher === true      // 고정했지만 안 열려 있음
                    readonly property string name: root.nameFor(model.AppId, model.AppName, model.display)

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
                            opacity: tab.active ? 1 : (tab.minimized || tab.launcher) ? 0.45 : 0.72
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
                            if (mouseEvent.button === Qt.MiddleButton) { if (!tab.launcher) root.closeOne(tab.index, tab.isGroup, tab.count) }
                            else if (mouseEvent.button === Qt.RightButton) menu.openRelative()
                            else if (tab.launcher) tasks.requestActivate(root.idx(tab.index))
                            else root.press(tab.index, tab.isGroup, tab.count, tab.active, tab.minimized)
                        }
                    }
                    PlasmaComponents3.ToolTip {
                        text: tab.launcher ? (tab.model.AppName || tab.name) + " 열기"
                            : tab.isGroup ? tab.name + " · 창 " + tab.count + "개" : (tab.model.display || tab.name)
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
                            text: "이름 바꾸기…"
                            icon: "edit-rename"
                            onClicked: root.askName(tab.model.AppId, tab.model.AppName || tab.name, tab.name)
                        }
                        PlasmaExtras.MenuItem {
                            visible: !!tab.model.LauncherUrlWithoutIcon
                            text: root.pinned(tab.model.LauncherUrlWithoutIcon) ? "고정 풀기" : "작업 표시줄에 고정"
                            icon: root.pinned(tab.model.LauncherUrlWithoutIcon) ? "window-unpin" : "window-pin"
                            onClicked: root.togglePin(tab.model.LauncherUrlWithoutIcon)
                        }
                        PlasmaExtras.MenuItem {
                            visible: !tab.isGroup && !tab.launcher
                            text: tab.minimized ? "다시 보이기" : "내려 두기"
                            icon: "window-minimize"
                            onClicked: tasks.requestToggleMinimized(root.idx(tab.index))
                        }
                        PlasmaExtras.MenuItem {
                            visible: !tab.launcher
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
