#!/usr/bin/env python3
"""Sample Linux memory/CPU without changing services or collecting process data."""
import argparse
import json
import platform
from pathlib import Path
import time


def cpu_counters():
    # guest time is already included in user/nice; do not count it twice.
    values = list(map(int, Path('/proc/stat').read_text().splitlines()[0].split()[1:9]))
    return sum(values), values[3] + values[4]


def memory():
    fields = dict(line.split(':', 1) for line in Path('/proc/meminfo').read_text().splitlines())
    values = {name: int(fields[name].split()[0]) for name in ('MemTotal', 'MemAvailable')}
    return {'total_kib': values['MemTotal'], 'available_kib': values['MemAvailable'],
            'used_kib': values['MemTotal'] - values['MemAvailable']}


def measure(samples, interval, label):
    before = cpu_counters()
    readings = []
    started = time.time()
    boot_elapsed = float(Path('/proc/uptime').read_text().split()[0])
    for _ in range(samples):
        time.sleep(interval)
        after = cpu_counters()
        total = after[0] - before[0]
        idle = after[1] - before[1]
        readings.append({'cpu_busy_percent': round(100 * (total - idle) / total, 3)
                         if total else None, 'memory': memory()})
        before = after
    return {'label': label, 'kernel': platform.release(), 'architecture': platform.machine(),
            'started_unix': started, 'boot_elapsed_seconds': boot_elapsed,
            'actual_duration_seconds': round(time.time() - started, 3),
            'requested_interval_seconds': interval, 'samples': readings,
            'limits': 'Linux host counters, not per-container counters; record VM/hardware, '
                      'drivers, network state and desktop stabilization separately.'}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--label', required=True, help='identify Hiyori, stock Debian, or tooling host')
    parser.add_argument('--samples', type=int, default=60)
    parser.add_argument('--interval', type=float, default=1.0)
    arguments = parser.parse_args()
    if not (1 <= arguments.samples <= 3600 and 0 < arguments.interval <= 60):
        parser.error('Use 1..3600 samples and an interval greater than 0, at most 60 seconds')
    print(json.dumps(measure(arguments.samples, arguments.interval, arguments.label), indent=2))
