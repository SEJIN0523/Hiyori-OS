// 배치 "독": 화면 아래 가운데에 떠 있는 독 하나.
// 시작 버튼, 고정 앱과 실행 중인 앱, 시스템 트레이, Hiyori 관리, 시계가 모두 여기에 들어갑니다.
hiyoriRemovePanels()
hiyoriRemoveDeskWidgets()

var dock = new Panel
dock.location = "bottom"
dock.height = Math.round(gridUnit * 3.2)
// 창 피하기: 평소엔 보이고, 창이 독 자리까지 오면 숨음. 최대화한 창이 화면 끝까지 참 (2026-11-30 사용자 결정)
dock.hiding = "dodgewindows"
dock.floating = true
dock.alignment = "center"
try { dock.lengthMode = "fit" } catch (e) { print("Hiyori: lengthMode not supported: " + e) }

hiyoriAddStart(dock, false)

var tasks = dock.addWidget("org.kde.plasma.icontasks")
tasks.currentConfigGroup = ["General"]
tasks.writeConfig("launchers", [
    "applications:@BROWSER@",                     // 기본 브라우저 (2026-12-08부터 Firefox)
    "applications:org.hiyori.files.desktop",      // 파일 탐색기 자리: Hiyori 탐색기 (첫 화면 "내 컴퓨터")
    "applications:org.kde.haruna.desktop",
    "applications:org.kde.discover.desktop",
    "applications:systemsettings.desktop"
])
tasks.writeConfig("iconSpacing", 1)
tasks.writeConfig("maxStripes", 1)

dock.addWidget("org.kde.plasma.marginsseparator")
hiyoriAddRightSide(dock, false)
