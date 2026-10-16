"""The sound of a tutorial: voice, a quiet music bed, small sound cues, one master.

Everything is made here, so there is nothing to license:
  voice   Kokoro, a local neural voice (English), or macOS `say` (Arabic), one sentence at a
          time (so the pictures can follow the words)
  music   a soft pad, a kalimba-like arpeggio and a low bass in C major, about 64 bpm,
          with a short reverb; it dips under the voice and swells in the gaps
  cues    a pop when an item appears, a tick when a switch flips, a click-and-rise when
          a cable is plugged in, a chime at the thank-you, a soft whoosh between scenes
  master  about -16 LUFS integrated, true peak under -1.5 dBFS (what YouTube expects)

`build_audio(spec, out_dir)` writes timeline.json, narration.wav, captions.srt and
master.wav into out_dir.
"""
import json, os, re, subprocess, wave
import numpy as np
import imageio_ffmpeg

SR = 48000
LEAD = 0.55       # silence at the start of a scene before the first word
GAP = 0.32        # between sentences
TAIL = 0.9        # after the last word of a scene
OVERLAP = 0.35    # scenes dissolve into each other for this long
# English: Kokoro "af_heart", a warm female neural voice (about 30 years old), run locally.
# Arabic: the built-in macOS voice until a human recording is made (see STYLE.md).
VOICES = {
    "en": {"engine": "kokoro", "voice": "af_heart", "speed": 0.9, "lang": "en-us"},
    "ar": {"engine": "say", "voice": "Majed", "rate": 165},
}
MODELS = os.environ.get("KOKORO_DIR") or os.path.expanduser("~/.cave-video/models")
FF = imageio_ffmpeg.get_ffmpeg_exe()


# ---------------------------------------------------------------- voice and timeline
_kokoro = None


def _pronounce(text):
    """How the voice should say it (the captions keep the written text)."""
    text = re.sub(r"\bPOS\b", "P O S", text)
    return re.sub(r"\bpos dot\b", "P O S dot", text)


def _speak(text, path, spec):
    v = {**VOICES[spec["language"]], **spec.get("voice", {})}
    if v["engine"] == "kokoro":
        global _kokoro
        if _kokoro is None:
            from kokoro_onnx import Kokoro
            _kokoro = Kokoro(f"{MODELS}/kokoro-v1.0.onnx", f"{MODELS}/voices-v1.0.bin")
        import soundfile as sf
        samples, rate = _kokoro.create(_pronounce(text), voice=v["voice"], speed=v["speed"], lang=v["lang"])
        raw = path.replace(".wav", ".raw.wav")
        sf.write(raw, samples, rate)
        subprocess.run([FF, "-y", "-loglevel", "error", "-i", raw, "-ar", str(SR), "-ac", "1", "-c:a", "pcm_s16le", path], check=True)
        os.remove(raw)
        return
    aiff = path.replace(".wav", ".aiff")
    subprocess.run(["say", "-v", v["voice"], "-r", str(v["rate"]), "-o", aiff, text], check=True)
    subprocess.run(["afconvert", "-f", "WAVE", "-d", f"LEI16@{SR}", "-c", "1", aiff, path], check=True)
    os.remove(aiff)


def _load(path):
    with wave.open(path) as w:
        data = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768
    idx = np.where(np.abs(data) > 0.01)[0]  # trim the synthesiser's silence
    if len(idx):
        data = data[max(idx[0] - int(0.02 * SR), 0): idx[-1] + int(0.06 * SR)]
    return data


