#!/usr/bin/env python3
"""QEMU 가상머신을 QMP로 조작하면서 단계별 화면을 PNG로 저장합니다.

사용: vm-shots.py <QMP 소켓> <출력 폴더> <로그인 암호>

부팅 화면 → 로그인 화면 → 바탕화면 → 시작 메뉴 → 파일 탐색기 → 터미널에서 점검 도구 →
다른 테마로 전환 순서로 찍습니다. 화면 내용을 읽지 않고 정해진 시간만 기다리므로,
가상머신이 느리면 한 단계 앞의 화면이 찍힐 수 있습니다.
"""
import json
import os
import socket
import sys
import time

sock_path, outdir, password = sys.argv[1], os.path.abspath(sys.argv[2]), sys.argv[3]
os.makedirs(outdir, exist_ok=True)

sock = socket.socket(socket.AF_UNIX)
sock.connect(sock_path)
stream = sock.makefile("rw")


def cmd(name, **args):
    stream.write(json.dumps({"execute": name, "arguments": args}) + "\n")
    stream.flush()
    while True:
        reply = json.loads(stream.readline())
        if "return" in reply or "error" in reply:  # 이벤트 메시지는 건너뜀
            return reply


json.loads(stream.readline())  # 접속 인사
cmd("qmp_capabilities")
START = time.time()


def shot(name):
    reply = cmd("screendump", filename=os.path.join(outdir, name + ".png"), format="png")
    print(f"[{time.time() - START:5.0f}s] {name}: {'ok' if 'return' in reply else reply}", flush=True)


def keys(*combo):
    cmd("send-key", keys=[{"type": "qcode", "data": k} for k in combo], **{"hold-time": 120})
    time.sleep(0.3)


def click(x, y):
    """화면 좌표(1920x1080)를 왼쪽 버튼으로 한 번 누름 (usb-tablet 절대 좌표 0~32767)"""
    ax = [{"type": "abs", "data": {"axis": "x", "value": int(x * 32767 / 1920)}},
          {"type": "abs", "data": {"axis": "y", "value": int(y * 32767 / 1080)}}]
    cmd("input-send-event", events=ax)
    time.sleep(0.2)
    cmd("input-send-event", events=[{"type": "btn", "data": {"down": True, "button": "left"}}])
    time.sleep(0.1)
    cmd("input-send-event", events=[{"type": "btn", "data": {"down": False, "button": "left"}}])
    time.sleep(0.5)


def drag(x1, y1, x2, y2, steps=12):
    """왼쪽 단추로 (x1,y1)에서 (x2,y2)까지 끌기 (상자 고르기 시험용)"""
    def at(x, y):
        return [{"type": "abs", "data": {"axis": "x", "value": int(x * 32767 / 1920)}},
                {"type": "abs", "data": {"axis": "y", "value": int(y * 32767 / 1080)}}]
    cmd("input-send-event", events=at(x1, y1))
    time.sleep(0.2)
    cmd("input-send-event", events=[{"type": "btn", "data": {"down": True, "button": "left"}}])
    for i in range(1, steps + 1):
        time.sleep(0.05)
        cmd("input-send-event", events=at(x1 + (x2 - x1) * i / steps, y1 + (y2 - y1) * i / steps))
    time.sleep(0.3)
    shot("76d-files-band-drag")     # 끄는 중 (상자가 보여야 함)
    cmd("input-send-event", events=[{"type": "btn", "data": {"down": False, "button": "left"}}])
    time.sleep(0.5)


QCODES = {"-": ["minus"], ".": ["dot"], " ": ["spc"], "/": ["slash"], "_": ["shift", "minus"], ";": ["semicolon"],
          ":": ["shift", "semicolon"], "'": ["apostrophe"], '"': ["shift", "apostrophe"], "[": ["bracket_left"],
          "]": ["bracket_right"], "(": ["shift", "9"], ")": ["shift", "0"], "&": ["shift", "7"], "{": ["shift", "bracket_left"], "}": ["shift", "bracket_right"],
          ">": ["shift", "dot"], ",": ["comma"], "$": ["shift", "4"],
          "|": ["shift", "backslash"], "\\": ["backslash"], "<": ["shift", "comma"], "%": ["shift", "5"], "=": ["equal"], "^": ["shift", "6"]}


def type_text(text):
    for ch in text:
        keys(*QCODES.get(ch, ["shift", ch.lower()] if ch.isupper() else [ch]))


def wait_until(seconds_from_start):
    time.sleep(max(0, START + seconds_from_start - time.time()))


