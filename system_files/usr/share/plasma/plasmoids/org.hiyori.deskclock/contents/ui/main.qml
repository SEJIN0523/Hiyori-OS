/*
 * Hiyori 큰 시계 (바탕화면 왼쪽 아래, 위쪽 막대 배치에서 놓임)
 * 큰 시간 한 줄 + 아래 한 줄: 노트북이면 배터리(남은 시간 · 지금 전력), 아니면 날짜
 * 켜고 끄기: Hiyori 관리 → 모양 → "바탕화면 시계" (hiyori-layout deskclock on|off)
 * 가볍게: 1분에 한 번만 깨어남 (분이 바뀌는 순간에 맞춰), 그때 배터리도 같이 읽음 (/sys만 읽는 cc-pill)
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    property date now: new Date()
    property var pill: ({})
    readonly property var korean: Qt.locale("ko_KR")

    // 다음 분이 시작되는 순간까지 기다렸다가 깨어남 (1분에 한 번)
    function tick() {
        root.now = new Date()
        exec.connectSource("/usr/libexec/hiyori/cc-pill #" + Date.now())
        minute.interval = 60000 - (root.now.getSeconds() * 1000 + root.now.getMilliseconds()) + 50
        minute.restart()
    }
    Timer {
        id: minute
        repeat: false
        onTriggered: root.tick()
    }
    Component.onCompleted: tick()
    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source)
            try { root.pill = JSON.parse(data["stdout"]) } catch (e) { }
        }
    }
    function minutesText(m) {
        const h = Math.floor(m / 60), r = m % 60
        return h > 0 ? h + "시간 " + r + "분" : r + "분"
    }
    readonly property string line: {
        const p = root.pill
        if (!p.capacity) return now.toLocaleDateString(korean, "M월 d일 dddd")
        if (p.status === "Discharging") {
            const parts = []
            if (p.minutes) parts.push("배터리로 " + minutesText(parseInt(p.minutes)))
            else parts.push("배터리 " + p.capacity + "%")
            if (p.watts) parts.push("지금 " + p.watts + "W")
            return parts.join(" · ")
        }
        if (p.status === "Charging") return "충전 중 · " + p.capacity + "%"
        return "전원 연결 · " + p.capacity + "%"
    }

    fullRepresentation: ColumnLayout {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 26
        Layout.preferredHeight: Kirigami.Units.gridUnit * 6
        spacing: 0
        Item { Layout.fillHeight: true }
        PlasmaComponents3.Label {
            text: ((root.now.getHours() % 12) || 12) + ":" + String(root.now.getMinutes()).padStart(2, "0")   // 12시간제 (오전/오후는 위쪽 막대에)
            font.pixelSize: Kirigami.Units.gridUnit * 3.4
            font.weight: Font.Light
            font.letterSpacing: -1
        }
        PlasmaComponents3.Label {
            text: root.line
            opacity: 0.7
        }
    }
}
