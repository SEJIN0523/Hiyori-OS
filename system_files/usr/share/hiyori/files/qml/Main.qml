/*
 * Hiyori 탐색기 — 화면
 * 배치(2026-12-06 시안 A + B): 왼쪽 목록(내 컴퓨터 · 즐겨찾기 · 위치 · 휴지통),
 * 위에 탭 줄과 도구 줄(뒤로 · 앞으로 · 위로 · 경로 단추 · 새 폴더 · 정렬 · 보기 · 검색), 아래 상태 줄.
 * 첫 화면은 "내 컴퓨터"(폴더 · 즐겨찾기 · 드라이브). 폴더 안은 격자 또는 목록.
 * 파일 읽기와 작업은 main.py의 fs 객체가 맡습니다.
 * 모양 규칙은 Hiyori 관리 패널과 같음: 둥근 사각형, 옅은 바탕(tint), 강조색 하나.
 * 창 테두리(2026-12-09, 코카게 첫 시안): 제목 표시줄 없이 도구 줄이 곧 창 머리.
 *   도구 줄 · 왼쪽 목록의 빈 곳을 끌면 창 이동, 두 번 누르면 최대화, 오른쪽 끝 동그라미 셋 = 내리기 · 최대화 · 닫기.
 *   창 둘레 5px의 보이지 않는 띠로 크기 조절 (최대화하면 띠 · 둥근 모서리 없음).
 */