# 1. 부팅 화면: 처음 1분 동안 5초마다
for i in range(12):
    time.sleep(5)
    shot(f"01-boot-{(i + 1) * 5:02d}s")

# 2. 로그인 화면
wait_until(150)
shot("10-login")
type_text(password)
keys("ret")

# 3. 바탕화면 (첫 로그인이라 기본 앱 설치 알림이 뜰 수 있음)
time.sleep(20)
shot("15-after-login")
time.sleep(70)
shot("20-desktop")
time.sleep(30)
shot("21-desktop-later")

# 4. 시작 메뉴
keys("meta_l")
time.sleep(6)
shot("30-start-menu")
keys("esc")
time.sleep(2)

# 5. 파일 탐색기 (Win+E)
keys("meta_l", "e")
time.sleep(20)
shot("40-files")

# 6. 터미널(Ctrl+Alt+T)에서 점검 도구 실행
keys("ctrl", "alt", "t")
time.sleep(15)
type_text("cat /proc/cmdline")
keys("ret")
type_text("hiyori-check")
keys("ret")
time.sleep(8)
shot("50-terminal-check")

# 7. 테마 전환 도구로 벚꽃(어둡게), 말차(밝게)
type_text("hiyori-theme sakura dark")
keys("ret")
time.sleep(25)
shot("60-theme-sakura-dark")
type_text("hiyori-theme matcha light")
keys("ret")
time.sleep(25)
shot("61-theme-matcha-light")

# 8. 다시 기본 테마: 맑은 날(밝게). 기본 앱 설치가 끝났을 시점의 독을 확인
type_text("hiyori-theme sky light")
keys("ret")
wait_until(150 + 480)
shot("70-final")

# 8-0. 트레이 정리 점검: 표시 파일, 사용자 기록, 독 설정의 시스템 트레이 부분
type_text("ls .local/state/hiyori")
keys("ret")
type_text("cat .local/state/hiyori/tray.log")
keys("ret")
type_text("ls .config/MangoHud .local/state/hiyori/game-overlay.log")
keys("ret")
type_text("cat .local/state/hiyori/game-overlay.log")
keys("ret")
time.sleep(6)
shot("71-tray-debug")

# 8-1. Hiyori 관리 패널을 창으로 띄워 확인
# (Alt+F4로 닫지 않음: 클릭이 빗나가 바탕화면에 초점이 가면 Alt+F4가 "끄기" 창을 띄우고,
#  다음에 치는 글이 그 창에 들어가 로그아웃되어 가상 PC가 꺼짐. timeout으로 저절로 닫히게 하고 초점은 터미널로 돌아옴)
type_text("timeout 100 plasmawindowed org.hiyori.control")
keys("ret")
time.sleep(20)
shot("72-control")
time.sleep(60)
shot("73-control-graph")   # 고리 아래 작은 그래프가 쌓였는지
# 탭 막대(관리 · 자원 · 시스템, 데스크톱이라 배터리 탭 없음). 창 높이가 화면에 맞춰져 탭 막대는 y≈392
click(959, 392)
time.sleep(6)
shot("74-control-res")
click(1118, 392)
time.sleep(3)
shot("74b-control-sys")
time.sleep(15)              # 패널 창이 timeout으로 닫힐 때까지

# 8-1a. 자원 위젯: 원형 · 그래프 · 한 줄 (설정 파일을 바꿔 가며 15초씩 띄움) + 기록
type_text("timeout 15 hiyori-monitor")
keys("ret")
time.sleep(12)
shot("77-monitor-rings")
time.sleep(5)
type_text("mkdir -p .config/hiyori; echo '{\"view\": \"graphs\"}' > .config/hiyori/monitor.json; timeout 15 hiyori-monitor")
keys("ret")
time.sleep(12)
shot("77b-monitor-graphs")
time.sleep(5)
type_text("echo '{\"view\": \"line\", \"opacity\": 0.7}' > .config/hiyori/monitor.json; timeout 12 hiyori-monitor; cat .local/state/hiyori/monitor.log")
keys("ret")
time.sleep(9)
shot("77c-monitor-line")
time.sleep(5)
shot("77d-monitor-log")

# 8-1b0. Hiyori 메모장: 한글 CP949 파일을 열어 인코딩 자동 인식 확인 (상태 줄에 CP949) + 메모 위젯
type_text("iconv -c -f utf-8 -t cp949 /usr/share/hiyori/notes/qml/Note.qml -o k.txt; timeout 14 hiyori-notepad k.txt")
keys("ret")
time.sleep(11)
shot("78-notepad-cp949")
time.sleep(5)
type_text("timeout 14 hiyori-notes; cat .local/state/hiyori/notes.log; ls -R $(xdg-user-dir DOCUMENTS)")
keys("ret")
time.sleep(11)
shot("78b-notes")
time.sleep(5)
shot("78c-notes-log")

