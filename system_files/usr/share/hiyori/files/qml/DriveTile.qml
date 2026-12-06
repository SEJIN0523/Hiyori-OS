import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Hiyori 탐색기: 내 컴퓨터 화면의 드라이브 카드 (아이콘 · 이름 · 용량 막대 · 사용 준비 · 꺼내기)
Rectangle {
    property var app
    id: dt
    property var d
    // 연결에 실패한 내장 디스크 (다른 컴퓨터 · 예전 설치의 조각 등) → '사용 준비' 버튼을 보여 줌
    property bool mountFailed: false
    readonly property real used: d.mounted && d.size > 0 ? Math.max(0, Math.min(1, 1 - d.avail / d.size)) : 0
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: dtCol.implicitHeight + app.unit * 8
    radius: app.unit * 3
    color: app.tint(dtMouse.pressed ? 0.1 : dtMouse.containsMouse ? 0.07 : 0.045)
    MouseArea {
        id: dtMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (dt.d.mounted) { app.go(dt.d.path); return }
            if (dt.d.blank) { app.askPrepare(dt.d); return }
            const p = app.fs.mount(dt.d.device)
            if (p !== "") { app.go(p); return }
            if (dt.d.preparable) {
                dt.mountFailed = true
                app.say("열 수 없는 디스크입니다 · 새로 쓰려면 '사용 준비'를 누르세요")
            } else app.say("연결하지 못했습니다")
        }
    }
    // 카드: 위에 아이콘 · 연결 방식, 가운데 이름 · 용량 막대 · 남은 용량, 아래에 필요할 때만 단추
    ColumnLayout {
        id: dtCol
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: app.unit * 4 }
        spacing: app.unit * 1.5
        RowLayout {
            Layout.fillWidth: true
            Rectangle {
                implicitWidth: Kirigami.Units.gridUnit * 2.2; implicitHeight: implicitWidth
                radius: width * 0.3
                color: Kirigami.Theme.highlightColor
                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: parent.width * 0.58; height: width
                    source: dt.d.kind === "usb" ? "drive-removable-media-usb" : dt.d.kind === "system" ? "drive-harddisk-root" : "drive-harddisk"
                    isMask: true
                    color: Kirigami.Theme.highlightedTextColor
                }
            }
            Item { Layout.fillWidth: true }
            QQC2.Label {
                Layout.alignment: Qt.AlignTop
                Layout.minimumWidth: 0
                text: [dt.d.bus, dt.d.fs].filter(t => t).join(" · ")
                opacity: 0.55
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                elide: Text.ElideRight
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            Layout.topMargin: app.unit
            text: dt.d.title
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Rectangle {
            Layout.fillWidth: true
            visible: dt.d.mounted
            implicitHeight: 6
            radius: 3
            color: app.tint(0.09)
            Rectangle {
                width: Math.max(height, parent.width * dt.used); height: parent.height; radius: 3
                color: dt.used > 0.9 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.highlightColor
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            text: dt.d.mounted ? app.sizeText(dt.d.avail) + " 사용 가능 / " + app.sizeText(dt.d.size)
                : dt.d.blank ? app.sizeText(dt.d.size) + " · 비어 있음"
                : dt.mountFailed ? app.sizeText(dt.d.size) + " · 열 수 없음"
                : app.sizeText(dt.d.size) + " · 연결 안 됨 (누르면 엽니다)"
            elide: Text.ElideRight
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.75
        }
        QQC2.Button {
            Layout.fillWidth: true
            Layout.topMargin: app.unit
            visible: !dt.d.mounted && dt.d.preparable && (dt.d.blank || dt.mountFailed)
            text: "사용 준비"
            icon.name: "drive-harddisk"
            highlighted: true
            onClicked: app.askPrepare(dt.d)
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.text: "지우고 '자료' 드라이브로 준비합니다 · 켤 때마다 자동 연결"
            QQC2.ToolTip.delay: 500
        }
        QQC2.Button {
            Layout.fillWidth: true
            Layout.topMargin: app.unit
            visible: dt.d.kind === "usb"
            text: "꺼내기"
            icon.name: "media-eject"
            onClicked: { app.say("꺼내는 중…"); app.fs.eject(dt.d.disk) }
        }
    }
}
