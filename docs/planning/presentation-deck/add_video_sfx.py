"""발표용 영상 두 개에 효과음을 입힌다. 효과음은 외부 음원 없이 코드로 합성한다(저작권 걱정 없음).

입력: docs/planning/promo-video/grep-promo.mp4, grep-howto.mp4 (소리 트랙 없음)
출력: 인자로 준 폴더(기본: 발표 폴더 grep-presentation-2026-12-01/videos)에 같은 이름으로 (영상은 그대로 복사, 소리 트랙만 더함)
      build_html_deck.py가 이 스크립트를 부른다
시점: 아래 CUES. 장면 전환은 휙, 자막·창 등장은 톡, 저장·복사 완료는 딩, 로고는 차임
필요: numpy, ffmpeg
실행: python docs/planning/presentation-deck/add_video_sfx.py
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
SRC = HERE.parents[0] / "promo-video"
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "grep-presentation-2026-12-01" / "videos"
SR = 48000
rng = np.random.default_rng(7)


def env(n, attack=0.004, decay=0.15):
    t = np.arange(n) / SR
    return np.minimum(t / attack, 1.0) * np.exp(-t / decay)


def tone(freq, dur, decay, partials=((1, 1.0),)):
    t = np.arange(int(SR * dur)) / SR
    x = sum(a * np.sin(2 * np.pi * freq * k * t) for k, a in partials)
    return x * env(len(t), decay=decay)


def pop():  # 자막·창 등장: 짧고 부드러운 톡
    t = np.arange(int(SR * 0.12)) / SR
    f = 600 + 700 * np.exp(-t / 0.02)
    return 0.55 * np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(t), 0.002, 0.035)


def tap():  # 화면 누르기
    n = int(SR * 0.04)
    x = rng.standard_normal(n)
    x = np.convolve(x, np.ones(6) / 6, "same")
    return 0.35 * x * env(n, 0.001, 0.008)


def ding():  # 저장·복사 완료
    x = tone(1318.5, 0.9, 0.28, ((1, 1.0), (2, 0.3), (3, 0.1)))
    b = tone(1975.5, 0.8, 0.25, ((1, 0.8), (2, 0.2)))
    o = int(SR * 0.09)
    x[o:o + len(b)] += b[:len(x) - o]
    return 0.32 * x


def notify():  # 알림 도착
    a = tone(987.8, 0.25, 0.08, ((1, 1.0), (2, 0.25)))
    b = tone(1318.5, 0.45, 0.15, ((1, 1.0), (2, 0.25)))
    x = np.zeros(int(SR * 0.6))
    x[:len(a)] += a
    x[int(SR * 0.12):int(SR * 0.12) + len(b)] += b
    return 0.3 * x


def chime():  # 로고: 도-미-솔-도 펼친 화음
    x = np.zeros(int(SR * 1.6))
    for i, f in enumerate((523.3, 659.3, 784.0, 1046.5)):
        s = tone(f, 1.6 - i * 0.1, 0.45, ((1, 1.0), (2, 0.2), (3, 0.05)))
        o = int(SR * 0.1 * i)
        x[o:o + len(s)] += s[:len(x) - o]
    return 0.2 * x


def whoosh():  # 장면 전환: 바람 소리가 부풀었다 빠짐
    n = int(SR * 0.55)
    x = rng.standard_normal(n)
    t = np.linspace(0, 1, n)
    out, y = np.zeros(n), 0.0
    cut = 0.02 + 0.18 * np.sin(np.pi * t) ** 2  # 저역 통과 계수를 움직여 휙 소리
    for i in range(n):
        y += cut[i] * (x[i] - y)
        out[i] = y
    return 0.9 * out * np.sin(np.pi * t) ** 1.5


SOUND = {"pop": pop(), "tap": tap(), "ding": ding(), "notify": notify(), "chime": chime(), "whoosh": whoosh()}

# 초 단위 시점. 영상 화면을 2초 간격 접촉 시트와 장면 변화 점수로 보고 맞췄다
CUES = {
    "grep-promo.mp4": [
        (0.3, "chime"), (1.6, "pop"), (3.8, "whoosh"), (6.8, "tap"), (9.9, "tap"), (10.4, "ding"),
        (13.0, "pop"), (19.4, "whoosh"), (21.3, "notify"), (23.2, "pop"), (26.4, "whoosh"),
        (33.3, "tap"), (34.6, "pop"), (37.8, "ding"), (38.8, "whoosh"), (40.9, "tap"), (43.0, "pop"),
        (50.4, "pop"), (53.9, "whoosh"), (61.2, "pop"), (64.0, "ding"), (66.9, "whoosh"), (69.0, "pop"),
        (82.1, "pop"), (86.9, "whoosh"), (89.3, "chime"),
    ],
    "grep-howto.mp4": [
        (0.3, "chime"), (2.8, "whoosh"), (8.9, "pop"), (13.0, "pop"), (18.5, "ding"), (22.1, "pop"),
        (27.2, "pop"), (32.2, "pop"), (36.1, "ding"), (37.9, "pop"), (42.9, "whoosh"), (43.4, "chime"),
    ],
}


def duration(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
                       capture_output=True, text=True, check=True)
    return float(r.stdout)


OUT.mkdir(parents=True, exist_ok=True)
for name, cues in CUES.items():
    src = SRC / name
    track = np.zeros(int(SR * (duration(src) + 2)))
    for at, kind in cues:
        s = SOUND[kind]
        o = int(SR * at)
        track[o:o + len(s)] += s[:len(track) - o]
    peak = np.abs(track).max()
    if peak > 0.9:
        track *= 0.9 / peak
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "sfx.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((track * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(src), "-i", str(wav),
                        "-map", "0:v", "-map", "1:a", "-c:v", "copy", "-c:a", "aac", "-b:a", "128k",
                        "-shortest", "-movflags", "+faststart", str(OUT / name)], check=True)
    print(f"saved {OUT / name} ({len(cues)} cues)")
