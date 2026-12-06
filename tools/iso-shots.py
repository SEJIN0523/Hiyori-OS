#!/usr/bin/env python3
"""설치 ISO를 QEMU로 부팅해 설치 화면을 시간 순서대로 PNG로 저장합니다.

사용: iso-shots.py <QMP 소켓> <출력 폴더>
부트 메뉴에서 Enter를 눌러 바로 설치 프로그램을 띄우고, 30초마다 6분 동안 찍습니다.
"""
import json
import os
import socket
import sys
import time

sock_path, outdir = sys.argv[1], os.path.abspath(sys.argv[2])
os.makedirs(outdir, exist_ok=True)
sock = socket.socket(socket.AF_UNIX)
sock.connect(sock_path)
stream = sock.makefile("rw")


def cmd(name, **args):
    stream.write(json.dumps({"execute": name, "arguments": args}) + "\n")
    stream.flush()
    while True:
        reply = json.loads(stream.readline())
        if "return" in reply or "error" in reply:
            return reply


json.loads(stream.readline())
cmd("qmp_capabilities")
START = time.time()


def shot(name):
    reply = cmd("screendump", filename=os.path.join(outdir, name + ".png"), format="png")
    print(f"[{time.time() - START:5.0f}s] {name}: {'ok' if 'return' in reply else reply}", flush=True)


time.sleep(12)
shot("00-bootmenu")
cmd("send-key", keys=[{"type": "qcode", "data": "ret"}])
for t in range(30, 391, 30):
    time.sleep(max(0, START + t - time.time()))
    shot(f"{t:03d}s")
