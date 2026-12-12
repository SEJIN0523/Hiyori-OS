#!/usr/bin/python3 -I
"""A1502 BCM43602 scan diagnostics. Run locally: sudo python3 -I wifi.py
No connection changes, uploads, firmware writes or global trace settings.
"""
import os
import re
import signal
import subprocess
import time
from pathlib import Path
from contextlib import contextmanager, suppress

os.environ.update(PATH="/usr/sbin:/usr/bin:/sbin:/bin", LC_ALL="C")
PCI = Path("/sys/bus/pci/devices")
TRACE = Path("/sys/kernel/tracing")
FUNCS = ["brcmf_run_escan", "brcmf_cfg80211_escan_handler",
         "brcmf_inform_single_bss", "cfg80211_inform_bss_data",
         "brcmf_notify_escan_complete", "brcmf_escan_timeout"]


def run(*args):
    try:
        p = subprocess.run(args, text=True, errors="replace", capture_output=True, timeout=24)
        if p.returncode:
            err = re.search(r"\(-\d+\)", p.stderr)
            return "", err.group() if err else "exit=%d" % p.returncode
        return p.stdout, ""
    except subprocess.TimeoutExpired:
        return "", "timeout"
    except OSError as exc:
        return "", "errno=%s" % exc.errno


@contextmanager
def counters():
    # Use only a new private instance. Skip tracing under lockdown or
    # when this kernel lacks the required hooks. Never trace all functions.
    d = TRACE / "instances" / ("hiyori-wifi-%d" % os.getpid())
    created = False
    enabled = False
    try:
        try:
            with (TRACE / "available_filter_functions").open() as src:
                found = {line.split()[0] for line in src if line.strip() and
                         line.split()[0] in FUNCS}
            if found == set(FUNCS):
                d.mkdir()
                created = True
                (d / "tracing_on").write_text("0\n")
                (d / "set_ftrace_filter").write_text("\n".join(FUNCS) + "\n")
                actual = {line.split()[0] for line in
                          (d / "set_ftrace_filter").read_text().splitlines() if line.strip()}
                if actual == found:
                    (d / "current_tracer").write_text("function\n")
                    enabled = True
        except OSError:
            pass
        yield d if enabled else None
    finally:
        if created:
            with suppress(OSError):
                (d / "tracing_on").write_text("0\n")
            with suppress(OSError):
                (d / "current_tracer").write_text("nop\n")
            try:
                d.rmdir()
            except OSError:
                print("Temporary trace instance cleanup failed:", d)


def scan(dev, label, options, trace):
    if trace:
        try:
            (trace / "trace").write_text("\n")
            (trace / "tracing_on").write_text("1\n")
        except OSError:
            trace = None
    start = time.monotonic()
    output, err = run("iw", "dev", dev, "scan", *options)
    elapsed = time.monotonic() - start
    counts = "-"
    if trace:
        with suppress(OSError):
            (trace / "tracing_on").write_text("0\n")
            data = (trace / "trace").read_text(errors="replace")
            counts = "/".join(str(len(re.findall(r": " + name + r"\b", data))) for name in FUNCS)
    freqs = [int(f) for f in re.findall(r"^\s*freq:\s*(\d+)", output, re.M)]
    if not err and len(freqs) != len(re.findall(r"^BSS ", output, re.M)):
        err = "frequency parse"
    if not err and "scan aborted" in output.lower():
        err = "aborted"
    result = "ERR " + err if err else "BSS=%d/%d" % (
        sum(2400 <= f < 2500 for f in freqs), sum(4900 <= f < 5900 for f in freqs))
    print("%-14s %-15s %4.1fs  %s" % (label, result, elapsed, counts), flush=True)
    return err


def main():
    if os.geteuid():
        raise SystemExit("Run with sudo python3 -I wifi.py")
    print("Kernel", os.uname().release)
    cards = [p for p in PCI.iterdir() if (p / "vendor").read_text().strip() == "0x14e4"
             and (p / "device").read_text().strip() == "0x43ba"]
    if len(cards) != 1:
        raise SystemExit("BCM43602 14e4:43ba count: %d" % len(cards))
    card = cards[0]
    driver = (card / "driver").resolve().name
    print("BCM43602", driver)
    if driver != "brcmfmac":
        raise SystemExit("Expected brcmfmac")
    net = [p for p in (card / "net").glob("*") if (p / "phy80211").exists()]
    if len(net) != 1:
        raise SystemExit("Wireless interfaces: %d" % len(net))
    dev = net[0].name
    phy = (net[0] / "phy80211").resolve().name
    info, err = run("iw", "phy", phy, "info")
    if err:
        raise SystemExit("iw phy: " + err)
    channels = {int(f): flags for f, flags in
                re.findall(r"^\s*\* (\d+) MHz \[\d+\](.*)$", info, re.M)}
    print(dev, phy, "MHz / channel flags")
    for f in [2412, 2437, 2462, 5180, 5745]:
        flags = channels.get(f, "missing")
        print(f, flags.strip())
    reg, _ = run("iw", "reg", "get")
    print("Reg:", " ".join(re.findall(r"country ([A-Z0-9]{2}):", reg)))
    power, _ = run("iw", "dev", dev, "get", "power_save")
    print(power.strip())
    with counters() as trace:
        print("BSS=2.4/5 GHz (cache possible);", "start/event/BSS/report/done/timeout"
              if trace else "trace unavailable")
        for name, opts in [("normal", []), ("passive", ["passive"]),
                           ("ch1", ["freq", "2412"]), ("ch1-passive", ["freq", "2412", "passive"]),
                           ("ch36-passive", ["freq", "5180", "passive"])]:
            if scan(dev, name, opts, trace) == "(-16)":
                time.sleep(4)
                scan(dev, name, opts, trace)
            time.sleep(1)
    log, err = run("dmesg")
    if not err:
        lines = [l.lower() for l in log.splitlines() if "brcmf" in l.lower()]
        print("Boot log counts:", " ".join("%s=%d" % (k, sum(k in l for l in lines))
              for k in ["iface validation", "invalid escan", "scan not ready", "timed out"]))


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    main()
