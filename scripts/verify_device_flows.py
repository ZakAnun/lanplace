#!/usr/bin/env python3
"""Exercise the report/recheck UI on a connected HarmonyOS emulator."""

import json
import re
import subprocess
import sys
import time
from pathlib import Path


HDC = Path('/Applications/DevEco-Studio.app/Contents/sdk/default/openharmony/toolchains/hdc')
LAYOUT_DEVICE = '/data/local/tmp/blue_scopes_layout.json'
LAYOUT_LOCAL = Path('/tmp/blue_scopes_layout.json')


def hdc(*args: str, check: bool = False) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [str(HDC), '-t', '127.0.0.1:5555', *args],
        capture_output=True,
        text=True,
        check=check,
    )


def layout() -> dict:
    hdc('shell', 'uitest', 'dumpLayout', '-p', LAYOUT_DEVICE, check=True)
    hdc('file', 'recv', LAYOUT_DEVICE, str(LAYOUT_LOCAL), check=True)
    return json.loads(LAYOUT_LOCAL.read_text())


def center(bounds: str) -> tuple[int, int] | None:
    match = re.fullmatch(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]', bounds)
    if match is None:
        return None
    left, top, right, bottom = map(int, match.groups())
    return (left + right) // 2, (top + bottom) // 2


def texts(tree: dict) -> list[tuple[str, bool, tuple[int, int] | None]]:
    result: list[tuple[str, bool, tuple[int, int] | None]] = []

    def walk(node: dict) -> None:
        attrs = node.get('attributes', {})
        value = (attrs.get('originalText') or attrs.get('text') or '').strip()
        if value:
            result.append((value, attrs.get('clickable') == 'true', center(attrs.get('bounds', ''))))
        for child in node.get('children') or []:
            walk(child)

    walk(tree)
    return result


def find(tree: dict, needle: str, contains: bool = False) -> tuple[int, int] | None:
    for value, clickable, point in texts(tree):
        if point is None:
            continue
        matches = needle in value if contains else value == needle
        if matches and clickable:
            return point
    for value, _clickable, point in texts(tree):
        if point is not None and (needle in value if contains else value == needle):
            return point
    return None


def tap(needle: str, wait: float = 1.0, timeout: float = 12.0) -> None:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        point = find(layout(), needle)
        if point is not None:
            hdc('shell', 'uitest', 'uiInput', 'click', str(point[0]), str(point[1]), check=True)
            time.sleep(wait)
            return
        time.sleep(0.5)
    raise RuntimeError(f'UI text not found: {needle}')


def tap_any(*needles: str, wait: float = 1.0, timeout: float = 12.0) -> str:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        tree = layout()
        for needle in needles:
            point = find(tree, needle)
            if point is not None:
                hdc('shell', 'uitest', 'uiInput', 'click', str(point[0]), str(point[1]), check=True)
                time.sleep(wait)
                return needle
        time.sleep(0.5)
    raise RuntimeError(f'None of the UI texts appeared: {needles}')


def tap_contains(needle: str, wait: float = 1.0, timeout: float = 12.0) -> None:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        point = find(layout(), needle, contains=True)
        if point is not None:
            hdc('shell', 'uitest', 'uiInput', 'click', str(point[0]), str(point[1]), check=True)
            time.sleep(wait)
            return
        time.sleep(0.5)
    raise RuntimeError(f'UI text not found: {needle}')


def wait_for(needle: str, timeout: float = 15.0) -> None:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if find(layout(), needle) is not None:
            return
        time.sleep(0.5)
    raise RuntimeError(f'UI text did not appear: {needle}')


def wait_for_prefix(prefix: str, timeout: float = 15.0) -> None:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if find(layout(), prefix, contains=True) is not None:
            return
        time.sleep(0.5)
    raise RuntimeError(f'UI text prefix did not appear: {prefix}')


def return_home() -> None:
    for _attempt in range(6):
        tree = layout()
        checks = find(tree, 'Checks and reports') is not None or find(tree, '检测与报告') is not None
        discover = find(tree, 'Find nearby devices') is not None or find(tree, '发现附近设备') is not None
        if checks and discover:
            return
        hdc('shell', 'uitest', 'uiInput', 'keyEvent', 'Back', check=True)
        time.sleep(1)
    raise RuntimeError('Could not return to the home page')


def dismiss_bluetooth_permission() -> None:
    try:
        tap_any('Allow', '允许', '使用期间允许', '仅在使用该应用时允许', timeout=3)
    except RuntimeError:
        pass


def main() -> int:
    targets = hdc('list', 'targets').stdout
    if '127.0.0.1:5555' not in targets:
        print('No connected emulator at 127.0.0.1:5555', file=sys.stderr)
        return 2

    hdc('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', 'com.lanplace.bluescopes', check=True)
    time.sleep(2)
    try:
        tap_any('Agree and continue', '同意并继续', timeout=2)
        time.sleep(1)
    except RuntimeError:
        pass

    return_home()

    tap_any('Checks and reports', '检测与报告')
    tap_any('Printer discovery', '打印机发现检查')
    tap_any('Start check', '开始检查')
    tap_any('Save report', '保存报告', timeout=20)
    wait_for_prefix('Current · ')

    tap_any('Check again', '再检查')
    tap_any('Start check', '开始检查')
    tap_any('Save report', '保存报告', timeout=20)
    wait_for_prefix('Previous · ')
    wait_for_prefix('Adapter · ')
    wait_for_prefix(' → ')

    hdc('shell', 'aa', 'force-stop', '-b', 'com.lanplace.bluescopes', check=True)
    hdc('shell', 'aa', 'start', '-a', 'EntryAbility', '-b', 'com.lanplace.bluescopes', check=True)
    time.sleep(2)
    return_home()
    tap_any('Checks and reports', '检测与报告')
    tap_any('My reports', '我的报告')
    tap_contains('Connect to Wi-Fi and retry.')
    wait_for_prefix('Previous · ')

    return_home()
    tap_any('Find nearby devices', '发现附近设备')
    time.sleep(1)
    nearby = find(layout(), 'Nearby devices') or find(layout(), '附近设备')
    if nearby is None:
        raise RuntimeError('Nearby devices page did not appear')
    tap_any('Start scan', '开始扫描')
    dismiss_bluetooth_permission()
    time.sleep(2)

    print('PASS: printer report persistence, recheck/comparison, nearby scan entry')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