def _stamp(x):
    h, m, s = int(x // 3600), int(x % 3600 // 60), x % 60
    return f"{h:02d}:{m:02d}:{int(s):02d},{int(round((s % 1) * 1000)):03d}"


def build_timeline(spec, out_dir):
    os.makedirs(f"{out_dir}/audio", exist_ok=True)
    order, narration = spec["order"], spec["narration"]
    timeline, clips, t = [], [], 0.0
    for name in order:
        first = name == order[0]
        shift = 0.0 if first else OVERLAP
        sents, cur = [], LEAD
        for i, text in enumerate(narration[name]):
            path = f"{out_dir}/audio/{name}-{i}.wav"
            _speak(text, path, spec)
            a = _load(path)
            dur = len(a) / SR
            sents.append({"text": text, "start": cur + shift, "dur": dur})
            clips.append((t + cur + shift, a))
            cur += dur + GAP
        length = max(cur - GAP + TAIL, spec.get("min_scene", {}).get(name, 0))
        timeline.append({"name": name, "start": t, "dur": length + shift, "sents": sents})
        t += length
    total = t + OVERLAP
    track = np.zeros(int((total + 1) * SR), dtype=np.float32)
    for start, a in clips:
        n, f = int(start * SR), int(0.008 * SR)
        a = a.copy()
        a[:f] *= np.linspace(0, 1, f)
        a[-f:] *= np.linspace(1, 0, f)
        track[n:n + len(a)] += a
    track *= 0.89 / max(float(np.max(np.abs(track))), 1e-6)
    _write(f"{out_dir}/narration.wav", track[:, None])
    cues, n = [], 1
    for sc in timeline:
        for s in sc["sents"]:
            a = sc["start"] + s["start"]
            cues.append(f"{n}\n{_stamp(a)} --> {_stamp(a + s['dur'])}\n{s['text']}\n")
            n += 1
    open(f"{out_dir}/captions.srt", "w").write("\n".join(cues))
    tl = {"total": total, "overlap": OVERLAP, "scenes": timeline}
    json.dump(tl, open(f"{out_dir}/timeline.json", "w"), indent=1)
    return tl, track


def _write(path, data):
    ch = data.shape[1]
    with wave.open(path, "wb") as w:
        w.setnchannels(ch); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(data, -1, 1) * 32767).astype(np.int16).tobytes())


# ---------------------------------------------------------------- music
def _hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def _env(n, attack, release):
    e = np.ones(n, dtype=np.float32)
    a, r = int(attack * SR), int(release * SR)
    if a: e[:a] = np.linspace(0, 1, a) ** 2
    if r: e[-r:] *= np.linspace(1, 0, r) ** 2
    return e


def _pad(notes, dur, detune):
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n, dtype=np.float32)
    for m in notes:
        f = _hz(m) * 2 ** (detune / 1200)
        for h, amp in ((1, 1.0), (2, 0.45), (3, 0.2), (4, 0.1), (5, 0.05)):
            out += amp * np.sin(2 * np.pi * f * h * t + h) .astype(np.float32)
    return out / len(notes) * _env(n, 1.4, 1.6)


def _pluck(freq, dur=0.9):
    n = int(dur * SR)
    t = np.arange(n) / SR
    s = (np.sin(2 * np.pi * freq * t) * np.exp(-t * 5.5)
         + 0.35 * np.sin(2 * np.pi * freq * 2 * t) * np.exp(-t * 9)
         + 0.15 * np.sin(2 * np.pi * freq * 3.01 * t) * np.exp(-t * 14)).astype(np.float32)
    s[: int(0.004 * SR)] *= np.linspace(0, 1, int(0.004 * SR))
    return s


def _reverb(x, seconds=1.7, wet=0.28, seed=3):
    rng = np.random.default_rng(seed)
    n = int(seconds * SR)
    t = np.arange(n) / SR
    out = np.zeros_like(x)
    for ch in range(2):
        ir = rng.standard_normal(n).astype(np.float32) * np.exp(-t * 3.2)
        ir = np.convolve(ir, np.ones(24) / 24, mode="same")  # darker tail
        size = 1 << int(np.ceil(np.log2(len(x) + n)))
        y = np.fft.irfft(np.fft.rfft(x[:, ch], size) * np.fft.rfft(ir, size), size)[: len(x)]
        out[:, ch] = y * (np.max(np.abs(x[:, ch])) / max(np.max(np.abs(y)), 1e-6))
    return x * (1 - wet) + out * wet


