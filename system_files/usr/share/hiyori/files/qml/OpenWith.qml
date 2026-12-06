/*
 * Hiyori 탐색기: 다른 앱으로 열기
 * 이 파일 종류를 열 수 있는 앱 목록(지금 기본 앱이 맨 위). "항상 이 앱으로 열기"를 켜면 기본 앱으로 정함(xdg-mime).
 */
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.Dialog {
    id: ow
    property var app
    property string path: ""
    property var apps: []
    property int pick: 0

    parent: QQC2.Overlay.overlay
    x: Math.round((parent.width - width) / 2)
    y: Math.round((parent.height - height) / 2)
    width: Kirigami.Units.gridUnit * 22
    height: Math.min(parent.height * 0.8, Kirigami.Units.gridUnit * 26)
    modal: true
    title: "다른 앱으로 열기"
    standardButtons: QQC2.Dialog.Open | QQC2.Dialog.Cancel

    function show(p, makeDefault) {
        path = p
        apps = app.fs.appsFor(p)
        pick = 0
        always.checked = makeDefault === true     // 속성 창의 "바꾸기…"에서 열면 기본 앱 바꾸기가 켜진 채
        open()
    }
    onAccepted: if (apps.length) app.fs.openWithApp(apps[pick].id, path, always.checked)

    ColumnLayout {
        anchors.fill: parent
        QQC2.Label { Layout.fillWidth: true; text: ow.app ? ow.app.baseName(ow.path) : ""; elide: Text.ElideMiddle; opacity: 0.7 }
        QQC2.Label { visible: ow.apps.length === 0; text: "이 형식을 여는 앱이 없습니다"; opacity: 0.6 }
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: ow.apps
            QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
            delegate: QQC2.ItemDelegate {
                required property var modelData
                required property int index
                width: ListView.view.width
                highlighted: index === ow.pick
                icon.name: modelData.icon
                text: modelData.name + (modelData["default"] ? "  (지금 기본 앱)" : "")
                onClicked: ow.pick = index
                onDoubleClicked: { ow.pick = index; ow.accept() }
            }
        }
        QQC2.CheckBox { id: always; text: "이 종류는 항상 이 앱으로 열기" }
    }
}
