// 배치 "위쪽 막대": 맥처럼 화면 위에 글자로 된 얇은 막대 한 줄. 독은 없음 (2026-12-08 사용자 요청 · 코카게 첫 시안)
// 왼쪽: 日 로고(시작 메뉴) · 열린 창 글자 탭 (지금 창에 밑줄)
// 오른쪽: 시스템 트레이(나머지 앱) · 와이파이 · 소리 · 배터리 알약 · Hiyori 관리 · 날짜와 시간 한 줄
// 바탕화면: 오른쪽 아래 HIYORI · 日和 (왼쪽 아래 큰 시계는 2026-12-09 사용자 요청으로 뺌. 위젯은 남겨 둠)
hiyoriRemovePanels()
hiyoriRemoveDeskWidgets()

var bar = new Panel
bar.location = "top"
bar.height = Math.round(gridUnit * 1.5)
bar.hiding = "none"
bar.floating = false
try { bar.lengthMode = "fill" } catch (e) { print("Hiyori: lengthMode not supported: " + e) }

hiyoriAddStart(bar, true)
bar.addWidget("org.kde.plasma.marginsseparator")
bar.addWidget("org.hiyori.tasks")
bar.addWidget("org.kde.plasma.panelspacer")
hiyoriAddRightSide(bar, true)

var ds = desktops()
for (var i = 0; i < ds.length; i++) {
    var g = screenGeometry(ds[i].screen)
    var u = gridUnit
    try {
        // 화면 가장자리에서 오른쪽 5.5% · 아래 10% (큰 시계를 켜면 그 둘째 줄과 같은 높이)
        ds[i].addWidget("org.hiyori.wordmark", Math.round(g.width * 0.945 - u * 10), Math.round(g.height * 0.90 - u * 2), Math.round(u * 10), Math.round(u * 2))
    } catch (e) { print("Hiyori: desktop widgets failed: " + e) }
}
