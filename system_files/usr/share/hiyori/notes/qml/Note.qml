/*
 * Hiyori 메모 위젯: 포스트잇 한 장
 * 위쪽 띠를 끌어 옮기고, 오른쪽 아래 모서리를 끌어 크기를 바꿈.
 * 띠의 단추: + 새 메모 · 색 · 항상 위 · ⋯ (메모장에서 열기 · 폴더 · 모두 보기 · 삭제) · × 닫기(파일은 남음)
 */
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Window {
    id: win
    property var note
    property var app
    property int w0: 260
    property int h0: 240
    readonly property color paper: note ? note.color : "#FFF1A8"
    readonly property color ink: "#2b2b2b"
    property bool confirmDelete: false

    title: note ? note.title : "Hiyori 메모"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    width: w0
    height: h0
    minimumWidth: 220
    minimumHeight: 140
    visible: true

    component BarButton: Rectangle {
        id: bb
        property string icon
        property string tip
        property bool on: false
        signal hit()
        implicitWidth: miyabiTokens.size.windowTarget; implicitHeight: implicitWidth
        radius: miyabiTokens.radius.selection
        color: on ? Qt.rgba(0, 0, 0, 0.14) : bbMouse.containsMouse ? Qt.rgba(0, 0, 0, 0.08) : "transparent"
        opacity: bar.hovered || on ? 1 : 0.68
        Behavior on opacity { NumberAnimation { duration: Math.min(miyabiTokens.motionMs.hover, Kirigami.Units.shortDuration) } }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: 16; height: 16
            source: bb.icon
            isMask: true
            color: win.ink
        }
        MouseArea { id: bbMouse; anchors.fill: parent; hoverEnabled: true; onClicked: bb.hit() }
        QQC2.ToolTip.visible: bbMouse.containsMouse && tip !== ""
        QQC2.ToolTip.text: tip
        QQC2.ToolTip.delay: 600
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: miyabiTokens.radius.window
        color: win.paper
        border.width: 1
        border.color: Qt.darker(win.paper, 1.18)

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            // 위쪽 띠: 끌어서 옮기기 + 단추
            Item {
                id: bar
                property bool hovered: barHover.hovered || textHover.hovered
                Layout.fillWidth: true
                Layout.preferredHeight: miyabiTokens.size.toolbar
                HoverHandler { id: barHover }
                MouseArea {
                    anchors.fill: parent
                    onPressed: win.startSystemMove()
                    onDoubleClicked: win.app.newNote()
                }
                RowLayout {
                    anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                    spacing: 2
                    BarButton { icon: "list-add"; tip: "새 메모"; onHit: win.app.newNote() }
                    Item { Layout.fillWidth: true }
                    Repeater {
                        model: win.app ? win.app.colors() : []
                        delegate: Rectangle {
                            required property string modelData
                            implicitWidth: 14; implicitHeight: 14
                            radius: 7
                            color: modelData
                            border.width: Qt.colorEqual(win.paper, modelData) ? 2 : 1
                            border.color: Qt.darker(modelData, 1.45)
                            opacity: bar.hovered ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Math.min(miyabiTokens.motionMs.hover, Kirigami.Units.shortDuration) } }
                            MouseArea { anchors.fill: parent; anchors.margins: -2; onClicked: win.note.setColor(parent.modelData) }
                        }
                    }
                    Item { implicitWidth: 4 }
                    BarButton { icon: "window-pin"; tip: win.note && win.note.pinned ? "항상 위 끄기" : "항상 위에"; on: win.note ? win.note.pinned : false; onHit: win.note.togglePin() }
                    BarButton { icon: "overflow-menu"; tip: "더 보기"; onHit: more.popup() }
                    BarButton { icon: "window-close"; tip: "닫기 (메모는 남아 있음)"; onHit: win.note.close() }
                }
            }

            QQC2.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.leftMargin: 10
                Layout.rightMargin: 6
                Layout.bottomMargin: 10
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
                HoverHandler { id: textHover }
                QQC2.TextArea {
                    id: ta
                    text: win.note ? win.note.text : ""
                    wrapMode: TextEdit.Wrap
                    color: win.ink
                    selectedTextColor: "white"
                    selectionColor: Qt.darker(win.paper, 1.8)
                    placeholderText: "메모를 적어 보세요"
                    placeholderTextColor: Qt.rgba(0, 0, 0, 0.35)
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize + 1
                    background: null
                    leftPadding: 2; rightPadding: 2; topPadding: 0
                    onTextChanged: if (win.note) win.note.setText(text)
                    Component.onCompleted: if (text === "") forceActiveFocus()
                }
            }
        }

        // 크기 바꾸기 (오른쪽 아래 모서리)
        Item {
            anchors { right: parent.right; bottom: parent.bottom }
            width: 18; height: 18
            Canvas {
                anchors.fill: parent
                opacity: bar.hovered ? 0.4 : 0.15
                onPaint: {
                    const c = getContext("2d")
                    c.strokeStyle = "#000"; c.lineWidth = 1.2
                    for (const d of [6, 10, 14]) { c.beginPath(); c.moveTo(width - 3, height - d); c.lineTo(width - d, height - 3); c.stroke() }
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.SizeFDiagCursor
                onPressed: win.startSystemResize(Qt.RightEdge | Qt.BottomEdge)
            }
        }

        // 삭제 확인 (메모 위에 겹쳐 보임)
        Rectangle {
            anchors.fill: parent
            radius: card.radius
            visible: win.confirmDelete
            color: Qt.rgba(win.paper.r, win.paper.g, win.paper.b, 0.96)
            MouseArea { anchors.fill: parent }        // 뒤쪽 글 상자 누름 막기
            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - 32
                spacing: 10
                QQC2.Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: win.ink
                    text: "이 메모를 휴지통으로 옮길까요?"
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    QQC2.Button { text: "삭제"; onClicked: win.note.remove() }
                    QQC2.Button { text: "취소"; onClicked: win.confirmDelete = false }
                }
            }
        }
    }

    QQC2.Menu {
        id: more
        popupType: QQC2.Popup.Window
        QQC2.MenuItem { text: "메모장에서 열기"; icon.name: "document-edit"; onTriggered: win.note.openInNotepad() }
        QQC2.MenuItem { text: "메모 폴더 열기"; icon.name: "folder-open"; onTriggered: win.note.showFolder() }
        QQC2.MenuItem { text: "닫아 둔 메모 모두 보기"; icon.name: "view-list-icons"; onTriggered: win.app.showAll() }
        QQC2.MenuSeparator {}
        QQC2.MenuItem { text: "삭제 (휴지통으로)"; icon.name: "edit-delete"; onTriggered: win.confirmDelete = true }
    }
}
