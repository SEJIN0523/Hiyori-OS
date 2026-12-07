/*
 * Hiyori 자원 위젯 설정 창 (위젯의 ⚙ 또는 오른쪽 단추)
 * 바꾼 값은 "적용"(창은 그대로) 또는 "완료"(적용하고 닫기)를 눌러야 위젯에 반영되고
 * ~/.config/hiyori/monitor.json에 저장됩니다. 창을 그냥 닫으면 바꾼 값은 버립니다.
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Window {
    id: sw
    property var monitor
    readonly property var cfg: monitor ? monitor.settings : ({})
    // 바꾼 값은 여기(draft)에 모아 두었다가 "적용" · "완료"를 누르면 위젯에 반영. 창을 그냥 닫으면 버림
    property var draft: ({})
    readonly property var keys: ["view", "opacity", "scale", "corner", "interval", "above", "autostart"]
    readonly property bool dirty: {
        for (const k of keys) if (draft[k] !== cfg[k]) return true
        return JSON.stringify(draft.items || []) !== JSON.stringify(cfg.items || [])
    }
    function open() { draft = JSON.parse(JSON.stringify(cfg)); show(); raise(); requestActivate() }
    function setD(k, v) { const d = Object.assign({}, draft); d[k] = v; draft = d }
    function has(key) { return (draft.items || []).indexOf(key) !== -1 }
    function toggleItem(key, on) {
        const order = ["cpu", "mem", "gpu", "temp", "net", "bat"]
        const cur = draft.items || []
        const next = order.filter(k => k === key ? on : cur.indexOf(k) !== -1)
        if (next.length > 0) setD("items", next)
    }
    function apply() {
        for (const k of keys) if (draft[k] !== cfg[k]) monitor.set(k, draft[k])
        if (JSON.stringify(draft.items || []) !== JSON.stringify(cfg.items || [])) monitor.setItems(draft.items)
    }

    title: "자원 위젯 설정"
    flags: Qt.Dialog
    color: Kirigami.Theme.backgroundColor
    width: Kirigami.Units.gridUnit * 21
    height: form.implicitHeight + Kirigami.Units.gridUnit * 2
    minimumWidth: width
    minimumHeight: height
    visible: false

    // 고르기 단추 줄
    component Choice: RowLayout {
        id: ch
        property var options: []     // [[값, 이름], ...]
        property var current
        signal picked(var value)
        spacing: 0
        Repeater {
            model: ch.options
            delegate: QQC2.Button {
                required property var modelData
                Layout.fillWidth: true
                text: modelData[1]
                checked: ch.current === modelData[0]     // 누른 단추가 스스로 꺼지지 않게 checkable은 두지 않음
                onClicked: ch.picked(modelData[0])
            }
        }
    }

    ColumnLayout {
        id: form
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.gridUnit }
        spacing: Kirigami.Units.largeSpacing

        QQC2.Label { text: "보기"; font.weight: Font.DemiBold }
        Choice {
            Layout.fillWidth: true
            options: [["rings", "원형"], ["graphs", "그래프"], ["line", "한 줄"]]
            current: sw.draft.view
            onPicked: v => sw.setD("view", v)
        }
        QQC2.Label { text: "위젯을 두 번 누르면 보기가 차례로 바뀝니다"; font.pointSize: Kirigami.Theme.smallFont.pointSize; opacity: 0.6 }

        QQC2.Label { text: "보일 항목"; font.weight: Font.DemiBold; Layout.topMargin: Kirigami.Units.smallSpacing }
        GridLayout {
            columns: 3
            Layout.fillWidth: true
            Repeater {
                model: [["cpu", "CPU"], ["mem", "메모리"], ["gpu", "그래픽"], ["temp", "온도"], ["net", "네트워크"], ["bat", "배터리"]]
                delegate: QQC2.CheckBox {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]
                    checked: sw.has(modelData[0])
                    onToggled: { sw.toggleItem(modelData[0], checked); checked = Qt.binding(() => sw.has(modelData[0])) }
                }
            }
        }

        QQC2.Label { text: "투명도"; font.weight: Font.DemiBold; Layout.topMargin: Kirigami.Units.smallSpacing }
        RowLayout {
            Layout.fillWidth: true
            QQC2.Slider {
                id: op
                Layout.fillWidth: true
                from: 0.35; to: 1.0; stepSize: 0.05
                value: sw.draft.opacity || 0.92
                onMoved: sw.setD("opacity", Math.round(value * 100) / 100)
            }
            QQC2.Label { text: Math.round(op.value * 100) + "%"; Layout.preferredWidth: Kirigami.Units.gridUnit * 2.2 }
        }

        QQC2.Label { text: "크기"; font.weight: Font.DemiBold; Layout.topMargin: Kirigami.Units.smallSpacing }
        Choice {
            Layout.fillWidth: true
            options: [[0.85, "작게"], [1.0, "보통"], [1.25, "크게"]]
            current: sw.draft.scale
            onPicked: v => sw.setD("scale", v)
        }

        QQC2.Label { text: "위치"; font.weight: Font.DemiBold; Layout.topMargin: Kirigami.Units.smallSpacing }
        Choice {
            Layout.fillWidth: true
            options: [["tl", "왼쪽 위"], ["tr", "오른쪽 위"], ["bl", "왼쪽 아래"], ["br", "오른쪽 아래"]]
            current: sw.draft.corner
            onPicked: v => sw.setD("corner", v)
        }
        QQC2.Label {
            text: sw.draft.corner === "free" ? "직접 옮긴 자리에 있습니다 · 모서리를 고르면 다시 붙습니다" : "위젯을 끌어 옮기면 원하는 자리에 둘 수 있습니다"
            font.pointSize: Kirigami.Theme.smallFont.pointSize; opacity: 0.6
            Layout.fillWidth: true; wrapMode: Text.Wrap
        }

        QQC2.Label { text: "새로 고침"; font.weight: Font.DemiBold; Layout.topMargin: Kirigami.Units.smallSpacing }
        Choice {
            Layout.fillWidth: true
            options: [[1, "1초"], [2, "2초"], [5, "5초"]]
            current: sw.draft.interval
            onPicked: v => sw.setD("interval", v)
        }
        QQC2.Label {
            visible: !!sw.monitor && !!sw.monitor.stats.hasBattery
            text: "배터리로 쓰는 동안은 배터리를 아끼려고 5초마다 새로 고칩니다."
            opacity: 0.7; font.pointSize: Kirigami.Theme.smallFont.pointSize
            Layout.fillWidth: true; wrapMode: Text.Wrap
        }

        QQC2.Switch {
            Layout.topMargin: Kirigami.Units.smallSpacing
            text: "항상 위에 (다른 창에 가려지지 않게)"
            checked: !!sw.draft.above
            onToggled: sw.setD("above", checked)
        }
        QQC2.Switch {
            text: "로그인하면 자동으로 띄우기"
            checked: !!sw.draft.autostart
            onToggled: sw.setD("autostart", checked)
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            QQC2.Button { text: "작업 관리자"; icon.name: "view-statistics"; onClicked: sw.monitor.openSystemMonitor() }
            Item { Layout.fillWidth: true }
            QQC2.Button { text: "위젯 닫기"; icon.name: "window-close"; onClicked: Qt.quit() }
            QQC2.Button { text: "적용"; icon.name: "dialog-ok-apply"; enabled: sw.dirty; onClicked: sw.apply() }
            QQC2.Button { text: "완료"; icon.name: "dialog-ok"; highlighted: true; onClicked: { sw.apply(); sw.close() } }
        }
    }
}
