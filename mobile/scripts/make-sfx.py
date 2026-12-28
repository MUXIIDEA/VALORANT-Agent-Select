#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""离线合成音效 WAV。

桌面版用 WebAudio 现场合成（`src/renderer/src/engine/audio.ts`），手机端改为
打包 WAV：音色参数（频率、时长、波形、滤波器、增益、延迟）全部照搬桌面版，
保证两端听感一致，且不依赖任何外部音频素材。

用法：
  python scripts/make-sfx.py
"""

from __future__ import annotations

import math
import random
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 44100
OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "sfx"

TWO_PI = 2 * math.pi
MIN_GAIN = 0.0001


# ------------------------------ 基础合成 ------------------------------


def _envelope(t: float, attack: float, duration: float, gain: float) -> float:
    """与桌面版一致：指数起音 + 指数衰减到 0.0001。"""
    if t < attack:
        return MIN_GAIN * (gain / MIN_GAIN) ** (t / attack)
    span = max(duration - attack, 1e-6)
    return gain * (MIN_GAIN / gain) ** ((t - attack) / span)


def _waveform(kind: str, phase: float) -> float:
    if kind == "sine":
        return math.sin(phase)
    if kind == "triangle":
        return (2 / math.pi) * math.asin(math.sin(phase))
    if kind == "square":
        return 1.0 if math.sin(phase) >= 0 else -1.0
    if kind == "sawtooth":
        return 2 * ((phase / TWO_PI) % 1.0) - 1.0
    raise ValueError(f"未知波形：{kind}")


def tone(
    buf: list[float],
    freq: float,
    duration: float,
    kind: str = "sine",
    gain: float = 0.2,
    delay: float = 0.0,
    slide_to: float | None = None,
) -> None:
    start = int(delay * SAMPLE_RATE)
    n = int(duration * SAMPLE_RATE)
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f = freq if slide_to is None else freq * (slide_to / freq) ** (t / duration)
        phase += TWO_PI * f / SAMPLE_RATE
        sample = _waveform(kind, phase) * _envelope(t, 0.008, duration, gain)
        idx = start + i
        if idx < len(buf):
            buf[idx] += sample


def _biquad_coeffs(kind: str, freq: float, q: float) -> tuple[list[float], list[float]]:
    """RBJ Audio EQ Cookbook。"""
    w0 = TWO_PI * freq / SAMPLE_RATE
    cos_w0 = math.cos(w0)
    alpha = math.sin(w0) / (2 * q)
    if kind == "lowpass":
        b = [(1 - cos_w0) / 2, 1 - cos_w0, (1 - cos_w0) / 2]
    elif kind == "highpass":
        b = [(1 + cos_w0) / 2, -(1 + cos_w0), (1 + cos_w0) / 2]
    elif kind == "bandpass":  # 峰值增益恒为 0 dB
        b = [alpha, 0.0, -alpha]
    else:
        raise ValueError(f"未知滤波器：{kind}")
    a = [1 + alpha, -2 * cos_w0, 1 - alpha]
    return [x / a[0] for x in b], [x / a[0] for x in a]


def noise(
    buf: list[float],
    duration: float,
    freq: float = 2000.0,
    q: float = 1.2,
    gain: float = 0.2,
    delay: float = 0.0,
    kind: str = "bandpass",
    seed: int = 12345,
) -> None:
    start = int(delay * SAMPLE_RATE)
    n = int(duration * SAMPLE_RATE)
    b, a = _biquad_coeffs(kind, freq, q)
    rng = random.Random(seed)
    x1 = x2 = y1 = y2 = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        x0 = rng.uniform(-1.0, 1.0)
        y0 = b[0] * x0 + b[1] * x1 + b[2] * x2 - a[1] * y1 - a[2] * y2
        x2, x1 = x1, x0
        y2, y1 = y1, y0
        idx = start + i
        if idx < len(buf):
            buf[idx] += y0 * _envelope(t, 0.005, duration, gain)


def new_buffer(seconds: float) -> list[float]:
    return [0.0] * int(seconds * SAMPLE_RATE)


def write_wav(name: str, buf: list[float]) -> tuple[int, float]:
    peak = max((abs(v) for v in buf), default=0.0)
    clipped = peak > 0.98
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    path = OUT_DIR / f"{name}.wav"
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for v in buf:
            clamped = max(-1.0, min(1.0, v))
            frames += struct.pack("<h", int(clamped * 32767))
        wf.writeframes(bytes(frames))
    return path.stat().st_size, peak


# ------------------------------ 音效配方（照搬 audio.ts） ------------------------------


def build_all() -> list[tuple[str, list[float]]]:
    sounds: list[tuple[str, list[float]]] = []

    # tick：转盘跨过一个扇区，短促咔哒
    buf = new_buffer(0.08)
    noise(buf, 0.035, freq=2600, q=3, gain=0.22)
    sounds.append(("tick", buf))

    # spin_start：起转
    buf = new_buffer(0.24)
    noise(buf, 0.18, freq=500, q=0.8, gain=0.14, kind="lowpass")
    tone(buf, 220, 0.16, kind="triangle", gain=0.1, slide_to=520)
    sounds.append(("spin_start", buf))

    # flash_0..2：三连锁定逐级升高的提示音
    for step in range(3):
        base = 440 * (1.26**step)
        buf = new_buffer(0.24)
        tone(buf, base, 0.16, kind="square", gain=0.12)
        tone(buf, base * 1.5, 0.14, kind="sine", gain=0.1, delay=0.03)
        sounds.append((f"flash_{step}", buf))

    # eliminate：淘汰划掉
    buf = new_buffer(0.2)
    noise(buf, 0.12, freq=900, q=1, gain=0.16)
    tone(buf, 300, 0.14, kind="sawtooth", gain=0.08, slide_to=140)
    sounds.append(("eliminate", buf))

    # lock：锁定
    buf = new_buffer(0.4)
    tone(buf, 660, 0.1, kind="square", gain=0.14)
    tone(buf, 990, 0.22, kind="square", gain=0.14, delay=0.09)
    noise(buf, 0.08, freq=3200, q=2, gain=0.16, delay=0.09)
    sounds.append(("lock", buf))

    # win：结果揭晓
    buf = new_buffer(0.7)
    for i, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        tone(buf, f, 0.34, kind="triangle", gain=0.16, delay=i * 0.06)
    noise(buf, 0.25, freq=5200, q=0.8, gain=0.07, delay=0.02, kind="highpass")
    sounds.append(("win", buf))

    # dice_rattle：骰子翻滚（桌面版每次随机频率，这里固定种子保证可复现）
    buf = new_buffer(0.3)
    rng = random.Random(2026)
    for i in range(4):
        noise(
            buf,
            0.04,
            freq=1500 + rng.random() * 1500,
            q=2.5,
            gain=0.14,
            delay=i * 0.05,
            seed=100 + i,
        )
    sounds.append(("dice_rattle", buf))

    # flip：翻卡
    buf = new_buffer(0.22)
    noise(buf, 0.16, freq=1200, q=0.7, gain=0.14, kind="bandpass")
    tone(buf, 330, 0.12, kind="sine", gain=0.08, slide_to=620)
    sounds.append(("flip", buf))

    # blip_*：雷达扫描点（桌面版 blip(freq)，这里生成三个固定频率）
    for freq in (520, 660, 990):
        buf = new_buffer(0.12)
        tone(buf, float(freq), 0.07, kind="sine", gain=0.1)
        sounds.append((f"blip_{freq}", buf))

    # deny：不可操作提示
    buf = new_buffer(0.34)
    tone(buf, 180, 0.14, kind="sawtooth", gain=0.12)
    tone(buf, 140, 0.18, kind="sawtooth", gain=0.12, delay=0.1)
    sounds.append(("deny", buf))

    # click：按钮
    buf = new_buffer(0.09)
    tone(buf, 720, 0.05, kind="square", gain=0.06)
    sounds.append(("click", buf))

    return sounds


def main() -> None:
    total = 0
    for name, buf in build_all():
        size, peak = write_wav(name, buf)
        total += size
        flag = "  ⚠ 削波" if peak > 0.98 else ""
        print(f"[make-sfx] {name}.wav  {size / 1024:6.1f} KB  peak={peak:.2f}{flag}")
    print(f"[make-sfx] 完成：{len(build_all())} 个文件，共 {total / 1024:.1f} KB -> {OUT_DIR}")


if __name__ == "__main__":
    main()