# 8-1b1. 메모리: 히요리 앱 4개를 한꺼번에 띄워 20초 뒤 실제 사용량(PSS)을 파일로 적고,
# 앱이 저절로 닫힌 뒤 터미널에 보여 줌. 비교용으로 plasmashell · kwin · power-ui도 같이
type_text("for a in files notes monitor notepad; do (timeout 35 hiyori-$a >/dev/null 2>&1 &); done; sleep 22; "
          "for p in $(pgrep -f 'hiyori/(files|notes|monitor|notepad)/main.py|power-ui|plasmashell|kwin_wayland'); do "
          "awk -v n=\"$(tr '\\0' ' ' </proc/$p/cmdline | cut -c1-60)\" '/^Pss:/{printf \"%5d MB  %s\\n\",$2/1024,n}' /proc/$p/smaps_rollup; "
          "done > mem.txt; free -m >> mem.txt; sleep 16; clear; cat mem.txt")
keys("ret")
time.sleep(45)
shot("78d-memory")

# 8-1b. Hiyori 탐색기: 첫 화면(내 컴퓨터), 사진이 있는 폴더(격자 미리보기), 목록 보기, 기록
# (timeout으로 실행: 화면이 안 떠도 터미널이 닫히지 않게 Alt+F4 대신 15초 뒤 저절로 끝남)
type_text("timeout 15 hiyori-files")
keys("ret")
time.sleep(12)
shot("76-files-home")
time.sleep(5)
type_text("timeout 25 hiyori-files /usr/share/wallpapers/Next/contents/images")
keys("ret")
time.sleep(12)
shot("76c-files-grid")
# 상자로 고르기: 탐색기 창 안 사진 줄의 오른쪽 빈 곳에서 왼쪽 아래로 끌어 사진 3장을 모두 고름 (창은 화면 왼쪽 절반)
drag(740, 470, 150, 560)
shot("76d-files-band")
# 정보 칸(Ctrl+I) + 키보드로 첫 항목 고르기 -> 사진 해상도 등
keys("ctrl", "i")
time.sleep(1)
keys("right")
time.sleep(3)
shot("76g-files-info")
keys("ctrl", "i")
time.sleep(1)
# 속성 창 (Alt+Enter): KDE 창 대신 Hiyori 모양
keys("alt", "ret")
time.sleep(3)
shot("76h-files-props")
keys("esc")
time.sleep(1)
keys("f2")
time.sleep(2)
shot("76i-files-rename")
keys("esc")
time.sleep(6)
# "폴더에서 보기"(크롬 등이 쓰는 FileManager1): 탐색기가 꺼진 상태에서 D-Bus로 깨워 archive.py를 골라 둔 채 열고,
# 스페이스로 미리보기(글 파일). 25초 뒤 탐색기를 끝냄
# (Dolphin이 떠 있으면 Dolphin이 이 이름을 먼저 차지하므로 먼저 끔)
type_text("pkill dolphin; (sleep 25; pkill -f files/main.py) & gdbus call --session --dest org.freedesktop.FileManager1 --object-path /org/freedesktop/FileManager1 --method org.freedesktop.FileManager1.ShowItems \"['file:///usr/share/hiyori/files/archive.py']\" \"\"")
keys("ret")
time.sleep(12)
shot("76e-files-show-items")
keys("spc")
time.sleep(3)
shot("76f-files-peek")
keys("esc")
time.sleep(14)
# 압축 풀기 (창 없이): 시스템의 .gz 하나를 가져와 풀어 봄 -> ls.1 이 생겨야 함
type_text("cp /usr/share/man/man1/ls.1.gz . ; hiyori-files --extract ls.1.gz ; ls -l ls.1")
keys("ret")
time.sleep(4)
type_text("cat .local/state/hiyori/files.log .local/state/hiyori/dock.log")
keys("ret")
time.sleep(2)
shot("76b-files-log")

# 8-2a. 코카게(밝게): 형제 OS 코카게의 색 · 나뭇잎 그늘 배경
type_text("hiyori-theme kokage light")
keys("ret")
time.sleep(25)
shot("74b-theme-kokage-light")

