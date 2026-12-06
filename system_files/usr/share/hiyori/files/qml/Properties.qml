/*
 * Hiyori 탐색기: 속성 창 (Alt+Enter · 오른쪽 메뉴 → 속성)
 * KDE의 속성 창(kioclient) 대신 탐색기와 같은 모양으로, 자주 쓰는 것만:
 *  - 위: 큰 그림 + 이름(바로 고치면 닫을 때 이름 바꾸기, Ctrl+Z로 되돌림)
 *  - 일반: 종류 · 위치 · 크기(폴더는 뒤에서 계산) · 내용 · 만든 · 수정 · 열어 본 날짜 · 링크 대상
 *  - 열 앱: 지금 기본 앱 + 바꾸기 (다른 앱으로 열기 창, "항상"이 켜진 채)
 *  - 권한: 읽기 전용 · 실행 파일로 허용 (내 파일일 때만 바꿀 수 있음)
 *  - 여럿을 골랐으면 개수와 합계만
 *  - 드물게 필요한 소유자 · 그룹 · 세부 권한은 "고급 속성"(KDE 창)으로
 */
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.Dialog {
    id: pd
    property var app
    property var items: []
    property var d: ({})
    property string folderSize: ""
    property string folderCount: ""
    property int token: -1
    property string error: ""
    readonly property bool single: items.length === 1

    parent: QQC2.Overlay.overlay
    x: Math.round((parent.width - width) / 2)
    y: Math.round((parent.height - height) / 2)
    width: Kirigami.Units.gridUnit * 24
    // 내용 높이에 맞추되 창보다 크면 창 안에서 넘겨 보기 (2026-12-06: 내용이 대화 상자 밖으로 넘쳐 보이던 것 고침)
    contentHeight: col.implicitHeight
    height: Math.min(implicitHeight, parent.height - Kirigami.Units.gridUnit * 2)
    modal: true
    padding: Kirigami.Units.largeSpacing * 1.5
    title: single ? "속성" : items.length + "개 항목의 속성"
    standardButtons: QQC2.Dialog.Close

    function show(list) {
        items = list
        error = ""
        folderSize = ""
        folderCount = ""
        if (list.length === 1) {
            d = app.fs.props(list[0].path)
            nameField.text = d.name || ""
            if (d.dir) { folderSize = "계산 중…"; token = app.fs.folderSize(list[0].path) }
        } else {
            d = ({})
        }
        open()
    }
    // 닫을 때 이름이 바뀌었으면 이름 바꾸기
    onClosed: {
        if (single && d.name && nameField.text.trim() !== "" && nameField.text.trim() !== d.name) {
            const err = app.fs.rename(d.path, nameField.text.trim())
            if (err === "") {
                const made = d.parent + "/" + nameField.text.trim()
                app.remember({ type: "rename", from: d.path, to: made })
                app.pendingSelect = made
                app.refresh()
            } else {
                app.say("이름을 바꾸지 못했습니다: " + err)
            }
        }
        app.contentArea.forceActiveFocus()
    }
    Connections {
        target: pd.app ? pd.app.fs : null
        function onSizeDone(t, size, count) { if (t === pd.token) { pd.folderSize = size; pd.folderCount = count } }
    }

    component InfoRow: RowLayout {
        property string k
        property string v
        visible: v !== ""
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing
        QQC2.Label { text: k; opacity: 0.6; Layout.preferredWidth: Kirigami.Units.gridUnit * 5; Layout.alignment: Qt.AlignTop }
        QQC2.Label { Layout.fillWidth: true; text: v; wrapMode: Text.WrapAnywhere }
    }
    component Section: QQC2.Label {
        Layout.topMargin: Kirigami.Units.largeSpacing
        font.weight: Font.DemiBold
        opacity: 0.75
    }

    QQC2.ScrollView {
    anchors.fill: parent
    contentWidth: availableWidth
    QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
    ColumnLayout {
        id: col
        width: parent.width
        spacing: Kirigami.Units.smallSpacing * 2

        // ===== 여러 개 =====
        ColumnLayout {
            visible: !pd.single
            Layout.fillWidth: true
            InfoRow { k: "고른 항목"; v: pd.items.length + "개 (폴더 " + pd.items.filter(e => e.dir).length + "개)" }
            InfoRow {
                k: "파일 크기 합"
                v: {
                    let t = 0
                    for (const e of pd.items) t += e.size || 0
                    return pd.app ? pd.app.sizeText(t) : ""
                }
            }
        }

        // ===== 하나 =====
        RowLayout {
            visible: pd.single
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            Item {
                implicitWidth: Kirigami.Units.iconSizes.huge
                implicitHeight: implicitWidth
                Image {
                    id: pic
                    anchors.fill: parent
                    source: pd.d.image ? pd.d.url : ""
                    sourceSize.width: 256
                    sourceSize.height: 256
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    visible: status === Image.Ready
                }
                Kirigami.Icon { anchors.fill: parent; source: pd.d.icon || ""; visible: !pic.visible }
            }
            ColumnLayout {
                Layout.fillWidth: true
                QQC2.TextField {
                    id: nameField
                    Layout.fillWidth: true
                    enabled: pd.d.writableParent === true
                    onAccepted: pd.close()
                }
                QQC2.Label { text: pd.d.kind || ""; opacity: 0.6 }
            }
        }

        Section { text: "일반"; visible: pd.single }
        InfoRow { visible: pd.single && v !== ""; k: "위치"; v: pd.d.parent || "" }
        InfoRow { visible: pd.single && v !== ""; k: "크기"; v: pd.d.dir ? pd.folderSize : (pd.d.size || "") }
        InfoRow { visible: pd.single && v !== ""; k: "내용"; v: pd.d.dir ? pd.folderCount : "" }
        InfoRow { visible: pd.single && v !== ""; k: "링크 대상"; v: pd.d.link || "" }
        InfoRow { visible: pd.single && v !== ""; k: "만든 날짜"; v: pd.d.created || "" }
        InfoRow { visible: pd.single && v !== ""; k: "수정한 날짜"; v: pd.d.modified || "" }
        InfoRow { visible: pd.single && v !== ""; k: "열어 본 날짜"; v: pd.d.accessed || "" }

        // 열 앱
        Section { text: "열 앱"; visible: pd.single && !pd.d.dir }
        RowLayout {
            visible: pd.single && !pd.d.dir
            Layout.fillWidth: true
            Kirigami.Icon { source: pd.d.appIcon || "application-x-executable"; implicitWidth: Kirigami.Units.iconSizes.smallMedium; implicitHeight: implicitWidth }
            QQC2.Label { Layout.fillWidth: true; text: pd.d.app || "정해진 앱 없음"; elide: Text.ElideRight }
            QQC2.Button {
                text: "바꾸기…"
                onClicked: { const p = pd.d.path; pd.close(); pd.app.openWithDefault(p) }
            }
        }

        // 권한
        Section { text: "권한"; visible: pd.single }
        QQC2.Label {
            visible: pd.single && pd.d.mine === false
            Layout.fillWidth: true
            text: "다른 사용자(또는 시스템)의 항목이라 여기서는 바꿀 수 없습니다"
            opacity: 0.6
            wrapMode: Text.Wrap
        }
        RowLayout {
            visible: pd.single
            Layout.fillWidth: true
            QQC2.Label { Layout.fillWidth: true; text: pd.d.dir ? "읽기 전용 (안에 새로 만들거나 지울 수 없음)" : "읽기 전용 (고칠 수 없게)" }
            QQC2.Switch {
                checked: pd.d.readOnly === true
                enabled: pd.d.mine === true
                onToggled: {
                    const err = pd.app.fs.setReadOnly(pd.d.path, checked)
                    if (err !== "") { pd.error = err; checked = !checked }
                }
            }
        }
        RowLayout {
            visible: pd.single && !pd.d.dir
            Layout.fillWidth: true
            QQC2.Label { Layout.fillWidth: true; text: "프로그램으로 실행 허용"; QQC2.ToolTip.text: "스크립트 · AppImage를 두 번 눌러 실행하려면 켭니다"; QQC2.ToolTip.visible: execHover.hovered; HoverHandler { id: execHover } }
            QQC2.Switch {
                checked: pd.d.executable === true
                enabled: pd.d.mine === true
                onToggled: {
                    const err = pd.app.fs.setExecutable(pd.d.path, checked)
                    if (err !== "") { pd.error = err; checked = !checked }
                }
            }
        }
        QQC2.Label { visible: pd.error !== ""; text: pd.error; color: Kirigami.Theme.negativeTextColor; wrapMode: Text.Wrap; Layout.fillWidth: true }

        RowLayout {
            visible: pd.single
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.largeSpacing
            QQC2.Button {
                text: "위치 열기"
                icon.name: "folder-open"
                onClicked: { const p = pd.d.path, dir = pd.d.parent; pd.close(); pd.app.pendingSelect = p; pd.app.go(dir) }
            }
            Item { Layout.fillWidth: true }
            QQC2.Button {
                text: "고급 속성"
                icon.name: "configure"
                flat: true
                QQC2.ToolTip.text: "소유자 · 그룹 · 세부 권한 (KDE 창)"
                QQC2.ToolTip.visible: hovered
                onClicked: { pd.app.fs.advancedProperties(pd.d.path) }
            }
        }
    }
    }
}