import QtCore
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.ApplicationWindow {
    id: win

    required property var fs
    property string startPath: ""
    property var startSelect: []      // 처음 열 때 골라 둘 항목 (다른 앱의 "폴더에서 보기")
    property bool startProps: false   // 다른 앱의 "속성 보기": 골라 둔 항목의 속성 창을 바로 띄움

    width: 1100
    height: 700
    minimumWidth: 640
    minimumHeight: 420
    visible: true
    title: placeName(tab.path) + " — Hiyori 탐색기"
    onClosing: fs.closeWindow(win)
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"

    // ---------- 창 테두리 (제목 표시줄 없음) ----------
    readonly property bool maxed: win.visibility === Window.Maximized || win.visibility === Window.FullScreen
    readonly property real edge: maxed ? 0 : 5          // 크기 조절 띠 (보이지 않음)
    readonly property real corner: maxed ? miyabiTokens.radius.maximized : miyabiTokens.radius.window
    readonly property var surfaces: {
        const c = Kirigami.Theme.backgroundColor
        return miyabiTokens.palette[c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722 < 0.5 ? "dark" : "light"]
    }
    readonly property real sidebarIconSize: miyabiTokens.size.sidebarIcon
    readonly property real sideRowHeight: Math.max(miyabiTokens.size.row, Kirigami.Units.gridUnit * 1.8)
    function toggleMax() { if (maxed) win.showNormal(); else win.showMaximized() }

    // ---------- 설정 (다음에 열 때도 그대로) ----------
    Settings {
        id: prefs
        category: "files"
        property string viewMode: "grid"     // grid · list
        property string sortKey: "name"      // name · date · size · kind
        property bool ascending: true
        property bool showHidden: false
        property real iconScale: 1.0         // Ctrl+휠 · Ctrl+= / Ctrl+- 로 격자 크기
        property bool grouping: false        // 날짜별로 묶어 보기 (목록 보기)
        property bool infoPane: false        // 오른쪽 정보 칸
        property alias winWidth: win.width
        property alias winHeight: win.height
    }

    // ---------- 상태 ----------
    readonly property real unit: Kirigami.Units.smallSpacing
    readonly property string home: fs.home()
    // 탭마다 경로와 뒤로/앞으로 기록
    property var tabs: [{ path: startPath !== "" ? startPath : "computer:", back: [], fwd: [] }]
    property int cur: 0
    readonly property var tab: tabs[Math.min(cur, tabs.length - 1)]
    readonly property bool inFolder: tab.path !== "computer:" && tab.path !== "trash:"

    property var entries: []          // 지금 폴더의 항목 (정렬됨)
    property string listError: ""
    property string freeText: ""
    property string filter: ""
    // 찾기: 기본은 지금 폴더 안 이름 거르기, "하위 폴더 포함"이면 뒤에서 하위 폴더까지 찾은 결과
    property bool deep: false
    property var deepResults: []
    property bool searching: false
    property int searchToken: 0
    readonly property bool deepMode: deep && filter.length >= 2
    property string kindFilter: "all"    // 종류 칩: all · image · video · audio · doc · archive
    readonly property var shown: {
        let list = deepMode ? deepResults
            : filter === "" ? entries
            : entries.filter(e => e.name.toLowerCase().indexOf(filter.toLowerCase()) !== -1)
        if (kindFilter !== "all")
            list = list.filter(e => e.cat === kindFilter || (kindFilter === "doc" && e.cat === "code"))
        return list
    }
    // 목록 보기에서 날짜별로 묶기: 묶음 제목 줄을 끼워 넣은 줄 목록 (각 항목 줄은 i = shown 안의 번호)
    readonly property bool grouped: prefs.grouping && prefs.sortKey === "date"
    readonly property var listRows: {
        if (!grouped) return shown
        const out = []
        let last = ""
        for (let i = 0; i < shown.length; i++) {
            const e = shown[i]
            if (e.group !== last) { out.push({ header: true, name: e.group, path: "#" + e.group }); last = e.group }
            out.push(Object.assign({ i: i }, e))
        }
        return out
    }
    function rowIndexOf(path) { return listRows.findIndex(r => r.path === path) }
    // 사진이 대부분인 폴더는 자동으로 크게
    readonly property bool photoFolder: entries.length > 0 && entries.filter(e => e.image).length / entries.length >= 0.6
    readonly property real gridScale: photoFolder ? Math.max(prefs.iconScale, 1.5) : prefs.iconScale
    property var cutSet: ({})         // 잘라 둔 항목 (흐리게)
    property string phone: ""         // 연결된 휴대폰 ID (KDE Connect)
    property real phoneChecked: 0

    property string busyText: ""      // 압축 진행 ("푸는 중 40%")
    property string pendingSelect: "" // 다시 읽은 뒤 골라 둘 항목 (방금 푼 폴더 등)

    property var sel: ({})            // 선택: 경로 → true
    property int selRev: 0
    property int anchor: -1           // Shift 범위 선택의 시작
    property var info: ({ folders: [], favorites: [], drives: [] })
    property var trashItems: []
    readonly property var usb: info.drives.filter(d => d.kind === "usb")
    property string notice: ""
    property bool editingPath: false

    function tint(a) { const c = Kirigami.Theme.textColor; return Qt.rgba(c.r, c.g, c.b, a) }
    function listIcon(entry) {
        if (entry.dir) return entry.icon && entry.icon !== "folder" ? entry.icon : "hiyori-files"
        if ((entry.ext || "").toLowerCase() === "pdf") return "hiyori-file-pdf-symbolic"
        if (/^(application-x-(executable|desktop|shellscript)|application-vnd\.appimage)/.test(entry.icon || "")) {
            return "hiyori-file-code-symbolic"
        }
        const names = { image: "image", video: "video", audio: "audio", archive: "archive", code: "code" }
        if (names[entry.cat]) return "hiyori-file-" + names[entry.cat] + "-symbolic"
        if (entry.cat === "doc") {
            return /^(odt|ods|odp|docx?|xlsx?|pptx?)$/i.test(entry.ext || "")
                ? "hiyori-file-office-symbolic" : "hiyori-file-text-symbolic"
        }
        return "hiyori-file-unknown-symbolic"
    }
    function baseName(p) { const i = p.lastIndexOf("/"); return i >= 0 && p.length > 1 ? p.slice(i + 1) : p }
    function placeName(p) {
        if (p === "computer:") return "내 컴퓨터"
        if (p === "trash:") return "휴지통"
        if (p === home) return "홈"
        if (p === "/") return "시스템"
        return baseName(p)
    }
    function say(t) { notice = t; noticeTimer.restart() }

    // ---------- 이동 ----------
    function setTab(t) { const a = tabs.slice(); a[cur] = t; tabs = a }
    function go(path) {
        if (path === tab.path) { refresh(); return }
        setTab({ path: path, back: tab.back.concat([tab.path]), fwd: [] })
        enter()
    }
    function goBack() {
        if (!tab.back.length) return
        const b = tab.back.slice(), to = b.pop()
        setTab({ path: to, back: b, fwd: [tab.path].concat(tab.fwd) })
        enter()
    }
    function goForward() {
        if (!tab.fwd.length) return
        const f = tab.fwd.slice(), to = f.shift()
        setTab({ path: to, back: tab.back.concat([tab.path]), fwd: f })
        enter()
    }
    function goUp() {
        if (!inFolder) return
        const up = fs.parentOf(tab.path)
        go(up !== "" ? up : "computer:")
    }
    // 새 위치로 들어갈 때: 선택 · 검색 비우고 다시 읽기
    function enter() {
        clearSel()
        filter = ""
        searchField.text = ""
        deepResults = []
        searching = false
        kindFilter = "all"
        editingPath = false
        refresh()
        content.forceActiveFocus()
    }
    function refresh() {
        if (tab.path === "computer:") {
            info = fs.computerInfo()
            fs.watch("")
        } else if (tab.path === "trash:") {
            trashItems = fs.trashList()
            fs.watch("")
        } else {
            const r = fs.listDir(tab.path, prefs.showHidden, prefs.sortKey, prefs.ascending)
            entries = r.entries
            listError = r.ok ? "" : r.error
            freeText = r.free || ""
            fs.watch(tab.path)
            // 사라진 항목은 선택에서 뺌
            const keep = {}
            for (const e of entries) if (sel[e.path] || e.path === pendingSelect) keep[e.path] = true
            pendingSelect = ""
            sel = keep; selRev++
            if (info.favorites.length === 0 && info.folders.length === 0) info = fs.computerInfo()
        }
    }
    function newTab(path) {
        tabs = tabs.concat([{ path: path || "computer:", back: [], fwd: [] }])
        cur = tabs.length - 1
        enter()
    }
    function closeTab(i) {
        if (tabs.length === 1) { win.close(); return }
        const a = tabs.slice(); a.splice(i, 1); tabs = a
        cur = Math.min(cur > i ? cur - 1 : cur, tabs.length - 1)
        enter()
    }

    // ---------- 선택 ----------
    function clearSel() { sel = ({}); selRev++; anchor = -1 }
    function selected() { return shown.filter(e => sel[e.path] === true) }
    function selectedPaths() { return selected().map(e => e.path) }
    function selectOnly(i) { const s = {}; s[shown[i].path] = true; sel = s; selRev++; anchor = i }
    function clickItem(i, mods) {
        if (mods & Qt.ControlModifier) {
            const s = Object.assign({}, sel), p = shown[i].path
            if (s[p]) delete s[p]; else s[p] = true
            sel = s; selRev++; anchor = i
        } else if ((mods & Qt.ShiftModifier) && anchor >= 0) {
            const s = {}, a = Math.min(anchor, i), b = Math.max(anchor, i)
            for (let k = a; k <= b; k++) s[shown[k].path] = true
            sel = s; selRev++
        } else {
            selectOnly(i)
        }
    }
    function selectAll() { const s = {}; for (const e of shown) s[e.path] = true; sel = s; selRev++ }
    // 두 번 누르기: 폴더는 들어가고, 압축 파일은 옆에 풀고(맥처럼), 나머지는 기본 앱으로
    function activate(e) {
        if (e.dir) go(e.path)
        else if (e.archive) extractOne(e.path, "")
        else fs.openFile(e.path)
    }
    function extractOne(path, password) {
        busyText = "푸는 중…"
        fs.extract(path, password)
    }
    // 끌 때 넘길 주소: 끄는 항목이 골라 둔 것 중 하나면 골라 둔 전부, 아니면 그것 하나
    function dragUrls(e) {
        const list = sel[e.path] === true ? selected() : [e]
        return list.map(x => x.url).join("\r\n") + "\r\n"
    }
    // 놓기: 같은 드라이브는 옮기기, 다른 드라이브 · 인터넷은 복사 (윈도우와 같음)
    function dropOn(drop, dest) {
        if (!drop.hasUrls) return
        const urls = []
        for (let i = 0; i < drop.urls.length; i++) urls.push(drop.urls[i].toString())
        let op
        if (dest === "trash:") {
            const local = urls.filter(u => u.startsWith("file://")).map(u => decodeURIComponent(u.slice(7)))
            fs.trash(local); op = "trash"
            remember({ type: "trash", paths: local })
        } else {
            op = fs.drop(urls, dest, "")
            const local = urls.filter(u => u.startsWith("file://")).map(u => decodeURIComponent(u.slice(7)))
            if (op === "move") remember({ type: "move", paths: local, dest: dest })
            else if (op === "copy" && local.length) remember({ type: "created", paths: local.map(x => dest + "/" + baseName(x)) })
        }
        // 보내는 쪽 앱이 원본을 지우지 않게 항상 "복사"로 받았다고 알림 (옮기기는 이쪽이 직접 함)
        drop.accept(Qt.CopyAction)
        if (op === "move") say(urls.length + "개 옮기는 중…")
        else if (op === "copy") say(urls.length + "개 복사하는 중…")
    }
    // 상자로 고르기: 보기 안의 사각형 r과 겹치는 항목을 고름 (Ctrl이면 원래 고른 것에 더함)
    function bandSelect(isGrid, r, base) {
        const s = Object.assign({}, base)
        if (!isGrid && grouped) {
            let y = 0
            for (const row of listRows) {
                const h = row.header ? groupHeaderHeight : rowHeight
                if (!row.header && y < r.y + r.height && y + h > r.y) s[row.path] = true
                y += h
            }
            sel = s; selRev++
            return
        }
        const cols = isGrid ? Math.max(1, Math.floor(grid.width / grid.cellWidth)) : 1
        const w = isGrid ? grid.cellWidth : list.width
        const h = isGrid ? grid.cellHeight : rowHeight
        for (let i = 0; i < shown.length; i++) {
            const x = isGrid ? (i % cols) * w : 0
            const y = Math.floor(i / cols) * h
            if (x < r.x + r.width && x + w > r.x && y < r.y + r.height && y + h > r.y) s[shown[i].path] = true
        }
        sel = s; selRev++
    }
    // 상자 고르기 상태 (빈 곳에서 끌거나, 항목의 이름 · 그림이 아닌 곳에서 끌 때). 좌표는 보기의 내용 좌표
    property bool banding: false
    property string bandView: ""          // "grid" · "list" · "trash"
    property point bandStart
    property rect bandRect
    property var bandBase: ({})
    property bool bandJustEnded: false    // 상자를 놓은 직후의 '누름'이 항목 누름으로 처리되지 않게
    function bandBegin(view, pt, ctrl) {
        bandView = view; bandStart = pt; banding = false
        bandBase = ctrl ? Object.assign({}, sel) : ({})
    }
    function bandMove(pt) {
        if (!banding && Math.abs(pt.x - bandStart.x) + Math.abs(pt.y - bandStart.y) < 6) return false
        banding = true
        bandRect = Qt.rect(Math.min(bandStart.x, pt.x), Math.min(bandStart.y, pt.y),
                           Math.abs(pt.x - bandStart.x), Math.abs(pt.y - bandStart.y))
        if (bandView === "trash") trashBand(bandRect, bandBase)
        else bandSelect(bandView === "grid", bandRect, bandBase)
        return true
    }
    function bandEnd() {
        bandJustEnded = banding
        banding = false
        if (bandJustEnded) Qt.callLater(() => { bandJustEnded = false })
    }
    // 휴지통 목록: 줄 높이로 겹치는 항목을 고름 (휴지통 선택은 이름으로 기억)
    readonly property real trashRowHeight: Kirigami.Units.gridUnit * 2
    function trashBand(r, base) {
        const s = Object.assign({}, base)
        for (let i = 0; i < trashItems.length; i++) {
            const y = i * trashRowHeight
            if (y < r.y + r.height && y + trashRowHeight > r.y) s[trashItems[i].name] = true
        }
        sel = s; selRev++
    }
    property int trashAnchor: -1
    function trashClicked(i, m) {
        const name = trashItems[i].name
        let s
        if ((m.modifiers & Qt.ShiftModifier) && trashAnchor >= 0) {
            s = (m.modifiers & Qt.ControlModifier) ? Object.assign({}, sel) : {}
            for (let k = Math.min(i, trashAnchor); k <= Math.max(i, trashAnchor); k++) s[trashItems[k].name] = true
        } else if (m.modifiers & Qt.ControlModifier) {
            s = Object.assign({}, sel)
            if (s[name]) delete s[name]; else s[name] = true
            trashAnchor = i
        } else {
            s = {}; s[name] = true
            trashAnchor = i
        }
        sel = s; selRev++
    }
    readonly property real rowHeight: Math.max(miyabiTokens.size.row, Kirigami.Units.gridUnit * 1.9)
    readonly property real groupHeaderHeight: Kirigami.Units.gridUnit * 2.2

    // ---------- 되돌리기 (Ctrl+Z, 최근 20개) ----------
    property var undoStack: []
    function remember(op) { undoStack = undoStack.concat([op]).slice(-20) }
    function undo() {
        if (!undoStack.length) { say("되돌릴 작업이 없습니다"); return }
        const st = undoStack.slice(), op = st.pop()
        undoStack = st
        if (op.type === "rename") {
            const err = fs.rename(op.to, baseName(op.from))
            say(err === "" ? "이름을 되돌렸습니다" : "되돌리지 못했습니다: " + err)
        } else if (op.type === "trash") {
            const n = fs.untrash(op.paths)
            say(n + "개를 휴지통에서 되살렸습니다")
        } else if (op.type === "move") {
            // 옮긴 곳(dest/이름)에서 원래 폴더로 다시 옮김
            const groups = {}
            for (const src of op.paths) {
                const from = fs.parentOf(src)
                ;(groups[from] = groups[from] || []).push(op.dest + "/" + baseName(src))
            }
            for (const back in groups) fs.move(groups[back], back)
            say("옮기기를 되돌리는 중…")
        } else if (op.type === "bulk") {
            let n = 0
            for (const pair of op.pairs) if (fs.rename(pair[1], baseName(pair[0])) === "") n++
            say(n + "개의 이름을 되돌렸습니다")
        } else if (op.type === "created") {
            // 새로 만든 것 · 복사해 온 것은 휴지통으로 (지우지 않고)
            fs.trash(op.paths)
            say("만든 항목을 휴지통으로 옮겼습니다")
        }
        refreshLater.restart()
    }

    // ---------- 작업 ----------
    function copySel(cut) {
        const p = selectedPaths()
        if (!p.length) return
        fs.setClipboard(p, cut)
        const cs = {}
        if (cut) for (const x of p) cs[x] = true
        cutSet = cs
        say(p.length + "개 " + (cut ? "잘라 둠" : "복사해 둠") + " · 붙여 넣을 곳에서 Ctrl+V")
    }
    function paste(dest) {
        const c = fs.clipboard()
        if (!c.paths.length) { say("붙여 넣을 파일이 없습니다"); return }
        if (c.cut) { fs.move(c.paths, dest); fs.setClipboard([], false); cutSet = ({}); remember({ type: "move", paths: c.paths, dest: dest }) }
        else { fs.copy(c.paths, dest); remember({ type: "created", paths: c.paths.map(x => dest + "/" + baseName(x)) }) }
        say(c.paths.length + "개 " + (c.cut ? "옮기는 중…" : "복사하는 중…"))
    }
    function trashSel() {
        const p = selectedPaths()
        if (!p.length) return
        fs.trash(p)
        remember({ type: "trash", paths: p })
        clearSel()
    }
    function newTextFile() {
        const made = fs.newTextFile(tab.path)
        if (made === "") { say("만들지 못했습니다"); return }
        remember({ type: "created", paths: [made] })
        pendingSelect = made
        refresh()
        askName("rename", made, baseName(made))
    }
    function askName(mode, path, current) {
        nameDialog.mode = mode
        nameDialog.target = path
        nameField.text = current
        nameDialog.error = ""
        nameDialog.open()
        nameField.forceActiveFocus()
        // 이름 바꾸기: 확장자 앞까지만 골라 둠
        const dot = current.lastIndexOf(".")
        nameField.select(0, mode === "rename" && dot > 0 ? dot : current.length)
    }

    Connections {
        target: fs
        function onDirChanged(path) { if (path === win.tab.path) refreshLater.restart() }
        function onJobFinished(op, ok, text) { win.say(text); win.refresh() }
        function onArchiveProgress(label, pct) { win.busyText = label + " " + pct + "%" }
        function onArchiveDone(ok, text, out) { win.busyText = ""; win.say(text); win.pendingSelect = out; win.refresh() }
        function onNeedPassword(path, wrong) {
            win.busyText = ""
            pwDialog.archive = path
            pwDialog.wrong = wrong
            pwField.text = ""
            pwDialog.open()
            pwField.forceActiveFocus()
        }
        function onSearchDone(token, results) {
            if (token !== win.searchToken) return
            win.deepResults = results
            win.searching = false
        }
    }
    Timer { id: refreshLater; interval: 250; onTriggered: win.refresh() }
    // 하위 폴더 찾기는 입력이 멈추고 0.4초 뒤에 시작
    Timer {
        id: deepTimer
        interval: 400
        onTriggered: {
            if (!win.deepMode || !win.inFolder) return
            win.searchToken++
            win.searching = true
            win.fs.search(win.tab.path, win.filter, prefs.showHidden, win.searchToken)
        }
    }
    Timer { id: noticeTimer; interval: 5000; onTriggered: win.notice = "" }
    // 내 컴퓨터 화면: USB를 꽂거나 뽑으면 바로 보이게 3초마다
    Timer { interval: 3000; repeat: true; running: win.tab.path === "computer:" && win.active; onTriggered: win.info = win.fs.computerInfo() }
    // 다른 화면에서도 왼쪽 "장치"가 USB를 따라가도록 (드라이브 목록만 가볍게)
    Timer {
        interval: 4000; repeat: true; running: win.tab.path !== "computer:" && win.active
        onTriggered: { const d = win.fs.drivesOnly(); if (JSON.stringify(d) !== JSON.stringify(win.info.drives)) win.info = Object.assign({}, win.info, { drives: d }) }
    }

    Component.onCompleted: {
        info = fs.computerInfo()
        refresh()
        if (startSelect.length) {
            const s = {}
            for (const x of startSelect) s[x] = true
            sel = s; selRev++
            scrollTo(startSelect[0])
            if (startProps) propsDialog.show(selected())
        }
    }
    // 항목이 보이도록 보기를 넘김
    function scrollTo(path) {
        const i = shown.findIndex(e => e.path === path)
        if (i < 0) return
        grid.positionViewAtIndex(i, GridView.Contain)
        list.positionViewAtIndex(rowIndexOf(path), ListView.Contain)
    }

    // ---------- 단축키 ----------
    readonly property bool typing: searchField.activeFocus || pathField.activeFocus || nameDialog.visible || confirmDialog.visible || pwDialog.visible || peek.visible || openWith.visible || bulkDialog.visible || propsDialog.visible
    property alias contentArea: content
    Shortcut { sequences: ["Alt+Left", "Back"]; onActivated: win.goBack() }
    Shortcut { sequences: ["Alt+Right", "Forward"]; onActivated: win.goForward() }
    Shortcut { sequence: "Alt+Up"; onActivated: win.goUp() }
    Shortcut { sequence: "Backspace"; enabled: !win.typing; onActivated: win.goBack() }
    Shortcut { sequences: ["Return", "Enter"]; enabled: !win.typing && win.inFolder
        onActivated: { const s = win.selected(); if (s.length === 1) win.activate(s[0]); else for (const e of s) if (!e.dir) win.fs.openFile(e.path) } }
    Shortcut { sequences: [StandardKey.Copy]; enabled: !win.typing && win.inFolder; onActivated: win.copySel(false) }
    Shortcut { sequences: [StandardKey.Cut]; enabled: !win.typing && win.inFolder; onActivated: win.copySel(true) }
    Shortcut { sequences: [StandardKey.Paste]; enabled: !win.typing && win.inFolder; onActivated: win.paste(win.tab.path) }
    Shortcut { sequences: [StandardKey.SelectAll]; enabled: !win.typing && win.inFolder; onActivated: win.selectAll() }
    Shortcut {
        sequences: [StandardKey.SelectAll]
        enabled: !win.typing && win.tab.path === "trash:"
        onActivated: { const s = {}; for (const t of win.trashItems) s[t.name] = true; win.sel = s; win.selRev++ }
    }
    Shortcut { sequence: "Delete"; enabled: !win.typing && win.inFolder; onActivated: win.trashSel() }
    Shortcut { sequence: "F2"; enabled: !win.typing && win.inFolder
        onActivated: { const s = win.selected(); if (s.length === 1) win.askName("rename", s[0].path, s[0].name); else if (s.length > 1) bulkDialog.show(s) } }
    Shortcut { sequence: "Ctrl+Shift+N"; enabled: win.inFolder; onActivated: win.askName("mkdir", win.tab.path, "새 폴더") }
    Shortcut { sequences: ["F5", StandardKey.Refresh]; onActivated: win.refresh() }
    Shortcut { sequence: "Ctrl+H"; onActivated: { prefs.showHidden = !prefs.showHidden; win.refresh() } }
    Shortcut { sequences: [StandardKey.Find]; enabled: win.inFolder; onActivated: searchField.forceActiveFocus() }
    Shortcut { sequence: "Ctrl+L"; enabled: win.inFolder; onActivated: { win.editingPath = true; pathField.text = win.tab.path; pathField.forceActiveFocus(); pathField.selectAll() } }
    Shortcut { sequences: [StandardKey.AddTab]; onActivated: win.newTab(win.inFolder ? win.tab.path : "computer:") }
    Shortcut { sequences: [StandardKey.Close]; onActivated: win.closeTab(win.cur) }
    Shortcut { sequence: "Escape"; enabled: !win.typing; onActivated: win.clearSel() }
    Shortcut { sequences: [StandardKey.Undo]; enabled: !win.typing; onActivated: win.undo() }
    Shortcut { sequence: "Space"; enabled: !win.typing && win.inFolder && !peek.visible
        onActivated: { const s = win.selected(); if (s.length) peek.show(win.shown.indexOf(s[0])) } }
    Shortcut { sequence: "Ctrl+N"; onActivated: win.fs.newWindow(win.inFolder ? win.tab.path : "", []) }
    Shortcut { sequences: ["Ctrl+=", "Ctrl++", StandardKey.ZoomIn]; onActivated: win.zoom(0.25) }
    Shortcut { sequences: ["Ctrl+-", StandardKey.ZoomOut]; onActivated: win.zoom(-0.25) }
    Shortcut { sequence: "Ctrl+0"; onActivated: prefs.iconScale = 1.0 }
    Shortcut { sequence: "Ctrl+Shift+C"; enabled: !win.typing; onActivated: win.copyPaths() }
    Shortcut { sequences: ["Alt+Return", "Alt+Enter"]; enabled: !win.typing && win.inFolder
        onActivated: { const s = win.selected(); if (s.length) propsDialog.show(s); else win.folderProps() } }
    Shortcut { sequences: ["Ctrl+I", "F11"]; onActivated: prefs.infoPane = !prefs.infoPane }
    readonly property bool typingPw: pwDialog.visible

    // ---------- 작은 부품 ----------
    component Icon16: Kirigami.Icon { implicitWidth: Kirigami.Units.iconSizes.small; implicitHeight: implicitWidth }
    // 도구 줄 버튼 (그림만, 마우스를 올리면 설명)
    component ToolBtn: QQC2.ToolButton {
        property string tip: ""
        icon.width: miyabiTokens.size.toolIcon
        icon.height: icon.width
        display: QQC2.AbstractButton.IconOnly
        text: tip
        QQC2.ToolTip.text: tip
        QQC2.ToolTip.visible: hovered && tip !== ""
        QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
    }
    // 왼쪽 목록 한 줄
    // 보기의 빈 곳 (항목 뒤): 누르면 선택 해제, 오른쪽 단추면 폴더 메뉴
    // 보기의 빈 곳 (항목 뒤): 누르면 선택 해제, 끌면 상자로 고르기, 오른쪽 단추면 폴더 메뉴
    component BgArea: MouseArea {
        id: bga
        property string view: "grid"
        z: -1
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: m => {
            content.forceActiveFocus()
            if (m.button === Qt.LeftButton) win.bandBegin(view, Qt.point(m.x, m.y), m.modifiers & Qt.ControlModifier)
        }
        onPositionChanged: m => { if (pressedButtons & Qt.LeftButton) win.bandMove(Qt.point(m.x, m.y)) }
        onReleased: win.bandEnd()
        onClicked: m => {
            if (win.bandJustEnded) return
            if (!(m.modifiers & Qt.ControlModifier)) win.clearSel()
            if (m.button === Qt.RightButton && view !== "trash") bgMenu.popup()
        }
    }
    // 상자 그림: 항목들 위에 그려지도록 보기마다 따로 둠 (누름은 받지 않음)
    component BandRect: Rectangle {
        property string view
        visible: win.banding && win.bandView === view
        x: win.bandRect.x; y: win.bandRect.y; width: win.bandRect.width; height: win.bandRect.height
        z: 100
        color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.15)
        border.width: 1
        border.color: Kirigami.Theme.highlightColor
        radius: 2
    }
    component SectionLabel: QQC2.Label {
        font.pointSize: Kirigami.Theme.smallFont.pointSize
        font.weight: Font.Medium
        opacity: 0.6
        Layout.topMargin: win.unit * 3
        Layout.leftMargin: win.unit * 2.5
    }

    // ---------- 화면 ----------
    Rectangle {
        id: frame
        anchors { fill: parent; margins: win.edge }
        radius: win.corner
        color: win.surfaces.opaque
        border.width: win.maxed ? 0 : 1
        border.color: win.tint(win.active ? 0.16 : 0.1)
    }
    // 크기 조절 띠: 네 변 + 네 모서리
    Repeater {
        model: win.maxed ? [] : [
            [Qt.LeftEdge, Qt.SizeHorCursor], [Qt.RightEdge, Qt.SizeHorCursor],
            [Qt.TopEdge, Qt.SizeVerCursor], [Qt.BottomEdge, Qt.SizeVerCursor],
            [Qt.LeftEdge | Qt.TopEdge, Qt.SizeFDiagCursor], [Qt.RightEdge | Qt.BottomEdge, Qt.SizeFDiagCursor],
            [Qt.RightEdge | Qt.TopEdge, Qt.SizeBDiagCursor], [Qt.LeftEdge | Qt.BottomEdge, Qt.SizeBDiagCursor]]
        delegate: MouseArea {
            required property var modelData
            readonly property int e: modelData[0]
            readonly property real g: win.edge + 4
            z: 100
            cursorShape: modelData[1]
            x: (e & Qt.RightEdge) ? win.width - g : 0
            y: (e & Qt.BottomEdge) ? win.height - g : 0
            width: (e & (Qt.LeftEdge | Qt.RightEdge)) ? g : win.width
            height: (e & (Qt.TopEdge | Qt.BottomEdge)) ? g : win.height
            onPressed: win.startSystemResize(e)
        }
    }

    // 창 머리(탭 줄 + 도구 줄)의 빈 곳: 끌면 창 이동, 두 번 누르면 최대화. 단추들은 이 위에 있어 먼저 눌림
    MouseArea {
        x: win.edge + 1 + sidebar.width
        y: win.edge
        width: Math.max(0, win.width - x - win.edge)
        height: 1 + toolRow.y + toolRow.height + win.unit * 2
        property point p
        onPressed: m => p = Qt.point(m.x, m.y)
        onPositionChanged: m => { if (pressed && Math.abs(m.x - p.x) + Math.abs(m.y - p.y) > 6) win.startSystemMove() }
        onDoubleClicked: win.toggleMax()
    }
    // 왼쪽 목록 맨 위의 빈 곳도 같은 일
    MouseArea {
        x: win.edge; y: win.edge
        width: sidebar.width
        height: win.unit * 2
        property point p
        onPressed: m => p = Qt.point(m.x, m.y)
        onPositionChanged: m => { if (pressed && Math.abs(m.x - p.x) + Math.abs(m.y - p.y) > 6) win.startSystemMove() }
        onDoubleClicked: win.toggleMax()
    }

    RowLayout {
        anchors { fill: parent; margins: win.edge + (win.maxed ? 0 : 1) }
        spacing: 0

        // ===== 왼쪽 목록 =====
        Rectangle {
            id: sidebar
            Layout.fillHeight: true
            Layout.preferredWidth: Math.min(Kirigami.Units.gridUnit * 11, win.width * 0.26)
            color: win.surfaces.opaque
            topLeftRadius: Math.max(0, win.corner - 1)
            bottomLeftRadius: Math.max(0, win.corner - 1)
            ColumnLayout {
                anchors { fill: parent; margins: win.unit * 2 }
                spacing: 1
                SideItem { app: win;
                    label: "내 컴퓨터"; icon: "computer-symbolic"; objectName: "computer:"
                    current: win.tab.path === "computer:"
                    onActivated: win.go("computer:")
                }
                // 즐겨찾기: 폴더를 여기로 끌어다 놓으면 추가
                Item {
                    Layout.fillWidth: true
                    implicitHeight: favLabel.implicitHeight + win.unit * 3 + (win.info.favorites.length === 0 ? favHint.implicitHeight : 0)
                    SectionLabel { id: favLabel; text: "즐겨찾기"; anchors { left: parent.left; bottom: favHint.visible ? favHint.top : parent.bottom } }
                    QQC2.Label {
                        id: favHint
                        visible: win.info.favorites.length === 0
                        anchors { left: parent.left; bottom: parent.bottom; leftMargin: win.unit * 2.5 }
                        text: "폴더를 여기로 끌어 오세요"
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        opacity: 0.45
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: win.unit * 2
                        color: "transparent"
                        border.width: 2
                        border.color: Kirigami.Theme.highlightColor
                        visible: favDrop.containsDrag
                    }
                    DropArea {
                        id: favDrop
                        anchors.fill: parent
                        onDropped: drop => {
                            for (let i = 0; i < drop.urls.length; i++) {
                                const u = drop.urls[i].toString()
                                if (!u.startsWith("file://")) continue
                                const p = decodeURIComponent(u.slice(7))
                                if (win.fs.isDir(p)) win.fs.addFavorite(p)
                            }
                            drop.accept(Qt.CopyAction)
                            win.info = win.fs.computerInfo()
                        }
                    }
                }
                Repeater {
                    model: win.info.favorites
                    delegate: SideItem { app: win;
                        required property var modelData
                        label: modelData.name; icon: "starred-symbolic"; objectName: modelData.path
                        opacity: modelData.missing ? 0.5 : 1
                        current: win.tab.path === modelData.path
                        onActivated: if (!modelData.missing) win.go(modelData.path)
                        onContext: { favMenu.path = modelData.path; favMenu.popup() }
                    }
                }
                SectionLabel { text: "위치" }
                Repeater {
                    model: win.info.folders
                    delegate: SideItem { app: win;
                        required property var modelData
                        label: modelData.name; icon: modelData.icon + "-symbolic"; objectName: modelData.path
                        current: win.tab.path === modelData.path
                        onActivated: win.go(modelData.path)
                    }
                }
                // USB 같은 이동식 장치: 꽂으면 나타나고, 꺼내기 단추
                SectionLabel { text: "장치"; visible: win.usb.length > 0 }
                Repeater {
                    model: win.usb
                    delegate: SideItem { app: win;
                        id: usbItem
                        required property var modelData
                        label: modelData.title; icon: "drive-removable-media-usb"; objectName: modelData.path
                        current: modelData.mounted && win.tab.path === modelData.path
                        onActivated: {
                            if (modelData.mounted) { win.go(modelData.path); return }
                            const p = win.fs.mount(modelData.device)
                            if (p !== "") win.go(p); else win.say("연결하지 못했습니다")
                        }
                        QQC2.ToolButton {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: win.unit }
                            implicitWidth: Kirigami.Units.gridUnit * 1.4
                            implicitHeight: implicitWidth
                            icon.name: "media-eject"
                            display: QQC2.AbstractButton.IconOnly
                            text: "꺼내기"
                            QQC2.ToolTip.text: "안전하게 꺼내기"
                            QQC2.ToolTip.visible: hovered
                            onClicked: {
                                if (win.tab.path.startsWith(usbItem.modelData.path)) win.go("computer:")
                                win.say("꺼내는 중…")
                                win.fs.eject(usbItem.modelData.disk)
                            }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
                SideItem { app: win;
                    label: "휴지통"; icon: "user-trash-symbolic"; objectName: "trash:"
                    current: win.tab.path === "trash:"
                    onActivated: win.go("trash:")
                }
            }
        }

        // ===== 오른쪽 =====
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            // --- 탭 줄 ---
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: win.unit * 2
                Layout.leftMargin: win.unit * 3
                Layout.rightMargin: win.unit * 3
                spacing: win.unit
                visible: win.tabs.length > 1
                Repeater {
                    model: win.tabs
                    delegate: Rectangle {
                        id: tabPill
                        required property var modelData
                        required property int index
                        readonly property bool active: index === win.cur
                        Layout.preferredWidth: Math.min(Kirigami.Units.gridUnit * 11, tabRow.implicitWidth + win.unit * 6)
                        implicitHeight: Kirigami.Units.gridUnit * 1.7
                        radius: win.unit * 2
                        color: active ? win.tint(0.1) : tabMouse.containsMouse ? win.tint(0.05) : "transparent"
                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            onClicked: m => { if (m.button === Qt.MiddleButton) win.closeTab(tabPill.index); else { win.cur = tabPill.index; win.enter() } }
                        }
                        RowLayout {
                            id: tabRow
                            anchors { fill: parent; leftMargin: win.unit * 3; rightMargin: win.unit }
                            spacing: win.unit
                            QQC2.Label {
                                Layout.fillWidth: true
                                text: win.placeName(tabPill.modelData.path)
                                elide: Text.ElideRight
                                font.weight: tabPill.active ? Font.Medium : Font.Normal
                            }
                            QQC2.ToolButton {
                                icon.name: "tab-close"
                                implicitWidth: Kirigami.Units.gridUnit * 1.2
                                implicitHeight: implicitWidth
                                display: QQC2.AbstractButton.IconOnly
                                text: "탭 닫기"
                                onClicked: win.closeTab(tabPill.index)
                            }
                        }
                    }
                }
                ToolBtn { icon.name: "tab-new"; tip: "새 탭 (Ctrl+T)"; onClicked: win.newTab(win.inFolder ? win.tab.path : "computer:") }
                Item { Layout.fillWidth: true }
            }

            // --- 도구 줄 (= 창 머리: 빈 곳을 끌면 이동, 두 번 누르면 최대화) ---
            RowLayout {
                id: toolRow
                Layout.fillWidth: true
                Layout.minimumHeight: miyabiTokens.size.toolbar
                Layout.margins: win.unit * 2
                Layout.leftMargin: win.unit * 3
                spacing: win.unit
                ToolBtn { icon.name: "go-previous"; tip: "뒤로 (Alt+←)"; enabled: win.tab.back.length > 0; onClicked: win.goBack() }
                ToolBtn { icon.name: "go-next"; tip: "앞으로 (Alt+→)"; enabled: win.tab.fwd.length > 0; onClicked: win.goForward() }
                ToolBtn { icon.name: "go-up"; tip: "위 폴더 (Alt+↑)"; enabled: win.inFolder; onClicked: win.goUp() }

                // 경로: 단추들 (Ctrl+L 또는 빈 곳을 누르면 직접 입력)
                Item {
                    Layout.fillWidth: true
                    implicitHeight: Kirigami.Units.gridUnit * 1.8
                    QQC2.TextField {
                        id: pathField
                        anchors.fill: parent
                        visible: win.editingPath
                        onAccepted: {
                            const t = text.trim().replace(/^~(?=\/|$)/, win.home)
                            if (win.fs.isDir(t)) win.go(t); else win.say("폴더를 찾을 수 없습니다: " + t)
                            win.editingPath = false
                        }
                        onActiveFocusChanged: if (!activeFocus) win.editingPath = false
                        Keys.onEscapePressed: win.editingPath = false
                    }
                    MouseArea {
                        anchors.fill: parent
                        visible: !win.editingPath && win.inFolder
                        onClicked: { win.editingPath = true; pathField.text = win.tab.path; pathField.forceActiveFocus(); pathField.selectAll() }
                    }
                    // 경로가 길어 앞이 가려지면 왼쪽을 흐리게 (앞부분이 더 있다는 표시)
                    Rectangle {
                        z: 2
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: Kirigami.Units.gridUnit * 1.5
                        visible: !win.editingPath && crumbFlick.contentX > 1
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: win.surfaces.opaque }
                            GradientStop { position: 1; color: "transparent" }
                        }
                    }
                    Flickable {
                        id: crumbFlick
                        anchors.fill: parent
                        visible: !win.editingPath
                        contentWidth: crumbRow.implicitWidth
                        clip: true
                        interactive: contentWidth > width
                        contentX: Math.max(0, contentWidth - width)
                        RowLayout {
                            id: crumbRow
                            height: parent.height
                            spacing: 2
                            Repeater {
                                model: {
                                    const p = win.tab.path
                                    if (p === "computer:" || p === "trash:") return [{ label: win.placeName(p), path: p }]
                                    const out = [{ label: "내 컴퓨터", path: "computer:" }]
                                    const underHome = p === win.home || p.startsWith(win.home + "/")
                                    let base = underHome ? win.home : ""
                                    out.push(underHome ? { label: "홈", path: win.home } : { label: "시스템", path: "/" })
                                    const rest = underHome ? p.slice(win.home.length) : p
                                    for (const part of rest.split("/").filter(x => x)) {
                                        base = base + "/" + part
                                        out.push({ label: part, path: base })
                                    }
                                    return out
                                }
                                delegate: RowLayout {
                                    required property var modelData
                                    required property int index
                                    spacing: 2
                                    QQC2.Label { visible: index > 0; text: "›"; opacity: 0.4 }
                                    QQC2.ToolButton {
                                        text: modelData.label
                                        font.weight: modelData.path === win.tab.path ? Font.DemiBold : Font.Normal
                                        onClicked: win.go(modelData.path)
                                    }
                                }
                            }
                        }
                    }
                }

                ToolBtn { icon.name: "folder-new"; tip: "새 폴더 (Ctrl+Shift+N)"; visible: win.inFolder; onClicked: win.askName("mkdir", win.tab.path, "새 폴더") }
                ToolBtn {
                    id: sortBtn
                    icon.name: "view-sort"; tip: "정렬"; visible: win.inFolder
                    onClicked: sortMenu.popup(sortBtn, 0, sortBtn.height)
                }
                ToolBtn {
                    visible: win.inFolder
                    icon.name: prefs.viewMode === "grid" ? "view-list-details" : "view-list-icons"
                    tip: prefs.viewMode === "grid" ? "목록으로 보기" : "격자로 보기"
                    onClicked: prefs.viewMode = prefs.viewMode === "grid" ? "list" : "grid"
                }
                ToolBtn {
                    visible: win.inFolder
                    checkable: true
                    checked: prefs.infoPane
                    icon.name: "documentinfo"
                    tip: "정보 칸 (Ctrl+I)"
                    onToggled: prefs.infoPane = checked
                }
                Kirigami.SearchField {
                    id: searchField
                    visible: win.inFolder
                    Layout.preferredWidth: Math.min(Kirigami.Units.gridUnit * 11, Math.max(80, (win.width - 640) * 0.32))
                    placeholderText: "이 폴더에서 찾기"
                    onTextChanged: { win.filter = text; win.clearSel(); if (win.deep) deepTimer.restart() }
                    Keys.onEscapePressed: { text = ""; content.forceActiveFocus() }
                }
                ToolBtn {
                    visible: win.inFolder
                    checkable: true
                    checked: win.deep
                    icon.name: "view-list-tree"
                    tip: win.deep ? "하위 폴더까지 찾는 중 (누르면 이 폴더만)" : "하위 폴더까지 찾기"
                    onToggled: { win.deep = checked; win.deepResults = []; if (checked) deepTimer.restart() }
                }
                Item { Layout.fillWidth: !win.inFolder }
                // 창 단추: 내리기 · 최대화 · 닫기 (작은 동그라미, 닫기는 강조색)
                Row {
                    Layout.leftMargin: win.unit * 2
                    spacing: 0
                    Repeater {
                        model: [["min", "내리기", "window-minimize-symbolic"], ["max", "최대화", "window-maximize-symbolic"], ["close", "닫기", "window-close-symbolic"]]
                        delegate: QQC2.AbstractButton {
                            id: wb
                            required property var modelData
                            text: modelData[1]
                            hoverEnabled: true
                            implicitWidth: miyabiTokens.size.windowTarget
                            implicitHeight: implicitWidth
                            background: Rectangle {
                                radius: 6
                                color: "transparent"
                                border.width: wb.visualFocus ? miyabiTokens.size.focus : 0
                                border.color: Kirigami.Theme.highlightColor
                            }
                            contentItem: Item {
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 12
                                    height: width
                                    radius: width / 2
                                    color: wb.modelData[0] === "close" ? Kirigami.Theme.highlightColor
                                           : win.tint(wb.hovered || wb.visualFocus ? 0.30 : 0.18)
                                    opacity: win.active || wb.hovered || wb.visualFocus ? 1 : 0.66
                                    Kirigami.Icon {
                                        anchors.centerIn: parent
                                        width: 10
                                        height: width
                                        visible: wb.hovered || wb.visualFocus
                                        source: wb.modelData[2]
                                        isMask: true
                                        color: wb.modelData[0] === "close" ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                                    }
                                }
                            }
                            onClicked: {
                                if (modelData[0] === "min") win.showMinimized()
                                else if (modelData[0] === "max") win.toggleMax()
                                else win.close()
                            }
                            QQC2.ToolTip.text: text
                            QQC2.ToolTip.visible: hovered
                            QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                        }
                    }
                }
            }

            // --- 내용 ---
            FocusScope {
                id: content
                Layout.fillWidth: true
                Layout.fillHeight: true
                focus: true
                Rectangle {
                    anchors.fill: parent
                    z: -2
                    color: win.surfaces.content
                    bottomRightRadius: Math.max(0, win.corner - 1)
                    topLeftRadius: win.maxed ? 0 : miyabiTokens.radius.control
                }
                Rectangle {
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    z: -1
                    height: 1
                    color: win.tint(0.16)
                }
                // 오른쪽 정보 칸 (Ctrl+I)
                InfoPane {
                    id: infoPane
                    app: win
                    anchors { top: parent.top; bottom: parent.bottom; right: parent.right; rightMargin: win.unit * 2; bottomMargin: win.unit * 2 }
                    width: Kirigami.Units.gridUnit * 15
                    visible: prefs.infoPane && win.inFolder
                }
                // 키보드로 이동: 화살표 · Home/End · PageUp/Down, 글자를 치면 그 글자로 시작하는 이름으로
                property string typed: ""
                Timer { id: typedReset; interval: 900; onTriggered: content.typed = "" }
                Keys.onPressed: ev => {
                    if (!win.inFolder || win.typing || win.shown.length === 0) return
                    const n = win.shown.length
                    const cols = prefs.viewMode === "grid" ? Math.max(1, Math.floor(grid.width / grid.cellWidth)) : 1
                    const rows = Math.max(1, Math.floor((prefs.viewMode === "grid" ? grid.height / grid.cellHeight : list.height / win.rowHeight)))
                    let i = win.anchor >= 0 ? win.anchor : -1
                    let to = -1
                    switch (ev.key) {
                    case Qt.Key_Right: to = prefs.viewMode === "grid" ? i + 1 : -1; break
                    case Qt.Key_Left: to = prefs.viewMode === "grid" ? i - 1 : -1; break
                    case Qt.Key_Down: to = i < 0 ? 0 : i + cols; break
                    case Qt.Key_Up: to = i - cols; break
                    case Qt.Key_Home: to = 0; break
                    case Qt.Key_End: to = n - 1; break
                    case Qt.Key_PageDown: to = i + cols * rows; break
                    case Qt.Key_PageUp: to = i - cols * rows; break
                    default:
                        if (ev.text.length === 1 && ev.text.trim() !== "" && !(ev.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
                            content.typed += ev.text.toLowerCase()
                            typedReset.restart()
                            const start = content.typed.length === 1 ? i + 1 : Math.max(0, i)
                            for (let k = 0; k < n; k++) {
                                const j = (start + k) % n
                                if (win.shown[j].name.toLowerCase().startsWith(content.typed)) { to = j; break }
                            }
                            if (to < 0) return
                        } else return
                    }
                    if (to < 0 && ev.key !== Qt.Key_Up && ev.key !== Qt.Key_Left && ev.key !== Qt.Key_PageUp) return
                    to = Math.max(0, Math.min(n - 1, to))
                    if (ev.modifiers & Qt.ShiftModifier && win.anchor >= 0) {
                        const s = {}, a = Math.min(win.anchor, to), b = Math.max(win.anchor, to)
                        for (let k = a; k <= b; k++) s[win.shown[k].path] = true
                        win.sel = s; win.selRev++
                    } else {
                        win.selectOnly(to)
                    }
                    grid.positionViewAtIndex(to, GridView.Contain)
                    list.positionViewAtIndex(win.rowIndexOf(win.shown[to].path), ListView.Contain)
                    if (peek.visible) peek.show(to)
                    ev.accepted = true
                }

                // ===== 내 컴퓨터 =====
                QQC2.ScrollView {
                    anchors.fill: parent
                    visible: win.tab.path === "computer:"
                    contentWidth: availableWidth
                    ColumnLayout {
                        width: parent.width
                        spacing: win.unit * 2
                        Item { implicitHeight: 1 }
                        SectionLabel { text: "폴더"; Layout.leftMargin: win.unit * 6 }
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: win.unit * 5
                            Layout.rightMargin: win.unit * 5
                            columns: Math.max(3, Math.floor(width / (Kirigami.Units.gridUnit * 7)))
                            columnSpacing: win.unit * 2
                            rowSpacing: win.unit * 2
                            Repeater {
                                model: win.info.folders
                                delegate: FolderTile { app: win;
                                    required property var modelData
                                    name: modelData.name; icon: modelData.icon
                                    onActivated: win.go(modelData.path)
                                    onMiddle: win.newTab(modelData.path)
                                }
                            }
                        }
                        SectionLabel { text: "즐겨찾기"; Layout.leftMargin: win.unit * 6; visible: win.info.favorites.length > 0 }
                        GridLayout {
                            visible: win.info.favorites.length > 0
                            Layout.fillWidth: true
                            Layout.leftMargin: win.unit * 5
                            Layout.rightMargin: win.unit * 5
                            columns: Math.max(3, Math.floor(width / (Kirigami.Units.gridUnit * 7)))
                            columnSpacing: win.unit * 2
                            rowSpacing: win.unit * 2
                            Repeater {
                                model: win.info.favorites
                                delegate: FolderTile { app: win;
                                    required property var modelData
                                    name: modelData.name; icon: "folder"
                                    opacity: modelData.missing ? 0.45 : 1
                                    onActivated: if (!modelData.missing) win.go(modelData.path)
                                    onMiddle: win.newTab(modelData.path)
                                    onContext: { favMenu.path = modelData.path; favMenu.popup() }
                                }
                            }
                            // 한 줄을 다 못 채울 때 칸이 늘어나지 않도록 빈 자리로 채움
                            Repeater {
                                model: (parent.columns - win.info.favorites.length % parent.columns) % parent.columns
                                delegate: Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }
                            }
                        }
                        SectionLabel { text: "장치 및 드라이브"; Layout.leftMargin: win.unit * 6 }
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: win.unit * 5
                            Layout.rightMargin: win.unit * 5
                            Layout.bottomMargin: win.unit * 5
                            // 카드 폭 약 12줄 기준으로 칸 수를 정함 (드라이브가 적어도 카드가 한 줄 끝까지 늘어나지 않게 빈칸으로 채움)
                            columns: Math.max(2, Math.floor(width / (Kirigami.Units.gridUnit * 12)))
                            columnSpacing: win.unit * 2
                            rowSpacing: win.unit * 2
                            Repeater {
                                model: win.info.drives
                                delegate: DriveTile { app: win; required property var modelData; d: modelData; Layout.fillHeight: true }   // 한 줄의 카드 높이를 맞춤 (단추가 있는 카드에 맞춰짐)
                            }
                            Repeater {
                                model: (parent.columns - win.info.drives.length % parent.columns) % parent.columns
                                delegate: Item { Layout.fillWidth: true; Layout.preferredWidth: 1 }
                            }
                        }
                    }
                }

                // ===== 휴지통 =====
                ColumnLayout {
                    anchors.fill: parent
                    visible: win.tab.path === "trash:"
                    spacing: 0
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.margins: win.unit * 3
                        QQC2.Label { Layout.fillWidth: true; text: win.trashItems.length ? "항목 " + win.trashItems.length + "개 · 되살리면 원래 자리로 돌아갑니다" : "휴지통이 비어 있습니다"; opacity: 0.7 }
                        QQC2.Button {
                            text: "선택 되살리기"
                            enabled: Object.keys(win.sel).length > 0
                            onClicked: { const r = win.fs.restore(Object.keys(win.sel)); win.clearSel(); win.refresh(); win.say(r !== "" ? r : "되살렸습니다") }
                        }
                        QQC2.CheckBox {
                            text: "30일 지난 항목 자동 비우기"
                            checked: win.fs.trashAutoClean()
                            onToggled: win.fs.setTrashAutoClean(checked)
                        }
                        QQC2.Button {
                            text: "비우기"
                            enabled: win.trashItems.length > 0
                            onClicked: confirmDialog.open()
                        }
                    }
                    ListView {
                        id: trashList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        interactive: false
                        boundsBehavior: Flickable.StopAtBounds
                        model: win.trashItems
                        Kirigami.WheelHandler { target: trashList }
                        QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                        // 누르기 · Ctrl · Shift로 고르기, 아무 데서나 끌면 상자로 고르기 (휴지통 항목은 끌어 옮기지 않음)
                        BgArea { view: "trash"; width: trashList.width; height: Math.max(trashList.height, trashList.contentHeight) }
                        BandRect { view: "trash" }
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool picked: (win.selRev, win.sel[modelData.name] === true)
                            width: ListView.view.width
                            height: win.trashRowHeight
                            color: picked ? Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.22) : "transparent"
                            RowLayout {
                                anchors { fill: parent; leftMargin: win.unit * 4; rightMargin: win.unit * 4 }
                                spacing: win.unit * 3
                                Kirigami.Icon { source: modelData.icon; fallback: modelData.fallback; implicitWidth: Kirigami.Units.iconSizes.smallMedium; implicitHeight: implicitWidth }
                                QQC2.Label { Layout.fillWidth: true; text: modelData.name; elide: Text.ElideMiddle }
                                QQC2.Label { Layout.preferredWidth: parent.width * 0.4; text: modelData.orig; elide: Text.ElideMiddle; opacity: 0.6 }
                                QQC2.Label { Layout.preferredWidth: Kirigami.Units.gridUnit * 6; text: modelData.when; opacity: 0.6 }
                            }
                            MouseArea {
                                anchors.fill: parent
                                onPressed: m => win.bandBegin("trash", mapToItem(trashList.contentItem, m.x, m.y), m.modifiers & Qt.ControlModifier)
                                onPositionChanged: m => win.bandMove(mapToItem(trashList.contentItem, m.x, m.y))
                                onReleased: win.bandEnd()
                                onClicked: m => { if (!win.bandJustEnded) win.trashClicked(index, m) }
                            }
                        }
                    }
                }

                // ===== 폴더 안 =====
                // 종류 칩: 전체 · 사진 · 동영상 · 음악 · 문서 · 압축 (그 종류가 있을 때만 보임)
                RowLayout {
                    id: chips
                    anchors { left: parent.left; top: parent.top; leftMargin: win.unit * 4; topMargin: win.unit }
                    visible: win.inFolder && chipModel.length > 2
                    spacing: win.unit * 1.5
                    readonly property var chipModel: {
                        const have = {}
                        for (const e of (win.deepMode ? win.deepResults : win.entries)) have[e.cat === "code" ? "doc" : e.cat] = true
                        return [["all", "전체"], ["image", "사진"], ["video", "동영상"], ["audio", "음악"], ["doc", "문서"], ["archive", "압축"]]
                            .filter(c => c[0] === "all" || have[c[0]] || win.kindFilter === c[0])
                    }
                    Repeater {
                        model: chips.chipModel
                        delegate: QQC2.Button {
                            required property var modelData
                            text: modelData[1]
                            flat: win.kindFilter !== modelData[0]
                            highlighted: win.kindFilter === modelData[0]
                            implicitHeight: Kirigami.Units.gridUnit * 1.5
                            onClicked: { win.kindFilter = modelData[0]; win.clearSel() }
                        }
                    }
                }

                Item {
                    anchors { fill: parent; topMargin: chips.visible ? chips.height + win.unit * 2 : 0; rightMargin: infoPane.visible ? infoPane.width + win.unit * 3 : 0 }
                    visible: win.inFolder

                    // 빈 화면: 그림과 한 줄 안내
                    ColumnLayout {
                        anchors.centerIn: parent
                        visible: win.listError !== "" || (win.shown.length === 0)
                        spacing: win.unit * 2
                        opacity: 0.55
                        Kirigami.Icon {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: Kirigami.Units.iconSizes.enormous * 0.75
                            implicitHeight: implicitWidth
                            source: win.listError !== "" ? "dialog-warning" : (win.searching || win.filter !== "" || win.kindFilter !== "all") ? "edit-find" : "folder-open"
                        }
                        QQC2.Label {
                            Layout.alignment: Qt.AlignHCenter
                            horizontalAlignment: Text.AlignHCenter
                            text: win.listError !== "" ? win.listError
                                : win.searching ? "하위 폴더까지 찾는 중…"
                                : win.filter !== "" ? "찾는 이름이 없습니다"
                                : win.kindFilter !== "all" ? "이 종류의 파일이 없습니다"
                                : "빈 폴더입니다\n파일을 끌어다 놓거나 오른쪽 단추로 새로 만들 수 있어요"
                        }
                    }

                    // 빈 곳: 누르면 선택 해제, 오른쪽 단추면 폴더 메뉴
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: m => { win.clearSel(); content.forceActiveFocus(); if (m.button === Qt.RightButton) bgMenu.popup() }
                    }
                    // 폴더 빈 곳에 놓기 = 지금 폴더로 (하위 폴더 찾기 결과에서는 놓지 않음)
                    DropArea {
                        id: viewDrop
                        anchors.fill: parent
                        enabled: !win.deepMode
                        onDropped: drop => win.dropOn(drop, win.tab.path)
                    }

                    // 격자 보기
                    GridView {
                        id: grid
                        anchors { fill: parent; leftMargin: win.unit * 3; rightMargin: win.unit * 2 }
                        visible: prefs.viewMode === "grid"
                        clip: true
                        model: win.shown
                        readonly property real iconSize: Math.round(Kirigami.Units.iconSizes.huge * win.gridScale)
                        cellWidth: Math.floor(width / Math.max(1, Math.floor(width / (Kirigami.Units.gridUnit * 6.5 * win.gridScale))))
                        cellHeight: Math.round(iconSize + Kirigami.Units.gridUnit * 3.8)
                        boundsBehavior: Flickable.StopAtBounds
                        // 마우스로 끌면 상자 고르기가 되도록 끌어서 넘기기는 끄고, 휠로만 넘김
                        interactive: false
                        // Ctrl+휠: 크기 바꾸기, 그냥 휠: 넘기기
                        Kirigami.WheelHandler {
                            target: grid
                            onWheel: w => { if (w.modifiers & Qt.ControlModifier) { win.zoom(w.angleDelta.y > 0 ? 0.25 : -0.25); w.accepted = true } }
                        }
                        QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                        BgArea { view: "grid"; width: grid.width; height: Math.max(grid.height, grid.contentHeight) }
                        BandRect { view: "grid" }
                        delegate: Item {
                            id: cell
                            required property var modelData
                            required property int index
                            readonly property bool picked: (win.selRev, win.sel[modelData.path] === true)
                            width: grid.cellWidth
                            height: grid.cellHeight
                            opacity: (win.cutSet, win.cutSet[modelData.path] === true) ? 0.45 : 1
                            Rectangle {
                                anchors { fill: parent; margins: win.unit }
                                radius: win.unit * 3
                                color: cell.picked ? Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.22)
                                     : cellMouse.containsMouse ? win.tint(0.05) : "transparent"
                                ColumnLayout {
                                    anchors { fill: parent; margins: win.unit * 1.5 }
                                    spacing: win.unit
                                    Item {
                                        id: cellPic
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: grid.iconSize
                                        Kirigami.Icon {
                                            anchors.centerIn: parent
                                            width: grid.iconSize; height: width
                                            source: cell.modelData.icon; fallback: cell.modelData.fallback
                                            visible: !thumb.visible
                                        }
                                        // 사진은 미리보기 (작게 줄여 읽음), 동영상 · 문서는 Dolphin이 만들어 둔 미리보기 그림이 있으면
                                        Image {
                                            id: thumb
                                            anchors.centerIn: parent
                                            width: grid.iconSize * 1.25; height: grid.iconSize
                                            source: cell.modelData.image ? cell.modelData.url : (cell.modelData.thumb || "")
                                            sourceSize.width: 256; sourceSize.height: 256
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                            cache: true
                                            visible: status === Image.Ready
                                        }
                                        // 폴더 색 (오른쪽 위 점)
                                        Rectangle {
                                            visible: !!cell.modelData.color
                                            color: cell.modelData.color || "transparent"
                                            width: Kirigami.Units.gridUnit * 0.7; height: width; radius: width / 2
                                            border.width: 2
                                            border.color: Kirigami.Theme.backgroundColor
                                            anchors { right: parent.right; top: parent.top; rightMargin: (parent.width - grid.iconSize) / 2 - width / 3 }
                                        }
                                    }
                                    QQC2.Label {
                                        id: cellName
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        text: cell.modelData.name
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignTop
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideMiddle
                                        opacity: cell.modelData.hidden ? 0.6 : 1
                                    }
                                }
                            }
                            MouseArea {
                                id: cellMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                // 그림이나 이름 위에서 끌면 파일 끌기, 그 밖(칸의 빈 부분)에서 끌면 상자로 고르기
                                property bool bandMode: false
                                drag.target: bandMode ? null : cellGhost
                                function onContent(x, y) {
                                    const pic = cellPic.mapToItem(cellMouse, (cellPic.width - grid.iconSize * 1.25) / 2, 0)
                                    if (x >= pic.x && x <= pic.x + grid.iconSize * 1.25 && y >= pic.y && y <= pic.y + cellPic.height) return true
                                    const tw = Math.min(cellName.width, cellName.contentWidth)
                                    const t = cellName.mapToItem(cellMouse, (cellName.width - tw) / 2, 0)
                                    return x >= t.x - 4 && x <= t.x + tw + 4 && y >= t.y && y <= t.y + cellName.contentHeight + 2
                                }
                                onPressed: m => {
                                    bandMode = m.button === Qt.LeftButton && !onContent(m.x, m.y)
                                    if (bandMode) {
                                        content.forceActiveFocus()
                                        win.bandBegin("grid", mapToItem(grid.contentItem, m.x, m.y), m.modifiers & Qt.ControlModifier)
                                    }
                                }
                                onPositionChanged: m => { if (bandMode && (pressedButtons & Qt.LeftButton)) win.bandMove(mapToItem(grid.contentItem, m.x, m.y)) }
                                onClicked: m => { if (!win.bandJustEnded) win.itemClicked(cell.index, m) }
                                onDoubleClicked: m => { if (m.button === Qt.LeftButton) win.activate(cell.modelData) }
                                onReleased: { cellGhost.x = 0; cellGhost.y = 0; if (bandMode) win.bandEnd(); bandMode = false }
                            }
                            // 끌기: 다른 폴더 · 다른 앱(크롬 올리기 등)으로 (보이지 않는 대리 항목을 끔)
                            Item {
                                id: cellGhost
                                width: 1; height: 1
                                Drag.active: cellMouse.drag.active
                                Drag.dragType: Drag.Automatic
                                Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
                                Drag.mimeData: ({ "text/uri-list": win.dragUrls(cell.modelData) })
                            }
                            // 폴더 위에 놓기
                            DropArea {
                                id: cellDrop
                                anchors.fill: parent
                                enabled: cell.modelData.dir
                                onDropped: drop => win.dropOn(drop, cell.modelData.path)
                            }
                            Rectangle {
                                anchors { fill: parent; margins: win.unit }
                                radius: win.unit * 3
                                color: "transparent"
                                border.width: 2
                                border.color: Kirigami.Theme.highlightColor
                                visible: cellDrop.containsDrag
                            }
                        }
                    }

                    // 목록 보기
                    ColumnLayout {
                        anchors.fill: parent
                        visible: prefs.viewMode === "list"
                        spacing: 0
                        // 머리줄: 누르면 그 기준으로 정렬 (한 번 더 누르면 반대로)
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: win.unit * 4
                            Layout.rightMargin: win.unit * 4
                            spacing: win.unit * 3
                            Repeater {
                                model: [["name", "이름", 0], ["date", "수정한 날짜", 7], ["size", "크기", 5], ["kind", win.deepMode ? "있는 곳" : "종류", 8]]
                                delegate: QQC2.ToolButton {
                                    required property var modelData
                                    Layout.fillWidth: modelData[2] === 0
                                    Layout.preferredWidth: modelData[2] * Kirigami.Units.gridUnit
                                    text: modelData[1] + (prefs.sortKey === modelData[0] ? (prefs.ascending ? " ↑" : " ↓") : "")
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    onClicked: win.sortBy(modelData[0])
                                }
                            }
                        }
                        ListView {
                            id: list
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: win.listRows
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: false
                            Kirigami.WheelHandler { target: list }
                            QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                            BgArea { view: "list"; width: list.width; height: Math.max(list.height, list.contentHeight) }
                            BandRect { view: "list" }
                            delegate: Rectangle {
                                id: row
                                required property var modelData
                                required property int index
                                readonly property bool header: modelData.header === true
                                readonly property int ei: header ? -1 : (win.grouped ? modelData.i : index)   // shown 안의 번호
                                readonly property bool picked: (win.selRev, win.sel[modelData.path] === true)
                                width: list.width
                                height: header ? win.groupHeaderHeight : win.rowHeight
                                opacity: (win.cutSet, win.cutSet[modelData.path] === true) ? 0.45 : 1
                                color: header ? "transparent"
                                     : picked ? Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.22)
                                     : rowMouse.containsMouse ? win.tint(0.06) : "transparent"
                                Rectangle {
                                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: win.unit * 4 }
                                    anchors.bottomMargin: 0
                                    height: 1
                                    color: win.tint(0.10)
                                    visible: !row.header
                                }
                                // 날짜 묶음 제목
                                QQC2.Label {
                                    visible: row.header
                                    anchors { left: parent.left; bottom: parent.bottom; leftMargin: win.unit * 5; bottomMargin: win.unit }
                                    text: row.modelData.name
                                    font.weight: Font.DemiBold
                                    opacity: 0.75
                                }
                                RowLayout {
                                    visible: !row.header
                                    anchors { fill: parent; leftMargin: win.unit * 5; rightMargin: win.unit * 5 }
                                    spacing: win.unit * 3
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: win.unit * 2.5
                                        Kirigami.Icon {
                                            source: win.listIcon(row.modelData)
                                            fallback: row.modelData.icon || row.modelData.fallback || "text-x-generic"
                                            isMask: !row.modelData.dir
                                            color: Kirigami.Theme.textColor
                                            implicitWidth: Kirigami.Units.iconSizes.smallMedium; implicitHeight: implicitWidth
                                        }
                                        QQC2.Label { id: rowName; Layout.fillWidth: true; text: row.modelData.name; elide: Text.ElideMiddle; opacity: row.modelData.hidden ? 0.6 : 1 }
                                        Rectangle {
                                            visible: !!row.modelData.color
                                            color: row.modelData.color || "transparent"
                                            implicitWidth: Kirigami.Units.gridUnit * 0.55; implicitHeight: implicitWidth; radius: implicitWidth / 2
                                        }
                                    }
                                    QQC2.Label { Layout.preferredWidth: 7 * Kirigami.Units.gridUnit; text: row.modelData.mtimeText; opacity: 0.7 }
                                    QQC2.Label { Layout.preferredWidth: 5 * Kirigami.Units.gridUnit; text: row.modelData.sizeText; opacity: 0.7 }
                                    QQC2.Label { Layout.preferredWidth: 8 * Kirigami.Units.gridUnit; text: row.modelData.kind; opacity: 0.7; elide: Text.ElideRight }
                                }
                                MouseArea {
                                    id: rowMouse
                                    anchors.fill: parent
                                    enabled: !row.header
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                    // 그림 · 이름 글자 위에서 끌면 파일 끌기, 그 오른쪽(빈 부분 · 크기 · 날짜 칸)에서 끌면 상자로 고르기
                                    property bool bandMode: false
                                    drag.target: bandMode ? null : rowGhost
                                    onPressed: m => {
                                        const nameEnd = rowName.mapToItem(rowMouse, Math.min(rowName.width, rowName.contentWidth), 0).x + win.unit * 2
                                        bandMode = m.button === Qt.LeftButton && m.x > nameEnd
                                        if (bandMode) {
                                            content.forceActiveFocus()
                                            win.bandBegin("list", mapToItem(list.contentItem, m.x, m.y), m.modifiers & Qt.ControlModifier)
                                        }
                                    }
                                    onPositionChanged: m => { if (bandMode && (pressedButtons & Qt.LeftButton)) win.bandMove(mapToItem(list.contentItem, m.x, m.y)) }
                                    onClicked: m => { if (!win.bandJustEnded) win.itemClicked(row.ei, m) }
                                    onDoubleClicked: m => { if (m.button === Qt.LeftButton) win.activate(row.modelData) }
                                    onReleased: { rowGhost.x = 0; rowGhost.y = 0; if (bandMode) win.bandEnd(); bandMode = false }
                                }
                                Item {
                                    id: rowGhost
                                    width: 1; height: 1
                                    Drag.active: rowMouse.drag.active
                                    Drag.dragType: Drag.Automatic
                                    Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
                                    Drag.mimeData: ({ "text/uri-list": win.dragUrls(row.modelData) })
                                }
                                DropArea {
                                    id: rowDrop
                                    anchors.fill: parent
                                    enabled: !row.header && row.modelData.dir === true
                                    onDropped: drop => win.dropOn(drop, row.modelData.path)
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    color: "transparent"
                                    border.width: 2
                                    border.color: Kirigami.Theme.highlightColor
                                    visible: rowDrop.containsDrag
                                }
                            }
                        }
                    }
                }
            }

            // --- 상태 줄 ---
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: win.unit * 4
                Layout.rightMargin: win.unit * 4
                Layout.topMargin: win.unit
                Layout.bottomMargin: win.unit * 1.5
                QQC2.Label {
                    Layout.fillWidth: true
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.7
                    elide: Text.ElideRight
                    text: {
                        if (win.busyText !== "") return win.busyText
                        if (win.notice !== "") return win.notice
                        if (!win.inFolder) return ""
                        if (win.searching) return "하위 폴더까지 찾는 중…"
                        const s = (win.selRev, win.selected())
                        if (s.length === 0) return (win.deepMode ? "찾은 항목 " + win.shown.length + "개 (하위 폴더 포함" + (win.shown.length >= 1000 ? ", 처음 1000개만" : "") + ")"
                                                                : "항목 " + win.shown.length + "개") + (prefs.showHidden ? " · 숨긴 파일 보임" : "")
                        let total = 0
                        for (const e of s) total += e.size
                        return s.length + "개 선택" + (total > 0 ? " · " + win.sizeText(total) : "")
                    }
                }
                QQC2.Label {
                    visible: win.inFolder && win.freeText !== ""
                    text: win.freeText
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    opacity: 0.6
                }
            }
        }
    }

    function itemClicked(i, m) {
        content.forceActiveFocus()
        if (m.button === Qt.MiddleButton) {
            if (shown[i].dir) newTab(shown[i].path)
            return
        }
        if (m.button === Qt.RightButton) {
            if (sel[shown[i].path] !== true) selectOnly(i)
            itemMenu.popup()
            return
        }
        clickItem(i, m.modifiers)
    }
    function peekAt(e) { peek.show(shown.indexOf(e)) }
    function folderProps() { propsDialog.show([{ path: tab.path, name: baseName(tab.path), dir: true, size: 0 }]) }
    function openWithDefault(p) { openWith.show(p, true) }
    function paint(color) {
        fs.setColor(selectedPaths(), color)
        refresh()
    }
    function zoom(d) { prefs.iconScale = Math.max(0.75, Math.min(2.0, prefs.iconScale + d)) }
    function copyPaths() {
        const p = selectedPaths()
        fs.copyText(p.length ? p.join("\n") : tab.path)
        say(p.length > 1 ? p.length + "개의 경로를 복사했습니다" : "경로를 복사했습니다")
    }
    function checkPhone() {
        if (Date.now() - phoneChecked < 30000) return
        phone = fs.phoneId()
        phoneChecked = Date.now()
    }
    function sortBy(key) {
        if (prefs.sortKey === key) prefs.ascending = !prefs.ascending
        else { prefs.sortKey = key; prefs.ascending = key === "name" || key === "kind" }
        refresh()
    }
    function sizeText(n) {
        if (n < 1000) return n + "B"
        const u = ["KB", "MB", "GB", "TB"]
        let i = -1
        do { n /= 1024; i++ } while (n >= 1000 && i < u.length - 1)
        return (n >= 100 ? n.toFixed(0) : n.toFixed(1)) + u[i]
    }

    // ---------- 내 컴퓨터 칸 ----------

    // ---------- 메뉴 ----------
    QQC2.Menu {
        id: itemMenu
        onAboutToShow: win.checkPhone()
        readonly property var items: (win.selRev, win.selected())
        readonly property bool one: items.length === 1
        readonly property var archives: items.filter(e => e.archive)
        QQC2.MenuItem { text: "열기"; icon.name: "document-open"; onTriggered: { for (const e of itemMenu.items) win.activate(e) } }
        QQC2.MenuItem { text: "다른 앱으로 열기…"; icon.name: "document-open-with"; visible: itemMenu.one && !itemMenu.items[0].dir; height: visible ? implicitHeight : 0
            onTriggered: openWith.show(itemMenu.items[0].path) }
        QQC2.MenuItem { text: "미리보기 (Space)"; icon.name: "view-preview"; visible: itemMenu.one && !itemMenu.items[0].dir; height: visible ? implicitHeight : 0
            onTriggered: peek.show(win.shown.indexOf(itemMenu.items[0])) }
        QQC2.MenuItem { text: "새 탭에서 열기"; icon.name: "tab-new"; visible: itemMenu.one && itemMenu.items[0].dir; height: visible ? implicitHeight : 0
            onTriggered: win.newTab(itemMenu.items[0].path) }
        QQC2.MenuSeparator {}
        QQC2.MenuItem { text: "잘라내기"; icon.name: "edit-cut"; onTriggered: win.copySel(true) }
        QQC2.MenuItem { text: "복사"; icon.name: "edit-copy"; onTriggered: win.copySel(false) }
        QQC2.MenuItem { text: "여기에 붙여넣기"; icon.name: "edit-paste"; visible: itemMenu.one && itemMenu.items[0].dir; height: visible ? implicitHeight : 0
            onTriggered: win.paste(itemMenu.items[0].path) }
        QQC2.MenuItem { text: "있는 폴더 열기"; icon.name: "folder-open"; visible: win.deepMode && itemMenu.one; height: visible ? implicitHeight : 0
            onTriggered: { win.pendingSelect = itemMenu.items[0].path; win.go(win.fs.parentOf(itemMenu.items[0].path)) } }
        QQC2.MenuItem { text: "여기에 풀기"; icon.name: "archive-extract"; visible: itemMenu.archives.length > 0; height: visible ? implicitHeight : 0
            onTriggered: { for (const e of itemMenu.archives) win.extractOne(e.path, "") } }
        QQC2.MenuItem { text: "압축 파일 안 보기 (Ark)"; icon.name: "ark"; visible: itemMenu.one && itemMenu.archives.length === 1; height: visible ? implicitHeight : 0
            onTriggered: win.fs.openArchiveApp(itemMenu.items[0].path) }
        QQC2.MenuItem { text: "압축하기 (zip)"; icon.name: "archive-insert"
            onTriggered: { win.busyText = "압축하는 중…"; win.fs.compress(itemMenu.items.map(e => e.path), win.fs.parentOf(itemMenu.items[0].path)) } }
        QQC2.MenuSeparator {}
        QQC2.MenuItem { text: itemMenu.one ? "이름 바꾸기" : "이름 한꺼번에 바꾸기…"; icon.name: "edit-rename"
            onTriggered: itemMenu.one ? win.askName("rename", itemMenu.items[0].path, itemMenu.items[0].name) : bulkDialog.show(itemMenu.items) }
        QQC2.MenuItem { text: "경로 복사 (Ctrl+Shift+C)"; icon.name: "edit-copy-path"; onTriggered: win.copyPaths() }
        QQC2.MenuItem { text: "휴대폰으로 보내기"; icon.name: "smartphone"; visible: win.phone !== "" && itemMenu.items.every(e => !e.dir); height: visible ? implicitHeight : 0
            onTriggered: win.fs.sendToPhone(win.phone, itemMenu.items.map(e => e.path)) }
        QQC2.Menu {
            title: "폴더 색"
            enabled: itemMenu.items.length > 0 && itemMenu.items.every(e => e.dir)
            QQC2.MenuItem { text: "빨강"; icon.color: "#E5484D"; icon.name: "color-management"; onTriggered: win.paint("#E5484D") }
            QQC2.MenuItem { text: "주황"; icon.color: "#F08C2E"; icon.name: "color-management"; onTriggered: win.paint("#F08C2E") }
            QQC2.MenuItem { text: "노랑"; icon.color: "#E8B930"; icon.name: "color-management"; onTriggered: win.paint("#E8B930") }
            QQC2.MenuItem { text: "초록"; icon.color: "#30A46C"; icon.name: "color-management"; onTriggered: win.paint("#30A46C") }
            QQC2.MenuItem { text: "파랑"; icon.color: "#3E7BEF"; icon.name: "color-management"; onTriggered: win.paint("#3E7BEF") }
            QQC2.MenuItem { text: "보라"; icon.color: "#8E5BD8"; icon.name: "color-management"; onTriggered: win.paint("#8E5BD8") }
            QQC2.MenuItem { text: "색 없애기"; onTriggered: win.paint("") }
        }
        QQC2.MenuItem { text: "즐겨찾기에 넣기"; icon.name: "starred-symbolic"; visible: itemMenu.one && itemMenu.items[0].dir; height: visible ? implicitHeight : 0
            onTriggered: { win.fs.addFavorite(itemMenu.items[0].path); win.info = win.fs.computerInfo(); win.say("즐겨찾기에 넣었습니다") } }
        QQC2.MenuSeparator {}
        QQC2.MenuItem { text: "휴지통으로"; icon.name: "user-trash"; onTriggered: win.trashSel() }
        QQC2.MenuItem { text: "속성 (Alt+Enter)"; icon.name: "document-properties"; onTriggered: propsDialog.show(itemMenu.items) }
    }
    QQC2.Menu {
        id: bgMenu
        QQC2.MenuItem { text: "새 폴더"; icon.name: "folder-new"; onTriggered: win.askName("mkdir", win.tab.path, "새 폴더") }
        QQC2.MenuItem { text: "새 텍스트 문서"; icon.name: "text-plain"; onTriggered: win.newTextFile() }
        QQC2.MenuItem { text: "되돌리기 (Ctrl+Z)"; icon.name: "edit-undo"; enabled: win.undoStack.length > 0; onTriggered: win.undo() }
        QQC2.MenuItem { text: "붙여넣기"; icon.name: "edit-paste"; onTriggered: win.paste(win.tab.path) }
        QQC2.MenuSeparator {}
        QQC2.MenuItem { text: "즐겨찾기에 넣기"; icon.name: "starred-symbolic"
            onTriggered: { win.fs.addFavorite(win.tab.path); win.info = win.fs.computerInfo(); win.say("즐겨찾기에 넣었습니다") } }
        QQC2.MenuItem { text: "이 폴더 속성"; icon.name: "document-properties"; onTriggered: win.folderProps() }
        QQC2.MenuItem { text: "이 폴더 경로 복사"; icon.name: "edit-copy-path"; onTriggered: { win.fs.copyText(win.tab.path); win.say("경로를 복사했습니다") } }
        QQC2.MenuItem { text: "터미널 열기"; icon.name: "utilities-terminal"; onTriggered: win.fs.openTerminal(win.tab.path) }
        QQC2.MenuItem { text: "Dolphin에서 열기 (고급)"; icon.name: "system-file-manager"; onTriggered: win.fs.openInDolphin(win.tab.path) }
        QQC2.MenuSeparator {}
        QQC2.MenuItem { text: "숨긴 파일 보기 (Ctrl+H)"; checkable: true; checked: prefs.showHidden
            onTriggered: { prefs.showHidden = !prefs.showHidden; win.refresh() } }
    }
    QQC2.Menu {
        id: sortMenu
        QQC2.MenuItem { text: "이름"; checkable: true; checked: prefs.sortKey === "name"; onTriggered: { prefs.sortKey = "name"; win.refresh() } }
        QQC2.MenuItem { text: "수정한 날짜"; checkable: true; checked: prefs.sortKey === "date"; onTriggered: { prefs.sortKey = "date"; win.refresh() } }
        QQC2.MenuItem { text: "크기"; checkable: true; checked: prefs.sortKey === "size"; onTriggered: { prefs.sortKey = "size"; win.refresh() } }
        QQC2.MenuItem { text: "종류"; checkable: true; checked: prefs.sortKey === "kind"; onTriggered: { prefs.sortKey = "kind"; win.refresh() } }
        QQC2.MenuSeparator {}
        QQC2.MenuItem { text: "거꾸로"; checkable: true; checked: !prefs.ascending; onTriggered: { prefs.ascending = !prefs.ascending; win.refresh() } }
        QQC2.MenuSeparator {}
        QQC2.MenuItem {
            text: "날짜별로 묶기 (오늘 · 어제 · 이번 주…)"
            checkable: true
            checked: win.grouped
            onTriggered: {
                prefs.grouping = !win.grouped
                if (prefs.grouping) { prefs.sortKey = "date"; prefs.ascending = false; prefs.viewMode = "list" }
                win.refresh()
            }
        }
    }
    QQC2.Menu {
        id: favMenu
        property string path
        QQC2.MenuItem { text: "새 탭에서 열기"; icon.name: "tab-new"; onTriggered: win.newTab(favMenu.path) }
        QQC2.MenuItem { text: "즐겨찾기에서 빼기 (폴더는 그대로)"; icon.name: "list-remove"
            onTriggered: { win.fs.removeFavorite(favMenu.path); win.info = win.fs.computerInfo() } }
    }

    // ---------- 대화 상자 ----------
    QQC2.Dialog {
        id: nameDialog
        property string mode: "mkdir"      // mkdir · rename
        property string target: ""
        property string error: ""
        anchors.centerIn: parent
        modal: true
        title: mode === "mkdir" ? "새 폴더" : "이름 바꾸기"
        standardButtons: QQC2.Dialog.Ok | QQC2.Dialog.Cancel
        width: Kirigami.Units.gridUnit * 20
        contentHeight: nameCol.implicitHeight
        ColumnLayout {
            id: nameCol
            anchors.fill: parent
            QQC2.TextField { id: nameField; Layout.fillWidth: true; onAccepted: nameDialog.accept() }
            QQC2.Label { visible: nameDialog.error !== ""; text: nameDialog.error; color: Kirigami.Theme.negativeTextColor }
        }
        onAccepted: {
            const err = mode === "mkdir" ? win.fs.makeDir(target, nameField.text) : win.fs.rename(target, nameField.text)
            if (err !== "") { error = err; open(); nameField.forceActiveFocus(); return }
            const made = (mode === "mkdir" ? target : win.fs.parentOf(target)) + "/" + nameField.text.trim()
            if (mode === "mkdir") win.remember({ type: "created", paths: [made] })
            else if (made !== target) win.remember({ type: "rename", from: target, to: made })
            win.pendingSelect = made
            win.refresh()
            content.forceActiveFocus()
        }
        onRejected: content.forceActiveFocus()
    }
    QQC2.Dialog {
        id: pwDialog
        property string archive: ""
        property bool wrong: false
        anchors.centerIn: parent
        modal: true
        title: "암호가 걸린 압축 파일"
        standardButtons: QQC2.Dialog.Ok | QQC2.Dialog.Cancel
        width: Kirigami.Units.gridUnit * 20
        contentHeight: pwCol.implicitHeight
        ColumnLayout {
            id: pwCol
            anchors.fill: parent
            QQC2.Label { Layout.fillWidth: true; text: win.baseName(pwDialog.archive); elide: Text.ElideMiddle; font.weight: Font.Medium }
            QQC2.Label { visible: pwDialog.wrong; text: "암호가 틀렸습니다. 다시 입력하세요."; color: Kirigami.Theme.negativeTextColor }
            Kirigami.PasswordField { id: pwField; Layout.fillWidth: true; onAccepted: pwDialog.accept() }
        }
        onAccepted: { win.extractOne(archive, pwField.text); pwField.text = ""; content.forceActiveFocus() }
        onRejected: { pwField.text = ""; content.forceActiveFocus() }
    }
    // 속성 창 (KDE 창 대신 탐색기 모양으로)
    Properties { id: propsDialog; app: win }
    // 여러 개 이름 한꺼번에 바꾸기
    BulkRename { id: bulkDialog; app: win }
    // 스페이스 미리보기 (맥의 훑어보기처럼): 사진 · 글 · 그 밖은 큰 그림과 정보. ← → 로 넘기기
    QuickLook { id: peek; app: win }
    // 다른 앱으로 열기
    OpenWith { id: openWith; app: win }

    // 새 디스크 준비 확인: 지운다는 것을 분명히 알리고, 관리자 암호 창이 한 번 더 확인
    function askPrepare(d) { prepareDialog.drive = d; prepareDialog.open() }
    QQC2.Dialog {
        id: prepareDialog
        property var drive: ({})
        anchors.centerIn: parent
        modal: true
        title: "디스크 사용 준비"
        width: Math.min(win.width - Kirigami.Units.gridUnit * 2, Kirigami.Units.gridUnit * 24)
        standardButtons: QQC2.Dialog.Ok | QQC2.Dialog.Cancel
        QQC2.Label {
            width: parent.width
            wrapMode: Text.Wrap
            text: (prepareDialog.drive.title || "") + " (" + win.sizeText(prepareDialog.drive.size || 0) + ")를 '자료' 드라이브로 준비합니다.\n\n"
                + "• 이 디스크의 내용은 모두 지워지고 되돌릴 수 없습니다.\n"
                + "• 켤 때마다 자동으로 연결되고, 내 계정에서 바로 쓸 수 있습니다.\n\n"
                + "확인을 누르면 관리자 암호를 묻습니다."
        }
        onAccepted: { win.say("준비하는 중…"); win.fs.prepareDisk(prepareDialog.drive.device) }
    }

    QQC2.Dialog {
        id: confirmDialog
        anchors.centerIn: parent
        modal: true
        title: "휴지통 비우기"
        standardButtons: QQC2.Dialog.Yes | QQC2.Dialog.No
        QQC2.Label { text: "휴지통의 " + win.trashItems.length + "개 항목을 영구히 지웁니다.\n되돌릴 수 없습니다." }
        onAccepted: { win.fs.emptyTrash(); win.clearSel(); win.refresh(); win.say("휴지통을 비웠습니다") }
    }
}
