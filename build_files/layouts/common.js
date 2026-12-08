// Hiyori 화면 배치 공통 부분 (dock.js · topbar.js 앞에 붙여서 씀)
// 패널을 다루는 방식은 dalbit-os의 맥식 배치에서 가져왔습니다.
// @BROWSER@는 빌드 때 기본 브라우저의 .desktop 이름으로 바뀝니다.

// 배치를 다시 적용할 때 패널이 겹치지 않도록 기존 패널을 지웁니다.
function hiyoriRemovePanels() {
    var existing = panels()
    for (var p = 0; p < existing.length; p++) {
        existing[p].remove()
    }
}

// 시작 버튼(日 마크)
function hiyoriAddStart(panel) {
    var start = panel.addWidget("org.kde.plasma.kickoff")
    start.currentConfigGroup = ["General"]
    start.writeConfig("icon", "hiyori-symbolic")
    return start
}

// 시스템 트레이 + Hiyori 관리 + Hiyori 시계 (오른쪽 끝 묶음)
function hiyoriAddRightSide(panel) {
    var tray = panel.addWidget("org.kde.plasma.systemtray")
    // 시스템 트레이는 Wi-Fi · 소리 · 배터리만 보이게 (나머지는 ^ 안으로). 이미 쓰던 사용자는 /usr/libexec/hiyori/tray-tidy가 같은 일을 함
    try {
        // Plasma 6.6부터 시스템 트레이는 따로 된 컨테이너 없이 자기 설정(General)에 목록을 둠
        tray.currentConfigGroup = ["General"]
        tray.writeConfig("shownItems", ["org.kde.plasma.networkmanagement", "org.kde.plasma.volume", "org.kde.plasma.battery"])
        tray.writeConfig("hiddenItems", ["org.kde.plasma.clipboard", "org.kde.plasma.brightness", "org.kde.plasma.bluetooth",
            "org.kde.plasma.keyboardlayout", "org.kde.plasma.manage-inputmethod", "Fcitx", "fcitx", "org.fcitx.Fcitx5",
            "org.kde.kdeconnect", "org.kde.kscreen", "org.kde.plasma.devicenotifier", "org.kde.plasma.mediacontroller",
            "org.kde.plasma.vault", "org.kde.plasma.weather", "xwaylandvideobridge", "org.kde.plasma.printmanager",
            "org.kde.plasma.cameraindicator"])
        tray.writeConfig("scaleIconsToFit", false)
    } catch (e) { print("Hiyori: tray config failed: " + e) }
    // 분위기, 밝기, 전원, 업데이트, 되돌리기를 모은 Hiyori 관리 버튼
    panel.addWidget("org.hiyori.control")
    // Hiyori 시계: 독에서는 두 줄(시간 / 날짜), 얇은 막대에서는 한 줄(날짜 시간)
    panel.addWidget("org.hiyori.clock")
}