# 8-2. 코카게(어둡게)로 바꾼 뒤 다시 시작: 로그인 화면 배경이 따라 바뀌는지 확인
type_text("hiyori-theme kokage dark")
keys("ret")
time.sleep(25)
shot("75-theme-kokage-dark")

# 8-2b. 위쪽 막대 배치(코카게 첫 시안 모양, 독 없음): 글자 탭 · 시작 메뉴 · 네트워크 · 소리 · 관리 · 개요 → 다시 독
# 위쪽 막대 오른쪽 끝 좌표(1920x1080, 100%): 시계 ~1755~1920, 관리 ~1741, 소리 ~1713, 네트워크 ~1685 (가상 PC는 배터리 없음)
type_text("hiyori-layout topbar")
keys("ret")
time.sleep(15)
shot("79-topbar")
# 창 두 개를 더 열어 글자 탭 확인 (40초 뒤 저절로 닫혀 초점이 터미널로 돌아옴)
type_text("timeout 45 hiyori-notepad & timeout 45 hiyori-files &")
keys("ret")
time.sleep(12)
shot("79a-topbar-tabs")
click(233, 12)                       # "Hiyori 메모장" 글자 탭 → 메모장을 앞으로 (창 머리 확인)
time.sleep(3)
shot("79a2-notepad")
keys("meta_l")                       # 시작 메뉴 (Meta 키)
time.sleep(4)
shot("79b-launcher")
type_text("note")
time.sleep(2)
shot("79c-launcher-search")
keys("esc")
time.sleep(2)
click(1685, 13)                      # 네트워크
time.sleep(4)
shot("79d-net")
keys("esc")
time.sleep(1)
click(1713, 13)                      # 소리
time.sleep(4)
shot("79e-sound")
keys("esc")
time.sleep(1)
click(1741, 13)                      # Hiyori 관리
time.sleep(4)
shot("79f-control")
keys("esc")
time.sleep(1)
keys("meta_l", "w")                  # 개요 (열린 창 펼쳐 보기)
time.sleep(4)
shot("79g-overview")
keys("esc")
time.sleep(25)                       # 메모장 · 탐색기가 닫히고 초점이 터미널로
type_text("xdg-mime query default x-scheme-handler/https; journalctl --user -b --no-pager -o cat | grep -iE 'qml|plasmoids/org.hiyori' | grep -iE 'error|warn|fail|unavailable|not' | tail -n 22")
keys("ret")
time.sleep(5)
shot("79h-browser-qmlerrors")
# Firefox 확장(잡아 끌기 스크롤)이 켜져 들어갔는지: 머리 없는 Firefox를 한 번 띄운 뒤 프로필의 확장 목록 확인
type_text("clear; timeout 40 firefox --headless about:blank >/dev/null 2>&1; "
          "f=$(find $HOME/.mozilla $HOME/.config/mozilla -name extensions.json 2>/dev/null | head -1); echo \"$f\"; "
          "python3 -c \"import json,sys; [print(a['id'], 'active=', a['active'], 'scope=', a['location'], 'signed=', a.get('signedState')) "
          "for a in json.load(open(sys.argv[1]))['addons'] if 'hiyori' in a['id']]\" \"$f\"")
keys("ret")
time.sleep(48)
shot("79h3-firefox-ext")
type_text("hiyori-layout deskclock on")
keys("ret")
time.sleep(8)
shot("79h2-deskclock")
type_text("hiyori-layout deskclock off")
keys("ret")
time.sleep(4)
type_text("hiyori-layout bottomdock on")     # 아래 독 (창 피하기) — 터미널 창이 가운데라 독은 보여야 함
keys("ret")
time.sleep(8)
shot("79h4-bottomdock")
type_text("hiyori-layout bottomdock off")
keys("ret")
time.sleep(4)
type_text("hiyori-layout dock")
keys("ret")
time.sleep(15)
shot("79i-dock-back")

# 8-3. Alt+F4를 바탕화면에서 누르면 종료 창이 뜨는지 (바탕화면 보기 → Alt+F4 → 취소 → 다시 터미널로)
keys("meta_l", "d")
time.sleep(3)
keys("alt", "f4")
time.sleep(5)
shot("77-altf4-desktop")
keys("esc")
time.sleep(2)
keys("meta_l", "d")
time.sleep(3)

# 9. 다시 시작해서 부팅 화면과 로그인 화면 확인
type_text("systemctl reboot")
keys("ret")
for i in range(18):
    time.sleep(4)
    shot(f"80-reboot-{(i + 1) * 4:02d}s")
time.sleep(60)
shot("90-login-after-reboot")

cmd("quit")
