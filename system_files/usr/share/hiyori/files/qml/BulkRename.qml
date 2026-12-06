/*
 * Hiyori 탐색기: 여러 개 이름 한꺼번에 바꾸기 (여럿 고르고 F2)
 *  - 번호 붙이기: "여행 (1).jpg", "여행 (2).jpg" … (확장자는 그대로)
 *  - 바꾸기: 이름 안의 글자를 다른 글자로
 * 아래에 처음 세 개의 바뀔 이름을 미리 보여 주고, Ctrl+Z로 한 번에 되돌릴 수 있음.
 */
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.Dialog {
    id: br
    property var app
    property var items: []
    property bool numbering: true

    parent: QQC2.Overlay.overlay
    x: Math.round((parent.width - width) / 2)
    y: Math.round((parent.height - height) / 2)
    width: Kirigami.Units.gridUnit * 24
    contentHeight: brCol.implicitHeight      // 내용 높이에 맞춤 (자동 계산에 기대지 않음)
    modal: true
    title: items.length + "개 이름 바꾸기"
    standardButtons: QQC2.Dialog.Ok | QQC2.Dialog.Cancel

    function show(list) {
        items = list
        numbering = true
        baseField.text = list.length ? list[0].name.replace(/\.[^.]*$/, "").replace(/\s*\(\d+\)$/, "") : ""
        startField.text = "1"
        findField.text = ""
        replField.text = ""
        open()
        baseField.forceActiveFocus()
        baseField.selectAll()
    }
    function preview(e, i) {
        if (numbering) {
            const dot = e.dir ? -1 : e.name.lastIndexOf(".")
            const ext = dot > 0 ? e.name.slice(dot) : ""
            return (baseField.text.trim() || "파일") + " (" + ((parseInt(startField.text) || 1) + i) + ")" + ext
        }
        return findField.text ? e.name.split(findField.text).join(replField.text) : e.name
    }
    onAccepted: {
        const paths = items.map(e => e.path)
        const pairs = numbering ? app.fs.bulkRename(paths, "number", baseField.text, startField.text)
                                : app.fs.bulkRename(paths, "replace", findField.text, replField.text)
        if (pairs.length) app.remember({ type: "bulk", pairs: pairs })
        app.say(pairs.length + "개의 이름을 바꿨습니다" + (pairs.length < paths.length ? " (같은 이름이 있거나 바뀌지 않는 " + (paths.length - pairs.length) + "개는 그대로)" : ""))
        app.refresh()
    }

    ColumnLayout {
        id: brCol
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing * 2
        RowLayout {
            QQC2.RadioButton { text: "번호 붙이기"; checked: br.numbering; onToggled: br.numbering = true }
            QQC2.RadioButton { text: "글자 바꾸기"; checked: !br.numbering; onToggled: br.numbering = false }
        }
        GridLayout {
            visible: br.numbering
            columns: 2
            Layout.fillWidth: true
            QQC2.Label { text: "이름" }
            QQC2.TextField { id: baseField; Layout.fillWidth: true; onAccepted: br.accept() }
            QQC2.Label { text: "시작 번호" }
            QQC2.TextField { id: startField; Layout.preferredWidth: Kirigami.Units.gridUnit * 5; inputMethodHints: Qt.ImhDigitsOnly; validator: IntValidator { bottom: 0 } }
        }
        GridLayout {
            visible: !br.numbering
            columns: 2
            Layout.fillWidth: true
            QQC2.Label { text: "찾을 글자" }
            QQC2.TextField { id: findField; Layout.fillWidth: true }
            QQC2.Label { text: "바꿀 글자" }
            QQC2.TextField { id: replField; Layout.fillWidth: true; onAccepted: br.accept() }
        }
        QQC2.Label { text: "미리 보기"; opacity: 0.55; font.pointSize: Kirigami.Theme.smallFont.pointSize }
        Repeater {
            model: br.items.slice(0, 3)
            delegate: QQC2.Label {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                elide: Text.ElideMiddle
                text: modelData.name + "  →  " + (br.numbering, baseField.text, startField.text, findField.text, replField.text, br.preview(modelData, index))
            }
        }
        QQC2.Label { visible: br.items.length > 3; text: "… 외 " + (br.items.length - 3) + "개"; opacity: 0.55 }
    }
}
