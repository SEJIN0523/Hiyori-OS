// 새 사용자의 기본 화면 배치: 화면 아래 가운데에 떠 있는 독 하나.
// 앱 실행기, 고정 앱과 실행 중인 앱, 시스템 트레이, 시계가 모두 여기에 들어갑니다.

var dock = new Panel
dock.location = "bottom"
dock.height = 2 * Math.round(gridUnit * 2.9 / 2)
dock.floating = true
dock.lengthMode = "fit"
dock.alignment = "center"
dock.hiding = "none"

dock.addWidget("org.kde.plasma.kickoff")

var tasks = dock.addWidget("org.kde.plasma.icontasks")
tasks.currentConfigGroup = ["General"]
tasks.writeConfig("launchers", [
    "applications:com.google.Chrome.desktop",
    "applications:org.kde.dolphin.desktop",
    "applications:com.valvesoftware.Steam.desktop",
    "applications:systemsettings.desktop"
])

dock.addWidget("org.kde.plasma.marginsseparator")
dock.addWidget("org.kde.plasma.systemtray")
dock.addWidget("org.kde.plasma.digitalclock")

// 바탕화면은 그림 배경화면을 쓰고, 그림은 전역 테마가 지정합니다.
var desktops = desktopsForActivity(currentActivity())
for (var i = 0; i < desktops.length; i++) {
    desktops[i].wallpaperPlugin = "org.kde.image"
}
