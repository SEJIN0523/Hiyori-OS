/*
 * Hiyori 탐색기: 스페이스 미리보기 (맥의 훑어보기처럼)
 * 사진은 크게, 글 파일은 앞부분 64KB, 그 밖은 큰 그림과 정보. ← → 로 앞뒤 항목, Space · Esc로 닫기.
 * 넘길 때 탐색기의 선택도 같이 옮겨, 닫으면 마지막에 본 항목이 골라져 있음.
 */
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.Popup {
    id: ql
    property var app
    property int index: -1
    readonly property var item: index >= 0 && app && index < app.shown.length ? app.shown[index] : null
    property var info: ({})

    parent: QQC2.Overlay.overlay
    x: Math.round((parent.width - width) / 2)
    y: Math.round((parent.height - height) / 2)
    width: Math.min(parent.width * 0.82, Kirigami.Units.gridUnit * 56)
    height: Math.min(parent.height * 0.86, Kirigami.Units.gridUnit * 40)
    modal: true
    focus: true
    padding: Kirigami.Units.largeSpacing

    function show(i) {
        if (!app || i < 0 || i >= app.shown.length) return
        index = i
        const e = app.shown[i]
        info = e.dir ? { kind: "folder", text: "", mime: "폴더", icon: e.icon, size: "", when: e.mtimeText, url: "" } : app.fs.peek(e.path)
        app.selectOnly(i)
        app.scrollTo(e.path)
        if (!opened) open()
        body.forceActiveFocus()
    }
    onClosed: app.contentArea.forceActiveFocus()

    contentItem: FocusScope {
        id: body
        focus: true
        Keys.onPressed: ev => {
            if (ev.key === Qt.Key_Right || ev.key === Qt.Key_Down) { ql.show(Math.min(ql.app.shown.length - 1, ql.index + 1)); ev.accepted = true }
            else if (ev.key === Qt.Key_Left || ev.key === Qt.Key_Up) { ql.show(Math.max(0, ql.index - 1)); ev.accepted = true }
            else if (ev.key === Qt.Key_Space || ev.key === Qt.Key_Escape) { ql.close(); ev.accepted = true }
            else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter) { if (ql.item) ql.app.activate(ql.item); ql.close(); ev.accepted = true }
        }
        ColumnLayout {
            anchors.fill: parent
            spacing: Kirigami.Units.largeSpacing
            // 머리: 이름 · 종류 · 크기 · 날짜 · 열기 단추
            RowLayout {
                Layout.fillWidth: true
                Kirigami.Icon { source: ql.info.icon || ""; implicitWidth: Kirigami.Units.iconSizes.medium; implicitHeight: implicitWidth }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    QQC2.Label { Layout.fillWidth: true; text: ql.item ? ql.item.name : ""; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: [ql.info.mime, ql.info.size, ql.info.when].filter(t => t).join(" · ")
                        opacity: 0.6
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        elide: Text.ElideRight
                    }
                }
                QQC2.Label { text: (ql.index + 1) + " / " + (ql.app ? ql.app.shown.length : 0); opacity: 0.5 }
                QQC2.Button { text: "열기"; onClicked: { if (ql.item) ql.app.activate(ql.item); ql.close() } }
                QQC2.ToolButton { icon.name: "window-close"; display: QQC2.AbstractButton.IconOnly; text: "닫기"; onClicked: ql.close() }
            }
            // 본문
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Kirigami.Units.smallSpacing * 3
                color: ql.app ? ql.app.tint(0.04) : "transparent"
                clip: true
                Image {
                    anchors { fill: parent; margins: Kirigami.Units.smallSpacing }
                    visible: ql.info.kind === "image"
                    source: ql.info.kind === "image" ? ql.info.url : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    autoTransform: true
                    sourceSize.width: 2048
                    sourceSize.height: 2048
                    QQC2.BusyIndicator { anchors.centerIn: parent; running: parent.status === Image.Loading; visible: running }
                }
                QQC2.ScrollView {
                    anchors { fill: parent; margins: Kirigami.Units.smallSpacing }
                    visible: ql.info.kind === "text"
                    QQC2.TextArea {
                        readOnly: true
                        text: ql.info.kind === "text" ? ql.info.text : ""
                        font.family: "monospace"
                        wrapMode: TextEdit.Wrap
                        background: null
                        selectByMouse: true
                    }
                }
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: ql.info.kind !== "image" && ql.info.kind !== "text"
                    Kirigami.Icon {
                        Layout.alignment: Qt.AlignHCenter
                        source: ql.info.icon || ""
                        implicitWidth: Kirigami.Units.iconSizes.enormous
                        implicitHeight: implicitWidth
                    }
                    QQC2.Label { Layout.alignment: Qt.AlignHCenter; text: "미리보기가 없는 형식입니다 · Enter로 열기"; opacity: 0.6 }
                }
            }
        }
    }
}
