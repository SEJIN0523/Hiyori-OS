// SPDX-License-Identifier: MIT
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Pane {
    id: root
    width: 1280
    height: 720
    padding: 0
    property var auth: null
    property var sessions: null
    property string initialUser: ""
    property int initialSession: 0
    property string colorMode: "light"
    property bool busy: false
    property string feedback: ""
    readonly property bool dark: colorMode === "dark"
    readonly property color ink: dark ? "#edf2fb" : "#18243a"
    readonly property color surface: dark ? "#1d2c45" : "#ffffff"
    readonly property color edge: dark ? "#526585" : "#aab8cd"
    palette.window: dark ? "#101b2d" : "#f5f7fb"
    palette.windowText: ink
    palette.text: ink
    palette.button: surface
    palette.buttonText: ink
    palette.base: surface
    palette.highlight: "#346beb"
    palette.highlightedText: "#ffffff"
    background: Rectangle { color: root.dark ? "#101b2d" : "#f5f7fb" }

    function submit() {
        if (busy || !auth || username.text.trim() === "" || sessionBox.currentIndex < 0)
            return;
        busy = true;
        feedback = "";
        auth.login(username.text.trim(), password.text, sessionBox.currentIndex);
        password.clear();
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

    Rectangle {
        width: Math.min(parent.width * 0.8, 900)
        height: width
        radius: width / 2
        x: parent.width - width * 0.65
        y: parent.height - height * 0.55
        color: root.dark ? "#1b3154" : "#e1eafd"
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(440, parent.width - 32)
        height: form.implicitHeight + 48
        radius: 16
        color: root.surface
        border.color: root.dark ? "#344762" : "#dce3ee"
        ColumnLayout {
            id: form
            anchors.fill: parent
            anchors.margins: 24
            spacing: 12
            Label {
                text: "Hiyori OS"
                color: root.ink
                font.pixelSize: 30
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            Label {
                text: qsTr("다시 만나 반갑습니다 / Welcome back")
                color: root.ink
                font.pixelSize: 14
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
            Label { text: qsTr("사용자 / User"); color: root.ink }
            TextField {
                id: username
                objectName: "username"
                text: root.initialUser
                enabled: !root.busy
                Layout.fillWidth: true
                implicitHeight: 40
                font.pixelSize: 14
                color: root.ink
                selectByMouse: true
                Accessible.name: qsTr("사용자 이름 / Username")
                onAccepted: password.forceActiveFocus()
                background: Rectangle {
                    color: root.surface; radius: 6
                    border.color: username.activeFocus ? "#346beb" : root.edge
                    border.width: username.activeFocus ? 2 : 1
                }
            }
            Label { text: qsTr("암호 / Password"); color: root.ink }
            TextField {
                id: password
                objectName: "password"
                enabled: !root.busy
                Layout.fillWidth: true
                implicitHeight: 40
                font.pixelSize: 14
                echoMode: TextInput.Password
                color: root.ink
                focus: true
                Accessible.name: qsTr("암호 / Password")
                onAccepted: root.submit()
                background: Rectangle {
                    color: root.surface; radius: 6
                    border.color: password.activeFocus ? "#346beb" : root.edge
                    border.width: password.activeFocus ? 2 : 1
                }
            }
            Label { text: qsTr("세션 / Session"); color: root.ink }
            ComboBox {
                id: sessionBox
                objectName: "session"
                model: root.sessions
                textRole: "name"
                currentIndex: root.initialSession
                enabled: !root.busy
                Layout.fillWidth: true
                implicitHeight: 36
                Accessible.name: qsTr("데스크톱 세션 / Desktop session")
                background: Rectangle {
                    color: root.surface; radius: 6
                    border.color: sessionBox.activeFocus ? "#346beb" : root.edge
                    border.width: sessionBox.activeFocus ? 2 : 1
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
                objectName: "login"
                text: root.busy ? qsTr("확인 중 / Signing in…") : qsTr("로그인 / Sign in")
                enabled: !root.busy && root.auth !== null && username.text.trim().length > 0 && sessionBox.currentIndex >= 0
                Layout.fillWidth: true
                implicitHeight: 42
                onClicked: root.submit()
                contentItem: Text {
                    text: parent.text; color: "#ffffff"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    color: parent.enabled ? "#346beb" : "#657796"
                    radius: 6
                    border.width: parent.activeFocus ? 2 : 0
                    border.color: root.dark ? "#edf2fb" : "#18243a"
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Button {
                    objectName: "reboot"
                    flat: true
                    text: qsTr("다시 시작 / Restart")
                    enabled: !root.busy && root.auth !== null && root.auth.canReboot
                    onClicked: root.auth.reboot()
                }
                Item { Layout.fillWidth: true }
                Button {
                    objectName: "poweroff"
                    flat: true
                    text: qsTr("종료 / Power off")
                    enabled: !root.busy && root.auth !== null && root.auth.canPowerOff
                    onClicked: root.auth.powerOff()
                }
            }
        }
    }
}