# C major, 64 bpm: Cmaj9, Am9, Fmaj7, G6/9 (each 8 beats): (chord notes, bass note)
CHORDS = [
    ([48, 52, 55, 62], 36),
    ([45, 52, 55, 60], 33),
    ([41, 48, 52, 57], 29),
    ([43, 50, 52, 57], 31),
]
ARP = [0, 2, 3, 1, 3, 2, 1, 2]  # which chord note, per eighth note


def music(total):
    beat = 60 / 64
    bar = 8 * beat
    n = int((total + 3) * SR)
    mix = np.zeros((n, 2), dtype=np.float32)
    k, pos = 0, 0.0
    while pos < total + 2:
        notes, bass = CHORDS[k % len(CHORDS)]
        start = int(pos * SR)
        for ch, det in ((0, -5), (1, 5)):
            p = _pad(notes, bar + 1.6, det)
            seg = p[: max(n - start, 0)]
            mix[start:start + len(seg), ch] += seg * 0.55
        nb = int((bar + 0.8) * SR)
        b = np.sin(2 * np.pi * _hz(bass + 12) * np.arange(nb) / SR).astype(np.float32) * _env(nb, 0.4, 0.8)
        seg = b[: max(n - start, 0)]
        mix[start:start + len(seg)] += (seg * 0.16)[:, None]
        for e in range(16):  # eighth notes
            tpos = pos + e * beat / 2
            if tpos > total + 1:
                break
            pl = _pluck(_hz(notes[ARP[e % 8]] + 12))
            s0 = int(tpos * SR)
            seg = pl[: max(n - s0, 0)]
            pan = 0.35 + 0.3 * ((e % 4) / 3)
            g = 0.20 * (0.75 if e % 2 else 1.0)
            mix[s0:s0 + len(seg), 0] += seg * g * (1 - pan)
            mix[s0:s0 + len(seg), 1] += seg * g * pan
        pos += bar
        k += 1
    mix = _reverb(mix)
    return mix[: int(total * SR)]


# ---------------------------------------------------------------- cues
def _cue_pop():
    n = int(0.16 * SR)
    t = np.arange(n) / SR
    f = 520 + 260 * np.minimum(t / 0.09, 1)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 28)
    return (s * 0.5).astype(np.float32)


def _cue_tick():
    n = int(0.12 * SR)
    t = np.arange(n) / SR
    s = np.sin(2 * np.pi * 1700 * t) * np.exp(-t * 90) * 0.5 + np.sin(2 * np.pi * 210 * t) * np.exp(-t * 38) * 0.6
    return s.astype(np.float32)


def _cue_plug():
    n = int(0.9 * SR)
    t = np.arange(n) / SR
    clack = (np.random.default_rng(1).standard_normal(n) * np.exp(-t * 120) * 0.3 + np.sin(2 * np.pi * 150 * t) * np.exp(-t * 30) * 0.6)
    rise = np.sin(2 * np.pi * np.cumsum(380 + 520 * np.clip((t - 0.12) / 0.5, 0, 1)) / SR) * np.exp(-np.clip(t - 0.12, 0, None) * 4) * (t > 0.12) * 0.25
    return (clack + rise).astype(np.float32)


def _cue_chime():
    n = int(1.4 * SR)
    t = np.arange(n) / SR
    out = np.zeros(n, dtype=np.float32)
    for i, m in enumerate((84, 88, 91)):
        d = int(i * 0.12 * SR)
        tt = t[: n - d]
        out[d:] += (np.sin(2 * np.pi * _hz(m) * tt) * np.exp(-tt * 3.2) * 0.35).astype(np.float32)
    return out


