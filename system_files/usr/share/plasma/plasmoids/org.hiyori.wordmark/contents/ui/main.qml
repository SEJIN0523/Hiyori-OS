/*
 * 바탕화면 오른쪽 아래의 작은 글자: HIYORI · 日和 (위쪽 막대 배치에서 놓임)
 */
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

PlasmoidItem {
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation
    fullRepresentation: Item {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 10
        Layout.preferredHeight: Kirigami.Units.gridUnit * 2
        PlasmaComponents3.Label {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            text: "HIYORI · 日和"
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            font.letterSpacing: 3
            opacity: 0.45
        }
    }
}
