// SPDX-License-Identifier: MIT
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Pane {
    id: root
    width: 1280
    height: 720
    padding: 0
    font.family: "Pretendard"
    font.pixelSize: 15
    property var auth: null
    property var sessions: null
    property string initialUser: ""
    property int initialSession: 0
    property string colorMode: "light"
    property bool busy: false
    property string feedback: ""
    readonly property bool dark: colorMode === "dark"
    readonly property bool compact: width < 480 || height < 560
    readonly property int outerMargin: compact ? 12 : 24
    readonly property int cardPadding: compact ? 20 : 32
    readonly property color ink: dark ? "#edf2fb" : "#18243a"
    readonly property color mutedInk: dark ? "#b6c4d8" : "#4c5e76"
    readonly property color surface: dark ? "#19273b" : "#ffffff"
    readonly property color fieldSurface: dark ? "#111d30" : "#f9fbfe"
    readonly property color edge: dark ? "#7589a6" : "#7689a4"
    readonly property color divider: dark ? "#3b4e69" : "#dce4ef"
    readonly property color focusRing: dark ? "#9db8ff" : "#3659bd"

    palette.window: surface
    palette.windowText: ink
    palette.text: ink
    palette.button: surface
    palette.buttonText: ink
    palette.base: fieldSurface
    palette.highlight: "#3659bd"
    palette.highlightedText: "#ffffff"

    background: Rectangle {
        gradient: Gradient {
            GradientStop { position: 0; color: root.dark ? "#101b2d" : "#f7f9fc" }
            GradientStop { position: 1; color: root.dark ? "#1a2b45" : "#e6edf9" }
        }
    }

    function submit() {
        if (busy || !auth || username.text.trim() === "" || sessionBox.currentIndex < 0)
            return;
        busy = true;
        feedback = "";
        auth.login(username.text.trim(), password.text, sessionBox.currentIndex);
        password.clear();
    }

    function reveal(control) {
        if (!control.activeFocus || viewport.contentHeight <= viewport.height)
            return;
        const top = control.mapToItem(viewport.contentItem, 0, 0).y;
        const bottom = top + control.height;
        const margin = root.outerMargin;
        if (top < viewport.contentY + margin)
            viewport.contentY = Math.max(0, top - margin);
        else if (bottom > viewport.contentY + viewport.height - margin)
            viewport.contentY = Math.min(viewport.contentHeight - viewport.height,
                                         bottom + margin - viewport.height);
    }

    Connections {
        target: root.auth
        ignoreUnknownSignals: true
        function onLoginFailed() {
            root.busy = false;
            root.feedback = qsTr("로그인 실패 / Login failed. 다시 시도해 주세요.");
            password.forceActiveFocus();
        }
        function onLoginSucceeded() { password.clear(); }
    }

    component LoginField: TextField {
        id: field
        enabled: !root.busy
        implicitHeight: 42
        leftPadding: 12
        rightPadding: 12
        selectByMouse: true
        onActiveFocusChanged: if (activeFocus) Qt.callLater(root.reveal, field)
        background: Rectangle {
            color: root.fieldSurface
            radius: 8
            border.color: field.activeFocus ? root.focusRing : root.edge
            border.width: field.activeFocus ? 2 : 1
        }
    }

    component PowerButton: Button {
        id: powerButton
        flat: true
        implicitHeight: 40
        focusPolicy: Qt.StrongFocus
        onActiveFocusChanged: if (activeFocus) Qt.callLater(root.reveal, powerButton)
        contentItem: Text {
            text: powerButton.text
            font: powerButton.font
            color: powerButton.enabled ? root.ink : root.mutedInk
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
        }
        background: Rectangle {
            radius: 8
            color: powerButton.down || powerButton.hovered ? root.fieldSurface : "transparent"
            border.color: powerButton.activeFocus ? root.focusRing : root.divider
            border.width: powerButton.activeFocus ? 2 : 1
        }
    }

    Flickable {
        id: viewport
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, card.height + 2 * root.outerMargin)
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        clip: true
        ScrollBar.vertical: ScrollBar {
            policy: viewport.interactive ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
        }

        Rectangle {
            id: card
            x: Math.round((viewport.contentWidth - width) / 2)
            y: Math.round((viewport.contentHeight - height) / 2)
            width: Math.min(460, viewport.contentWidth - 2 * root.outerMargin)
            height: form.implicitHeight + 2 * root.cardPadding
            radius: 20
            color: root.surface
            border.color: root.divider

            ColumnLayout {
                id: form
                x: root.cardPadding
                y: root.cardPadding
                width: card.width - 2 * root.cardPadding
                spacing: root.compact ? 11 : 15

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Image {
                        Layout.preferredWidth: 50
                        Layout.preferredHeight: 50
                        source: "../../../hiyori/brand/hiyori-mark.svg"
                        sourceSize.width: 100
                        sourceSize.height: 100
                        fillMode: Image.PreserveAspectFit
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Label {
                            text: "Hiyori OS"
                            color: root.ink
                            font.pixelSize: 28
                            font.weight: Font.DemiBold
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                        }
                        Label {
                            text: qsTr("다시 만나 반갑습니다 / Welcome back")
                            color: root.mutedInk
                            font.pixelSize: 14
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Label {
                        text: qsTr("사용자 이름 / Username")
                        color: root.ink
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                    }
                    LoginField {
                        id: username
                        objectName: "username"
                        text: root.initialUser
                        focus: root.initialUser.length === 0
                        Layout.fillWidth: true
                        Accessible.name: qsTr("사용자 이름 / Username")
                        onAccepted: password.forceActiveFocus()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Label {
                        text: qsTr("암호 / Password")
                        color: root.ink
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                    }
                    LoginField {
                        id: password
                        objectName: "password"
                        echoMode: TextInput.Password
                        focus: root.initialUser.length > 0
                        Layout.fillWidth: true
                        Accessible.name: qsTr("암호 / Password")
                        onAccepted: root.submit()
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Label {
                        text: qsTr("세션 / Session")
                        color: root.ink
                        font.weight: Font.Medium
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                    }
                    ComboBox {
                        id: sessionBox
                        objectName: "session"
                        model: root.sessions
                        textRole: "name"
                        currentIndex: root.initialSession
                        enabled: !root.busy
                        Layout.fillWidth: true
                        implicitHeight: 42
                        leftPadding: 12
                        focusPolicy: Qt.StrongFocus
                        Accessible.name: qsTr("데스크톱 세션 / Desktop session")
                        onActiveFocusChanged: if (activeFocus) Qt.callLater(root.reveal, sessionBox)
                        background: Rectangle {
                            color: root.fieldSurface
                            radius: 8
                            border.color: sessionBox.activeFocus ? root.focusRing : root.edge
                            border.width: sessionBox.activeFocus ? 2 : 1
                        }
                    }
                }

                Label {
                    objectName: "feedback"
                    text: root.feedback
                    color: root.dark ? "#ffb4ae" : "#a92222"
                    visible: text.length > 0
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    Accessible.role: Accessible.AlertMessage
                }

                Button {
                    id: loginButton
                    objectName: "login"
                    text: root.busy ? qsTr("확인 중 / Signing in…") : qsTr("로그인 / Sign in")
                    enabled: !root.busy && root.auth !== null && username.text.trim().length > 0 && sessionBox.currentIndex >= 0
                    Layout.fillWidth: true
                    implicitHeight: 44
                    font.weight: Font.DemiBold
                    focusPolicy: Qt.StrongFocus
                    onClicked: root.submit()
                    onActiveFocusChanged: if (activeFocus) Qt.callLater(root.reveal, loginButton)
                    contentItem: Text {
                        text: loginButton.text
                        font: loginButton.font
                        color: "#ffffff"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        color: !loginButton.enabled ? "#5a6a84"
                             : loginButton.down ? "#274495"
                             : loginButton.hovered ? "#3659bd" : "#2f51ae"
                        radius: 8
                        border.width: loginButton.activeFocus ? 2 : 0
                        border.color: "#ffffff"
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: root.divider
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: width < 250 ? 1 : 2
                    columnSpacing: 10
                    rowSpacing: 8

                    PowerButton {
                        objectName: "reboot"
                        text: qsTr("다시 시작 / Restart")
                        enabled: !root.busy && root.auth !== null && root.auth.canReboot
                        Layout.fillWidth: true
                        onClicked: root.auth.reboot()
                    }
                    PowerButton {
                        objectName: "poweroff"
                        text: qsTr("종료 / Power off")
                        enabled: !root.busy && root.auth !== null && root.auth.canPowerOff
                        Layout.fillWidth: true
                        onClicked: root.auth.powerOff()
                    }
                }
            }
        }
    }
}
