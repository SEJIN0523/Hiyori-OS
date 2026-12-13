/*
 * Hiyori 시작 메뉴 (2026-12-08): Hiyori 관리와 같은 모양의 둥근 칸 · 옅은 바탕 · 강조색 하나
 *  - 머리: 내 이름 + 검색 (치는 대로 바로 찾음, 한글 초성 검색 가능, Enter = 첫 번째 앱 실행)
 *  - 즐겨찾기 / 모든 앱: 아이콘 격자. 앱을 오른쪽 버튼으로 누르면 즐겨찾기에 넣기 / 빼기
 *  - 아래: 잠금 · 잠자기 · 다시 시작 · 끄기 · 로그아웃 (다시 시작 · 끄기 · 로그아웃은 한 번 더 눌러 확인)
 * 앱 목록은 /usr/libexec/hiyori/apps-list, 실행은 Plasma의 시작 메뉴와 같은 KIO 경로를 사용.
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.private.kicker as Kicker
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    property var apps: []
    property var user: ({ name: "", login: "", avatar: "" })
    property string query: ""
    property string page: "fav"          // fav | all
    property string confirm: ""          // 한 번 더 눌러야 하는 전원 동작
    property int nonce: 0
    property bool removing: false
    property string appListJson: ""

    readonly property real unit: Kirigami.Units.smallSpacing
    readonly property real appIconSize: Math.max(44, Kirigami.Units.iconSizes.medium)
    // 얇은 막대(위쪽 막대)에서는 작은 日 로고 + 누를 때 옅은 바탕. 글자는 없음 (2026-12-09 사용자 요청)
    readonly property bool thin: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
                                 && Plasmoid.configuration.showLabel

    function tint(a) { const c = Kirigami.Theme.textColor; return Qt.rgba(c.r, c.g, c.b, a) }
    function sh(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'" }
    function run(cmd) { nonce += 1; exec.connectSource(cmd + " #" + nonce) }

    Kicker.SimpleFavoritesModel { id: appLauncher }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            if (source.indexOf("apps-list --remove ") !== -1) {
                root.removing = false
                root.run("/usr/bin/python3 /usr/libexec/hiyori/apps-list")
                return
            }
            if (source.startsWith("systemd-cat ")) {
                if (data["exit code"] !== 0)
                    console.warn("hiyori-launcher: app launch failed:", source, data["stderr"])
                return
            }
            if (!source.startsWith("/usr/bin/python3 /usr/libexec/hiyori/apps-list #")) return
            const output = data["stdout"]
            if (output === root.appListJson) return
            try {
                const j = JSON.parse(output)
                root.appListJson = output
                root.user = j.user
                root.apps = j.apps
            } catch (e) {
                console.warn("hiyori-launcher: apps-list parse failed:", e)
            }
        }
    }

    // 한글 초성: "ㅁㅁㅈ" → 메모장
    readonly property var cho: ["ㄱ","ㄲ","ㄴ","ㄷ","ㄸ","ㄹ","ㅁ","ㅂ","ㅃ","ㅅ","ㅆ","ㅇ","ㅈ","ㅉ","ㅊ","ㅋ","ㅌ","ㅍ","ㅎ"]
    function initials(s) {
        let out = ""
        for (const ch of s) {
            const c = ch.charCodeAt(0)
            out += (c >= 0xAC00 && c <= 0xD7A3) ? cho[Math.floor((c - 0xAC00) / 588)] : ch
        }
        return out
    }
    function byId(id) {
        for (const a of apps) if (a.id === id) return a
        return null
    }
    readonly property var favorites: {
        const out = []
        for (const id of Plasmoid.configuration.favorites) {
            const a = byId(id)
            if (a) out.push(a)
        }
        return out
    }
    readonly property var shown: {
        const q = query.trim().toLowerCase()
        if (q === "") return page === "fav" ? favorites : apps
        const hits = []
        for (const a of apps) {
            const name = a.name.toLowerCase()
            const hay = [name, a.generic.toLowerCase(), a.keywords.toLowerCase(), a.id.toLowerCase()].join(" ")
            let score = -1
            if (name.startsWith(q)) score = 0
            else if (initials(a.name).startsWith(q)) score = 1
            else if (name.indexOf(q) !== -1) score = 2
            else if (hay.indexOf(q) !== -1 || initials(a.name).indexOf(q) !== -1) score = 3
            if (score >= 0) hits.push([score, a])
        }
        hits.sort((x, y) => x[0] - y[0])
        return hits.map(h => h[1])
    }

    function launch(app) {
        if (!app) return
        appLauncher.favorites = [app.path]
        if (!appLauncher.trigger(0, "", null)) {
            // KService에 아직 등록되지 않은 앱에는 기존 .desktop 경로를 사용합니다.
            run("systemd-cat --identifier=hiyori-launcher gio launch " + sh(app.path))
        }
        root.expanded = false
    }
    function removeApp(app) {
        if (!app || !app.flatpak || removing) return
        removing = true
        root.expanded = false
        run("/usr/bin/python3 /usr/libexec/hiyori/apps-list --remove " + sh(app.flatpak))
    }
    function isFavorite(id) { return Plasmoid.configuration.favorites.indexOf(id) !== -1 }
    function toggleFavorite(id) {
        const f = Plasmoid.configuration.favorites.slice()
        const i = f.indexOf(id)
        if (i === -1) f.push(id); else f.splice(i, 1)
        Plasmoid.configuration.favorites = f
    }
    function power(action) {
        const confirmNeeded = ["reboot", "off", "logout"]
        if (confirmNeeded.indexOf(action) !== -1 && confirm !== action) { confirm = action; return }
        confirm = ""
        root.expanded = false
        const shutdown = "dbus-send --session --type=method_call --dest=org.kde.Shutdown /Shutdown org.kde.Shutdown."
        if (action === "lock") run("loginctl lock-session")
        else if (action === "sleep") run("systemctl suspend")
        else if (action === "reboot") run(shutdown + "logoutAndReboot")
        else if (action === "off") run(shutdown + "logoutAndShutdown")
        else if (action === "logout") run(shutdown + "logout")
    }

    onExpandedChanged: {
        if (root.expanded) {
            query = ""
            page = "fav"
            confirm = ""
            run("/usr/bin/python3 /usr/libexec/hiyori/apps-list")
        }
    }
    Component.onCompleted: run("/usr/bin/python3 /usr/libexec/hiyori/apps-list")

    // ---------- 막대의 버튼: 日 로고 ----------
    compactRepresentation: MouseArea {
        id: compact
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        Layout.minimumWidth: root.thin ? compactRow.implicitWidth + Kirigami.Units.gridUnit * 0.8 : height
        Layout.preferredWidth: Layout.minimumWidth

        Rectangle {
            visible: root.thin
            anchors { fill: parent; topMargin: 3; bottomMargin: 3 }
            radius: 6
            color: root.tint(root.expanded ? 0.12 : compact.containsMouse ? 0.08 : 0)
        }
        Row {
            id: compactRow
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing * 1.5
            Kirigami.Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: root.thin ? Kirigami.Units.iconSizes.small : Math.min(compact.width, compact.height)
                height: width
                source: "hiyori-symbolic"
                active: compact.containsMouse
            }
        }
    }

    // ---------- 펼친 메뉴 ----------
    fullRepresentation: FocusScope {
        id: full
        Layout.preferredWidth: Kirigami.Units.gridUnit * 24
        Layout.preferredHeight: Kirigami.Units.gridUnit * 25
        Layout.minimumWidth: Kirigami.Units.gridUnit * 21
        Layout.minimumHeight: Kirigami.Units.gridUnit * 22
        focus: true

        Connections {
            target: root
            function onExpandedChanged() { if (root.expanded) search.forceActiveFocus() }
        }

        ColumnLayout {
            anchors { fill: parent; margins: root.unit * 4 }
            spacing: root.unit * 2

            // 계정과 검색
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: root.unit
                spacing: root.unit * 3
                Rectangle {
                    implicitWidth: Kirigami.Units.gridUnit * 1.6
                    implicitHeight: implicitWidth
                    radius: width / 2
                    color: Kirigami.Theme.highlightColor
                    clip: true
                    PlasmaComponents3.Label {
                        anchors.centerIn: parent
                        visible: avatar.status !== Image.Ready
                        text: (root.user.name || "?").charAt(0).toUpperCase()
                        color: Kirigami.Theme.highlightedTextColor
                        font.weight: Font.Bold
                    }
                    Image {
                        id: avatar
                        anchors.fill: parent
                        source: root.user.avatar ? "file://" + root.user.avatar : ""
                        fillMode: Image.PreserveAspectCrop
                        visible: status === Image.Ready
                    }
                }
                PlasmaComponents3.Label {
                    text: root.user.name
                    font.weight: Font.Bold
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.45
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
            // 검색 칸: 옅은 바탕의 둥근 칸
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.max(36, Kirigami.Units.gridUnit * 2)
                radius: 8
                color: root.tint(0.07)
                border.width: search.activeFocus ? 2 : 1
                border.color: search.activeFocus ? Kirigami.Theme.highlightColor : root.tint(0.20)
                Kirigami.Icon {
                    id: searchIcon
                    anchors { left: parent.left; leftMargin: root.unit * 2.5; verticalCenter: parent.verticalCenter }
                    width: Kirigami.Units.iconSizes.small
                    height: width
                    source: "search"
                }
                TextInput {
                    id: search
                    anchors { left: searchIcon.right; right: parent.right; leftMargin: root.unit * 2; rightMargin: root.unit * 2; verticalCenter: parent.verticalCenter }
                    color: Kirigami.Theme.textColor
                    selectionColor: Kirigami.Theme.highlightColor
                    selectedTextColor: Kirigami.Theme.highlightedTextColor
                    font: Kirigami.Theme.defaultFont
                    clip: true
                    text: root.query
                    onTextChanged: root.query = text
                    Keys.onReturnPressed: root.launch(grid.currentIndex >= 0 ? root.shown[grid.currentIndex] : root.shown[0])
                    Keys.onEnterPressed: root.launch(grid.currentIndex >= 0 ? root.shown[grid.currentIndex] : root.shown[0])
                    Keys.onDownPressed: if (root.shown.length) { grid.forceActiveFocus(); grid.currentIndex = 0 }
                    Keys.onEscapePressed: root.expanded = false
                    PlasmaComponents3.Label {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: search.text === ""
                        text: "앱 검색 (초성도 돼요)"
                        opacity: 0.80
                    }
                }
            }

            // 즐겨찾기 / 모든 앱 (검색 중에는 "검색 결과")
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: root.unit
                spacing: root.unit * 1.5
                Repeater {
                    model: root.query.trim() === "" ? [["fav", "즐겨찾기"], ["all", "모든 앱"]] : [["search", "검색 결과 " + root.shown.length + "개"]]
                    delegate: Rectangle {
                        id: chip
                        required property var modelData
                        readonly property bool on: modelData[0] === root.page || modelData[0] === "search"
                        implicitWidth: chipLabel.implicitWidth + Kirigami.Units.gridUnit * 1.2
                        implicitHeight: Kirigami.Units.gridUnit * 1.5
                        radius: 6
                        color: root.tint(chipMouse.containsMouse ? 0.10 : 0)
                        Rectangle {
                            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                            height: 2
                            visible: chip.on
                            color: Kirigami.Theme.highlightColor
                        }
                        PlasmaComponents3.Label {
                            id: chipLabel
                            anchors.centerIn: parent
                            text: chip.modelData[1]
                            font.weight: chip.on ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (chip.modelData[0] !== "search") root.page = chip.modelData[0]
                        }
                    }
                }
                Item { Layout.fillWidth: true }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.tint(0.20) }

            // 앱 격자
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                PlasmaComponents3.Label {
                    anchors.centerIn: parent
                    visible: root.shown.length === 0
                    text: root.query.trim() !== "" ? "찾는 앱이 없어요"
                        : root.page === "fav" ? "앱을 오른쪽 버튼으로 눌러 즐겨찾기에 넣어 보세요" : "앱 목록을 읽는 중…"
                    opacity: 0.80
                    wrapMode: Text.Wrap
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                }

                GridView {
                    id: grid
                    anchors.fill: parent
                    readonly property int columns: Math.max(2, Math.min(4, Math.floor(width / (Kirigami.Units.gridUnit * 4.7))))
                    cellWidth: Math.floor(width / columns)
                    cellHeight: root.appIconSize + Math.max(44, Kirigami.Units.gridUnit * 2.4)
                    model: root.shown
                    currentIndex: -1
                    keyNavigationWraps: false
                    boundsBehavior: Flickable.StopAtBounds
                    QQC2.ScrollBar.vertical: PlasmaComponents3.ScrollBar {}
                    Keys.onReturnPressed: root.launch(root.shown[currentIndex])
                    Keys.onEnterPressed: root.launch(root.shown[currentIndex])
                    Keys.onEscapePressed: root.expanded = false
                    Keys.onUpPressed: event => {
                        if (currentIndex < columns) search.forceActiveFocus()
                        else event.accepted = false
                    }
                    onModelChanged: currentIndex = -1

                    delegate: Item {
                        id: cell
                        required property var modelData
                        required property int index
                        width: grid.cellWidth
                        height: grid.cellHeight
                        Rectangle {
                            anchors { fill: parent; margins: root.unit }
                            radius: root.unit * 2.5
                            color: root.tint(cellMouse.pressed ? 0.15 : cellMouse.containsMouse ? 0.09 : 0)
                            border.width: grid.currentIndex === cell.index && grid.activeFocus ? 2 : 0
                            border.color: Kirigami.Theme.highlightColor
                        }
                        ColumnLayout {
                            anchors { fill: parent; margins: root.unit * 2 }
                            spacing: root.unit
                            Kirigami.Icon {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: root.appIconSize
                                implicitHeight: implicitWidth
                                roundToIconSize: false
                                source: cell.modelData.icon
                            }
                            PlasmaComponents3.Label {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignTop
                                text: cell.modelData.name
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.92
                            }
                        }
                        // 즐겨찾기 표시: 강조색 작은 점
                        Rectangle {
                            visible: root.page === "all" && root.query === "" && root.isFavorite(cell.modelData.id)
                            anchors { top: parent.top; right: parent.right; margins: root.unit * 2.5 }
                            width: 6; height: 6; radius: 3
                            color: Kirigami.Theme.highlightColor
                        }
                        MouseArea {
                            id: cellMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: mouseEvent => {
                                if (mouseEvent.button === Qt.RightButton) cellMenu.openRelative()
                                else root.launch(cell.modelData)
                            }
                        }
                        PlasmaComponents3.ToolTip {
                            text: cell.modelData.generic || cell.modelData.name
                            visible: cellMouse.containsMouse && cell.modelData.generic !== ""
                        }
                        PlasmaExtras.Menu {
                            id: cellMenu
                            visualParent: cell
                            PlasmaExtras.MenuItem {
                                text: root.isFavorite(cell.modelData.id) ? "즐겨찾기에서 빼기" : "즐겨찾기에 넣기"
                                icon: root.isFavorite(cell.modelData.id) ? "bookmark-remove" : "bookmark-new"
                                onClicked: root.toggleFavorite(cell.modelData.id)
                            }
                            PlasmaExtras.MenuItem {
                                text: "앱 제거…"
                                icon: "edit-delete"
                                visible: !!cell.modelData.flatpak
                                enabled: !root.removing
                                onClicked: root.removeApp(cell.modelData)
                            }
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: root.tint(0.20) }

            // 전원 줄
            RowLayout {
                Layout.fillWidth: true
                spacing: root.unit * 1.5
                Repeater {
                    model: [["lock", "잠금", "system-lock-screen"], ["sleep", "잠자기", "system-suspend"],
                            ["reboot", "다시 시작", "system-reboot"], ["off", "끄기", "system-shutdown"]]
                    delegate: Rectangle {
                        id: pw
                        required property var modelData
                        readonly property bool asking: root.confirm === modelData[0]
                        Layout.fillWidth: true
                        implicitHeight: Kirigami.Units.gridUnit * 2
                        radius: root.unit * 2.5
                        color: asking ? Kirigami.Theme.highlightColor : root.tint(pwMouse.pressed ? 0.14 : pwMouse.containsMouse ? 0.1 : 0)
                        RowLayout {
                            anchors.centerIn: parent
                            spacing: root.unit * 1.5
                            Kirigami.Icon {
                                implicitWidth: Kirigami.Units.iconSizes.small
                                implicitHeight: implicitWidth
                                source: pw.modelData[2]
                                color: pw.asking ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                isMask: true
                            }
                            PlasmaComponents3.Label {
                                text: pw.asking ? "한 번 더" : pw.modelData[1]
                                font.weight: pw.asking ? Font.DemiBold : Font.Normal
                                color: pw.asking ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                            }
                        }
                        MouseArea {
                            id: pwMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.power(pw.modelData[0])
                        }
                    }
                }
                // 로그아웃: 작은 버튼
                Rectangle {
                    implicitWidth: implicitHeight
                    implicitHeight: Kirigami.Units.gridUnit * 2
                    radius: root.unit * 2.5
                    color: root.confirm === "logout" ? Kirigami.Theme.highlightColor
                         : root.tint(loMouse.pressed ? 0.14 : loMouse.containsMouse ? 0.1 : 0)
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: Kirigami.Units.iconSizes.small
                        height: width
                        source: "system-log-out"
                        isMask: true
                        color: root.confirm === "logout" ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                    }
                    MouseArea {
                        id: loMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.power("logout")
                    }
                    PlasmaComponents3.ToolTip {
                        text: root.confirm === "logout" ? "한 번 더 누르면 로그아웃" : "로그아웃"
                        visible: loMouse.containsMouse
                    }
                }
            }
        }
    }
}
