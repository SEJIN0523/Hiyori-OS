// 배치 "위쪽 막대": 맥처럼 화면 위에 글자로 된 얇은 막대 한 줄. 독은 없음 (2026-12-08 사용자 요청)
// 왼쪽: 시작 버튼 · 지금 창 이름(누르면 열린 창 목록) · 앱 메뉴(지원하는 앱만)
// 오른쪽: 시스템 트레이 · Hiyori 관리 · 날짜와 시간 한 줄
// 창 전환은 창 이름 목록, Alt+Tab, Meta(개요)로 합니다.
hiyoriRemovePanels()

var bar = new Panel
bar.location = "top"
bar.height = Math.round(gridUnit * 1.4)
bar.hiding = "none"
bar.floating = false
try { bar.lengthMode = "fill" } catch (e) { print("Hiyori: lengthMode not supported: " + e) }

hiyoriAddStart(bar)

// 지금 창의 이름을 글자로 보여 주고, 누르면 열린 창 목록이 나옴
var wl = bar.addWidget("org.kde.plasma.windowlist")
try {
    wl.currentConfigGroup = ["General"]
    wl.writeConfig("showText", true)
} catch (e) { print("Hiyori: windowlist config failed: " + e) }

// 맥의 메뉴 막대처럼 앱 메뉴(파일 · 편집 ...)를 막대에 표시. 지원하지 않는 앱은 창 안에 메뉴가 그대로 있음
bar.addWidget("org.kde.plasma.appmenu")

bar.addWidget("org.kde.plasma.panelspacer")
hiyoriAddRightSide(bar)
