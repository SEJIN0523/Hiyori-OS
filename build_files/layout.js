// 새 사용자의 기본 화면 배치: 화면 아래 가운데에 떠 있는 독 하나.
// 시작 버튼(日 마크), 고정 앱과 실행 중인 앱, 시스템 트레이, Hiyori 관리, 시계가 모두 여기에 들어갑니다.
// 패널을 다루는 방식은 dalbit-os의 맥식 배치에서 가져왔습니다.

// 전역 테마를 다시 적용할 때 패널이 겹치지 않도록 기존 패널을 지웁니다.
var existing = panels()
for (var p = 0; p < existing.length; p++) {
    existing[p].remove()
}

var dock = new Panel
dock.location = "bottom"
dock.height = Math.round(gridUnit * 3.2)
// 창 피하기: 평소엔 보이고, 창이 독 자리까지 오면 숨음. 최대화한 창이 화면 끝까지 참 (2026-11-30 사용자 결정)
dock.hiding = "dodgewindows"
dock.floating = true
dock.alignment = "center"
try { dock.lengthMode = "fit" } catch (e) { print("Hiyori: lengthMode not supported: " + e) }

var start = dock.addWidget("org.kde.plasma.kickoff")
start.currentConfigGroup = ["General"]
start.writeConfig("icon", "hiyori-symbolic")

var tasks = dock.addWidget("org.kde.plasma.icontasks")
tasks.currentConfigGroup = ["General"]
tasks.writeConfig("launchers", [
    "applications:com.google.Chrome.desktop",
    "applications:org.kde.dolphin.desktop",
    "applications:org.videolan.VLC.desktop",
    "applications:org.kde.discover.desktop",
    "applications:systemsettings.desktop"
])
tasks.writeConfig("iconSpacing", 1)
tasks.writeConfig("maxStripes", 1)

dock.addWidget("org.kde.plasma.marginsseparator")
dock.addWidget("org.kde.plasma.systemtray")
// 분위기, 밝기, 전원, 업데이트, 되돌리기를 모은 Hiyori 관리 버튼
dock.addWidget("org.hiyori.control")
// 시간과 날짜를 같은 크기로, 오른쪽 정렬해 보여 주는 Hiyori 시계
dock.addWidget("org.hiyori.clock")

// 바탕화면은 그림 배경화면을 쓰고, 그림은 전역 테마가 지정합니다.
var ds = desktops()
for (var i = 0; i < ds.length; i++) {
    ds[i].wallpaperPlugin = "org.kde.image"
}
