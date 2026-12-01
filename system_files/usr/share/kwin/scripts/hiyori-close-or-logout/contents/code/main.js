// Hiyori OS: Alt+F4
// - 창이 선택되어 있으면 그 창을 닫습니다 (KDE 기본 동작과 같음).
// - 바탕화면이나 독이 선택되어 있거나 선택된 창이 없으면, Windows처럼 종료 창(절전 · 다시 시작 · 끄기 · 로그아웃)을 띄웁니다.
// KDE 기본 "창 닫기"(Alt+F4)와 겹치지 않도록, hiyori-setup이 로그인할 때 기본 단축키를 이쪽으로 옮깁니다.
function closeOrLogout() {
    var w = workspace.activeWindow;
    if (w && !w.desktopWindow && !w.dock && !w.splash) {
        if (w.closeable) {
            w.closeWindow();
        }
        return;
    }
    callDBus("org.kde.LogoutPrompt", "/LogoutPrompt", "org.kde.LogoutPrompt", "promptAll");
}

registerShortcut("Hiyori Close Or Logout",
                 "Hiyori: 창 닫기 (바탕화면에서는 종료 창)",
                 "Alt+F4",
                 closeOrLogout);