def _cue_whoosh():
    n = int(0.55 * SR)
    t = np.arange(n) / SR
    x = np.random.default_rng(7).standard_normal(n).astype(np.float32)
    # one-pole low-pass whose cut-off sweeps up then down
    y = np.zeros(n, dtype=np.float32)
    acc = 0.0
    for i in range(n):
        a = 0.02 + 0.16 * np.sin(np.pi * min(i / n, 1)) ** 2
        acc += a * (x[i] - acc)
        y[i] = acc
    env = np.sin(np.pi * np.clip(t / 0.55, 0, 1)) ** 2
    return (y * env * 1.6).astype(np.float32)


CUES = {"pop": _cue_pop, "tick": _cue_tick, "plug": _cue_plug, "chime": _cue_chime, "whoosh": _cue_whoosh}


# ---------------------------------------------------------------- mix and master
def _duck(voice, total):
    """1 when the music may be full, ~0.3 under speech (smooth)."""
    hop = SR // 100
    env = np.abs(voice[: len(voice) // hop * hop, 0]).reshape(-1, hop).max(axis=1)
    speaking = (env > 0.03).astype(np.float32)
    g = np.ones_like(speaking)
    cur = 1.0
    for i, s in enumerate(speaking):
        target = 0.26 if s else 1.0
        coef = 0.18 if target < cur else 0.012  # quick down, slow up
        cur += (target - cur) * coef
        g[i] = cur
    return np.interp(np.arange(int(total * SR)) / hop, np.arange(len(g)), g).astype(np.float32)


def _lufs(path):
    out = subprocess.run([FF, "-hide_banner", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
    i = re.findall(r"\n\s+I:\s+(-?[\d.]+) LUFS", out)
    return float(i[-1]) if i else -23.0


def build_audio(spec, out_dir, sfx_events):
    tl, voice_mono = build_timeline(spec, out_dir)
    total = tl["total"]
    n = int(total * SR)
    voice = np.zeros((n, 2), dtype=np.float32)
    m = min(n, len(voice_mono))
    voice[:m, 0] = voice[:m, 1] = voice_mono[:m]

    bed = music(total)
    bed = bed[:n] * _duck(voice, total)[: len(bed[:n]), None] * 0.45  # about -11 dB under the voice when it is quiet
    fade = np.ones(n, dtype=np.float32)
    fade[: SR] = np.linspace(0, 1, SR)
    fade[-3 * SR:] = np.linspace(1, 0, 3 * SR)
    bed *= fade[:, None]

    fx = np.zeros((n, 2), dtype=np.float32)
    for when, name in sfx_events(tl):
        s = CUES[name]()
        i = int(when * SR)
        if i >= n:
            continue
        s = s[: n - i]
        pan = 0.5 + 0.1 * (hash((name, round(when, 1))) % 3 - 1)
        fx[i:i + len(s), 0] += s * (1 - pan) * 0.9
        fx[i:i + len(s), 1] += s * pan * 0.9
    fx *= 0.55

    mix = voice * 0.9 + bed + fx
    mix -= mix.mean(axis=0)  # no DC offset
    raw = f"{out_dir}/mix_raw.wav"
    _write(raw, mix)
    gain_db = -16.0 - _lufs(raw)
    mix *= 10 ** (gain_db / 20)
    # soft limiter so the true peak stays under -1.5 dBFS
    ceil = 10 ** (-3.2 / 20)
    mix = np.where(np.abs(mix) > ceil * 0.8, np.sign(mix) * (ceil * 0.8 + (ceil * 0.2) * np.tanh((np.abs(mix) - ceil * 0.8) / (ceil * 0.2))), mix)
    _write(f"{out_dir}/master.wav", mix)
    os.remove(raw)
    # the same video with the voice only (no music, no cues): a safe fallback
    only = voice * 0.9
    _write(raw, only)
    only *= 10 ** ((-16.0 - _lufs(raw)) / 20)
    only = np.clip(only, -ceil, ceil)
    _write(f"{out_dir}/master_voice.wav", only)
    os.remove(raw)
    return tl
