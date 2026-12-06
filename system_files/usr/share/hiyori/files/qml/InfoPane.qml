/*
 * Hiyori 탐색기: 오른쪽 정보 칸 (Ctrl+I로 켜고 끔)
 * 하나를 고르면 큰 미리보기 · 종류 · 크기 · 사진 해상도 · 날짜 · 위치, 폴더는 크기와 항목 수를 뒤에서 계산.
 * 여럿이면 개수와 합계, 아무것도 안 골랐으면 지금 폴더의 정보.
 */
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Rectangle {
    id: ip
    property var app
    readonly property var picked: app ? (app.selRev, app.selected()) : []
    property var d: ({})
    property string folderSize: ""
    property string folderCount: ""
    property int token: -1

    radius: Kirigami.Units.smallSpacing * 3
    color: app ? app.tint(0.04) : "transparent"

    function reload() {
        if (!visible || !app || !app.inFolder) return
        const target = picked.length === 1 ? picked[0].path : (picked.length === 0 ? app.tab.path : "")
        folderSize = ""
        folderCount = ""
        if (target === "") { d = ({}); return }
        d = app.fs.details(target)
        if (d.dir) {
            folderSize = "계산 중…"
            token = app.fs.folderSize(target)
        }
    }
    onPickedChanged: reloadLater.restart()
    onVisibleChanged: if (visible) reload()
    Timer { id: reloadLater; interval: 120; onTriggered: ip.reload() }   // 화살표로 빠르게 넘길 때 몰아서 한 번
    Connections {
        target: ip.app ? ip.app.fs : null
        function onSizeDone(t, size, count) { if (t === ip.token) { ip.folderSize = size; ip.folderCount = count } }
    }
    Connections {
        target: ip.app
        function onTabChanged() { reloadLater.restart() }
    }

    component Row2: RowLayout {
        property string k
        property string v
        visible: v !== ""
        Layout.fillWidth: true
        QQC2.Label { text: k; opacity: 0.55; Layout.preferredWidth: Kirigami.Units.gridUnit * 4; font.pointSize: Kirigami.Theme.smallFont.pointSize }
        QQC2.Label { Layout.fillWidth: true; text: v; wrapMode: Text.WrapAnywhere; font.pointSize: Kirigami.Theme.smallFont.pointSize }
    }

    ColumnLayout {
        anchors { fill: parent; margins: Kirigami.Units.largeSpacing }
        spacing: Kirigami.Units.smallSpacing * 2

        // 여러 개를 골랐을 때
        ColumnLayout {
            visible: ip.picked.length > 1
            Layout.fillWidth: true
            Kirigami.Icon { Layout.alignment: Qt.AlignHCenter; source: "edit-select-all"; implicitWidth: Kirigami.Units.iconSizes.huge; implicitHeight: implicitWidth; opacity: 0.6 }
            QQC2.Label {
                Layout.alignment: Qt.AlignHCenter
                text: ip.picked.length + "개 선택"
                font.weight: Font.DemiBold
            }
            QQC2.Label {
                Layout.alignment: Qt.AlignHCenter
                opacity: 0.6
                text: {
                    let t = 0, dirs = 0
                    for (const e of ip.picked) { t += e.size; if (e.dir) dirs++ }
                    return (ip.app ? ip.app.sizeText(t) : "") + (dirs ? " · 폴더 " + dirs + "개 제외" : "")
                }
            }
        }

        // 하나 (또는 지금 폴더)
        ColumnLayout {
            visible: ip.picked.length <= 1 && ip.d.name !== undefined
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing * 2
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 9
                radius: Kirigami.Units.smallSpacing * 2
                color: ip.app ? ip.app.tint(0.04) : "transparent"
                Image {
                    id: big
                    anchors { fill: parent; margins: Kirigami.Units.smallSpacing }
                    source: ip.d.image ? ip.d.url : (ip.d.thumb || "")
                    sourceSize.width: 512
                    sourceSize.height: 512
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    autoTransform: true
                    visible: status === Image.Ready
                }
                Kirigami.Icon {
                    anchors.centerIn: parent
                    visible: !big.visible
                    source: ip.d.icon || ""
                    implicitWidth: Kirigami.Units.iconSizes.enormous * 0.8
                    implicitHeight: implicitWidth
                }
            }
            QQC2.Label {
                Layout.fillWidth: true
                text: ip.d.name || ""
                font.weight: Font.DemiBold
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 3
                elide: Text.ElideRight
            }
            Row2 { k: "종류"; v: ip.d.kind || "" }
            Row2 { k: "크기"; v: ip.d.dir ? ip.folderSize : (ip.d.size || "") }
            Row2 { k: "내용"; v: ip.d.dir ? ip.folderCount : "" }
            Row2 { k: "해상도"; v: ip.d.dims || "" }
            Row2 { k: "수정"; v: ip.d.modified || "" }
            Row2 { k: "위치"; v: ip.app && ip.d.path ? ip.app.fs.parentOf(ip.d.path) : "" }
            QQC2.Label { visible: !!ip.d.error; text: ip.d.error || ""; color: Kirigami.Theme.negativeTextColor; wrapMode: Text.Wrap; Layout.fillWidth: true }
            RowLayout {
                Layout.fillWidth: true
                visible: ip.picked.length === 1
                QQC2.Button { text: "열기"; onClicked: ip.app.activate(ip.picked[0]) }
                QQC2.Button {
                    text: "미리보기"
                    visible: !ip.picked[0] || !ip.picked[0].dir
                    onClicked: ip.app.peekAt(ip.picked[0])
                }
                QQC2.ToolButton {
                    icon.name: "edit-copy-path"
                    display: QQC2.AbstractButton.IconOnly
                    text: "경로 복사"
                    QQC2.ToolTip.text: text
                    QQC2.ToolTip.visible: hovered
                    onClicked: ip.app.copyPaths()
                }
            }
        }
        Item { Layout.fillHeight: true }
    }
}
