/*
 * 위쪽 막대의 네트워크 아이콘 (KDE 네트워크 위젯과 같은 상태 아이콘)
 * KDE 네트워크 모듈을 쓰는 부분만 따로 둔 파일: 불러오지 못해도 Hiyori 관리는 그대로 동작 (main.qml의 Loader)
 */
import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.networkmanagement as PlasmaNM

Kirigami.Icon {
    property bool hovered: false
    PlasmaNM.ConnectionIcon { id: connIcon }
    source: connIcon.connectionIcon || "network-wireless"
    active: hovered
}
