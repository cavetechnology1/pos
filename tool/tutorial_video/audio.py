"""Speaks every sentence, measures it and lays out the timeline.

Writes timeline.json (scene starts, sentence starts, durations), narration.wav
(the whole track) and captions.srt.
"""
import json, os, subprocess, sys, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from script_en import SCENES, ORDER, VOICE, RATE

SR = 48000
LEAD = 0.55      # silence at the start of a scene before the first word
GAP = 0.32       # between sentences
TAIL = 0.9       # after the last word
OVERLAP = 0.35   # scenes dissolve into each other for this long
MIN_SCENE = {"intro": 6.0, "outro": 9.5}

os.makedirs(f"{HERE}/audio", exist_ok=True)


def speak(text, path):
    aiff = path.replace(".wav", ".aiff")
    subprocess.run(["say", "-v", VOICE, "-r", str(RATE), "-o", aiff, text], check=True)
    subprocess.run(["afconvert", "-f", "WAVE", "-d", f"LEI16@{SR}", "-c", "1", aiff, path], check=True)
    os.remove(aiff)


def load(path):
    with wave.open(path) as w:
        data = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768
    # trim leading/trailing silence of the synthesiser
    idx = np.where(np.abs(data) > 0.01)[0]
    if len(idx):
        data = data[max(idx[0] - int(0.02 * SR), 0): idx[-1] + int(0.06 * SR)]
    return data


timeline, clips = [], []
t = 0.0
for name in ORDER:
    sents = []
    cur = LEAD
    for i, text in enumerate(SCENES[name]):
        path = f"{HERE}/audio/{name}-{i}.wav"
        speak(text, path)
        a = load(path)
        dur = len(a) / SR
        sents.append({"text": text, "start": cur, "dur": dur})
        clips.append((t + cur + (OVERLAP if name != ORDER[0] else 0), a))
        cur += dur + GAP
    length = max(cur - GAP + TAIL, MIN_SCENE.get(name, 0))
    timeline.append({"name": name, "start": t, "dur": length + (OVERLAP if name != ORDER[0] else 0), "sents": sents})
    t += length

total = t + OVERLAP
# the first scene has no incoming overlap; others shift their words by OVERLAP
for sc in timeline:
    if sc["name"] != ORDER[0]:
        for s in sc["sents"]:
            s["start"] += OVERLAP
    sc["dur"] = sc["dur"]

track = np.zeros(int((total + 1) * SR), dtype=np.float32)
for start, a in clips:
    n = int(start * SR)
    f = int(0.008 * SR)
    a = a.copy()
    a[:f] *= np.linspace(0, 1, f)
    a[-f:] *= np.linspace(1, 0, f)
    track[n:n + len(a)] += a
peak = float(np.max(np.abs(track)))
track *= 0.89 / max(peak, 1e-6)
with wave.open(f"{HERE}/narration.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((track * 32767).astype(np.int16).tobytes())


def stamp(x):
    h, m, s = int(x // 3600), int(x % 3600 // 60), x % 60
    return f"{h:02d}:{m:02d}:{int(s):02d},{int(round((s % 1) * 1000)):03d}"


cues, n = [], 1
for sc in timeline:
    for s in sc["sents"]:
        a = sc["start"] + s["start"]
        cues.append(f"{n}\n{stamp(a)} --> {stamp(a + s['dur'])}\n{s['text']}\n")
        n += 1
open(f"{HERE}/captions.srt", "w").write("\n".join(cues))
json.dump({"total": total, "scenes": timeline, "overlap": OVERLAP}, open(f"{HERE}/timeline.json", "w"), indent=1)
print(f"total {total:.1f}s")
for sc in timeline:
    print(f"{sc['name']:9s} start {sc['start']:6.1f}  dur {sc['dur']:5.1f}")
