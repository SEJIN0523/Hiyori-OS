import QtQuick
import QtTest
import "../live-build/config/includes.chroot/usr/share/sddm/themes/hiyori" as Hiyori

TestCase {
    id: testCase
    name: "HiyoriLogin"
    when: windowShown
    visible: true
    width: 1280
    height: 720

    ListModel {
        id: sessionData
        ListElement { name: "LXQt" }
        ListElement { name: "Openbox" }
    }
    QtObject {
        id: authBackend
        property int calls: 0
        property string receivedUser: ""
        property string receivedPassword: ""
        property int receivedSession: -1
        property bool canReboot: true
        property bool canPowerOff: true
        property int rebootCalls: 0
        property int powerOffCalls: 0
        signal loginFailed()
        signal loginSucceeded()
        function login(user, password, session) {
            calls++;
            receivedUser = user;
            receivedPassword = password;
            receivedSession = session;
        }
        function reboot() { rebootCalls++; }
        function powerOff() { powerOffCalls++; }
    }
    Component {
        id: loginComponent
        Hiyori.Login { auth: authBackend; sessions: sessionData }
    }
    property var page: null
    function init() {
        authBackend.calls = 0;
        authBackend.receivedPassword = "";
        authBackend.rebootCalls = 0;
        authBackend.powerOffCalls = 0;
        authBackend.canReboot = true;
        authBackend.canPowerOff = true;
        page = createTemporaryObject(loginComponent, testCase);
        verify(page !== null);
        wait(20);
    }
    function test_missing_username_is_rejected() {
        page.submit();
        compare(authBackend.calls, 0);
        compare(page.busy, false);
    }
    function test_login_routes_to_sddm_and_clears_password() {
        findChild(page, "username").text = " hiyori ";
        findChild(page, "password").text = "test-only-value";
        findChild(page, "session").currentIndex = 1;
        page.submit();
        compare(authBackend.calls, 1);
        compare(authBackend.receivedUser, "hiyori");
        compare(authBackend.receivedSession, 1);
        compare(authBackend.receivedPassword, "test-only-value");
        compare(findChild(page, "password").text, "");
        verify(page.busy);
        page.submit();
        compare(authBackend.calls, 1);
    }
    function test_failed_login_can_retry() {
        findChild(page, "username").text = "hiyori";
        const password = findChild(page, "password");
        password.text = "invalid-test-value";
        page.submit();
        authBackend.loginFailed();
        compare(page.busy, false);
        verify(page.feedback.length > 0);
        compare(password.text, "");
        password.text = "retry-test-value";
        page.submit();
        compare(authBackend.calls, 2);
        compare(authBackend.receivedPassword, "retry-test-value");
        compare(password.text, "");
        compare(page.feedback, "");
    }
    function test_no_session_is_rejected() {
        findChild(page, "username").text = "hiyori";
        findChild(page, "session").currentIndex = -1;
        page.submit();
        compare(authBackend.calls, 0);
    }
    function test_power_buttons_use_sddm() {
        findChild(page, "reboot").clicked();
        findChild(page, "poweroff").clicked();
        compare(authBackend.rebootCalls, 1);
        compare(authBackend.powerOffCalls, 1);
    }
    function test_power_capabilities_are_respected() {
        authBackend.canReboot = false;
        authBackend.canPowerOff = false;
        verify(!findChild(page, "reboot").enabled);
        verify(!findChild(page, "poweroff").enabled);
        mouseClick(findChild(page, "poweroff"));
        compare(authBackend.powerOffCalls, 0);
    }
    function test_keyboard_submit() {
        const username = findChild(page, "username");
        username.text = "hiyori";
        username.forceActiveFocus();
        const password = findChild(page, "password");
        keyClick(Qt.Key_Return);
        verify(password.activeFocus);
        keyClick(Qt.Key_T);
        keyClick(Qt.Key_Return);
        compare(authBackend.calls, 1);
        compare(password.text, "");
        verify(!findChild(page, "login").enabled);
    }
    function test_dark_variant_and_small_screen() {
        page.colorMode = "dark";
        page.width = 800;
        page.height = 600;
        wait(20);
        verify(page.dark);
        const button = findChild(page, "login");
        const bounds = button.mapToItem(page, 0, 0);
        verify(bounds.x >= 0 && bounds.y >= 0);
        verify(bounds.y + button.height <= page.height);
    }
    function test_keyboard_reaches_power_off_on_short_display() {
        page.width = 420;
        page.height = 320;
        const username = findChild(page, "username");
        username.text = "hiyori";
        username.forceActiveFocus();
        for (const name of ["password", "session", "login", "reboot", "poweroff"]) {
            const control = findChild(page, name);
            keyClick(Qt.Key_Tab);
            tryVerify(function() {
                const bounds = control.mapToItem(page, 0, 0);
                return control.activeFocus && bounds.y >= 0 && bounds.y + control.height <= page.height;
            });
        }
    }
}
