#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""生成 L5 灯光故障音效（离线合成，无外部版权素材）。

用法：python tools/gen_light_sfx.py
输出：assets/sfx/light/light_out.wav（骤黑）
      assets/sfx/light/light_on.wav（恢复）

声音构成：接触器啪嗒 + 电流滋啦 + 收音机静电尾音。
全部用标准库合成，16-bit / 44.1kHz / 单声道。
"""

from __future__ import annotations

import math
import os
import random
import struct
import wave

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "sfx", "light")


def _clack(out: list[float], start: float, amp: float, bright: float) -> None:
    """接触器啪嗒：两段极短的金属噪声 + 低频撞击。"""
    n = int(SR * 0.06)
    base = int(start * SR)
    for i in range(n):
        idx = base + i
        if idx >= len(out):
            break
        t = i / SR
        env = math.exp(-t / 0.010)
        noise = random.uniform(-1.0, 1.0)
        metal = math.sin(2.0 * math.pi * (420.0 + bright * 260.0) * t) * 0.35
        out[idx] += (noise * 0.55 + metal) * env * amp


def _thump(out: list[float], start: float, amp: float) -> None:
    n = int(SR * 0.22)
    base = int(start * SR)
    for i in range(n):
        idx = base + i
        if idx >= len(out):
            break
        t = i / SR
        env = math.exp(-t / 0.055)
        out[idx] += math.sin(2.0 * math.pi * 52.0 * t) * env * amp


def _buzz(out: list[float], start: float, dur: float, amp: float) -> None:
    """电流滋啦：100/200Hz 嗡鸣 + 稀疏爆豆噪声。"""
    n = int(SR * dur)
    base = int(start * SR)
    for i in range(n):
        idx = base + i
        if idx >= len(out):
            break
        t = i / SR
        env = min(1.0, t / 0.004) * math.exp(-t / 0.12)
        hum = math.sin(2.0 * math.pi * 100.0 * t) * 0.12
        hum += math.sin(2.0 * math.pi * 200.0 * t) * 0.05
        crackle = random.uniform(-1.0, 1.0) * (0.42 if random.random() < 0.07 else 0.05)
        out[idx] += (hum + crackle) * env * amp


def _static(out: list[float], start: float, dur: float, amp: float) -> None:
    """收音机静电尾音：高频噪声缓慢衰减。"""
    n = int(SR * dur)
    base = int(start * SR)
    for i in range(n):
        idx = base + i
        if idx >= len(out):
            break
        t = i / SR
        env = min(1.0, t / 0.008) * math.exp(-t / 0.14)
        out[idx] += random.uniform(-1.0, 1.0) * env * amp


def _write(name: str, samples: list[float]) -> None:
    peak = max(1e-6, max(abs(v) for v in samples))
    gain = 0.92 / peak
    data = bytearray()
    for v in samples:
        v = math.tanh(v * gain * 1.15) * 0.92
        data += struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767))
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(bytes(data))
    print("wrote", path, "%.2fs" % (len(samples) / SR))


def make_out() -> list[float]:
    dur = 0.55
    out = [0.0] * int(SR * dur)
    _clack(out, 0.0, 0.95, 0.0)
    _clack(out, 0.017, 0.5, 1.0)
    _thump(out, 0.0, 0.38)
    _buzz(out, 0.006, 0.42, 0.9)
    _static(out, 0.10, 0.42, 0.14)
    return out


def make_on() -> list[float]:
    dur = 0.38
    out = [0.0] * int(SR * dur)
    _clack(out, 0.0, 1.0, 0.6)
    _clack(out, 0.014, 0.45, 1.2)
    _thump(out, 0.0, 0.25)
    _buzz(out, 0.004, 0.24, 0.55)
    _static(out, 0.02, 0.26, 0.10)
    # 灯丝亮起时一点高频“叮”
    for i in range(int(SR * 0.12)):
        t = i / SR
        env = math.exp(-t / 0.03)
        out[i] += math.sin(2.0 * math.pi * 1180.0 * t) * 0.10 * env
    return out


def main() -> None:
    random.seed(20261202)
    _write("light_out.wav", make_out())
    random.seed(20261203)
    _write("light_on.wav", make_on())


if __name__ == "__main__":
    main()
