"""Writes Resources/rouse.wav: a full-volume 29 s loop (iOS alarm sounds must be under 30 s).

520 Hz square wave in the three-beep pattern that woke sleepers best in Bruck & Thomas's
smoke-alarm studies, followed by a rising square-wave melody, then the beeps again.
"""
import struct, wave
from pathlib import Path

RATE = 44100
AMP = 32000

def tone(freq, seconds):
    n = int(RATE * seconds)
    fade = int(RATE * 0.005)
    return [int((AMP if (i * freq / RATE) % 1 < 0.5 else -AMP) * min(1, i / fade, (n - i) / fade))
            for i in range(n)]

def rest(seconds):
    return [0] * int(RATE * seconds)

beeps = (tone(520, .5) + rest(.5)) * 3 + rest(1.0)                       # 4 s
melody = sum((tone(f, .25) + rest(.05) for f in (520, 655, 780, 1040) * 2), [])  # 2.4 s
samples = beeps * 3 + melody * 3 + beeps * 2 + melody
samples = samples[: RATE * 29]

out = Path(__file__).resolve().parent.parent / "Resources" / "rouse.wav"
with wave.open(str(out), "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
    w.writeframes(struct.pack(f"<{len(samples)}h", *samples))
print(out.name, round(len(samples) / RATE, 1), "seconds")
