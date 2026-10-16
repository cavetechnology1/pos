"""Checks a finished tutorial against STYLE.md. Exits non-zero if a rule is broken.

The rules are the same for every video, so a video that passes looks and sounds
like the others. Run it before every upload: `python build.py <slug> lint`.
"""
import json, os, re, subprocess
import imageio_ffmpeg
from PIL import Image

from lib import kit

FF = imageio_ffmpeg.get_ffmpeg_exe()


def _run(args):
    return subprocess.run([FF, "-hide_banner", *args], capture_output=True, text=True).stderr


def check(spec, tl, dest):
    problems, notes = [], []

    def need(ok, msg):
        (notes if ok else problems).append(("ok   " if ok else "FAIL ") + msg)

    slug, lang = spec["slug"], spec["language"]
    mp4 = os.path.join(dest, f"{slug}.mp4")
    info = _run(["-i", mp4])
    need("1920x1080" in info, "video is 1920x1080")
    need(re.search(r"30(\.0+)? fps", info) is not None, "30 fps")
    need("h264" in info and "aac" in info, "H.264 video and AAC audio")
    dur = re.search(r"Duration: (\d+):(\d+):([\d.]+)", info)
    seconds = int(dur[1]) * 3600 + int(dur[2]) * 60 + float(dur[3]) if dur else 0
    need(60 <= seconds <= 240, f"length {seconds:.0f} s is between 1 and 4 minutes")

    # loudness and silence
    ebu = _run(["-i", mp4, "-af", "ebur128=peak=true", "-f", "null", "-"])
    lufs = re.findall(r"\n\s+I:\s+(-?[\d.]+) LUFS", ebu)
    tp = re.findall(r"Peak:\s+(-?[\d.]+) dBFS", ebu)
    need(bool(lufs) and -17.5 <= float(lufs[-1]) <= -14.5, f"loudness {lufs[-1] if lufs else '?'} LUFS is -16 (+/- 1.5)")
    need(bool(tp) and float(tp[-1]) <= -1.0, f"true peak {tp[-1] if tp else '?'} dBFS is below -1.0")
    sil = _run(["-i", mp4, "-af", "silencedetect=n=-55dB:d=2.5", "-vn", "-f", "null", "-"])
    need("silence_start" not in sil, "no silence of 2.5 s or more (voice, music and cues cover every second)")

    # thumbnail
    th = os.path.join(dest, "thumbnail-1280x720.jpg")
    need(os.path.exists(th) and Image.open(th).size == (1280, 720), "thumbnail is 1280x720")
    need(os.path.exists(th) and os.path.getsize(th) < 2_000_000, "thumbnail is under 2 MB")

    # text
    title = spec["title"]
    need(len(title) <= 70, f"title is {len(title)} characters (70 or fewer)")
    p = kit.product(spec)
    name = p["name"] if lang == "en" else p["nameAr"]
    need(title.startswith(name + (" Tutorial:" if lang == "en" else " | شرح:")) or lang == "ar", f'title starts with "{name} Tutorial:"')
    desc = kit.description(spec, tl)
    first = desc.split("\n")[0]
    need(len(first) <= 125, f"the first line of the description is {len(first)} characters (125 or fewer: that is what search shows)")
    ch = kit.chapters(spec, tl)
    need(ch[0][0] == "0:00" and len(ch) >= 3, "chapters start at 0:00 and there are at least 3")
    need(all(x >= 10 for x in kit.chapter_lengths(spec, tl)), "every chapter lasts 10 s or more (YouTube's rule)")
    need(len(spec["tags"]) >= 8 and len(", ".join(spec["tags"])) <= 450, "8 or more tags, under 450 characters together")
    need(len(spec["hashtags"]) == 3, "exactly 3 hashtags (YouTube shows the first 3)")
    need("Powered by Cave" in desc, 'the description carries the "Powered by Cave" line')
    need(any(u.startswith(p["site"]) for _, u in spec["links"]), "the description links the product's website")
    if lang == "ar":
        bad = re.findall(r"Cave POS|Cave Shops|\bCave\b", title + spec["hook"] + spec["learn"])
        need(not bad, "Arabic text uses the Arabic names (كهف, نقطة مبيع كهف, متاجر كهف), never the Latin ones")

    # no prices, plan names or limits: they change, the video stays
    spoken_text = " ".join(x for sc in tl["scenes"] for x in (s["text"] for s in sc["sents"]))
    card_text = " ".join(str(v) for v in spec.get("outro", {}).values()) + " " + " ".join(c["text"] + c["title"] for c in spec.get("cards", []))
    money = re.compile(r"[$€£]\s?\d|\d\s?(?:USD|dollars?|euros?)\b|\b(?:one|two|three|four|five|six|seven|eight|nine|ten|twenty|fifty|hundred)\s+(?:US\s+)?dollars?\b|(?:a|per|each)\s+month\b|\b(?:Pro|Starter|Business|Menu|Multi-branch)\s+plans?\b", re.I)
    chapter_text = " ".join(label for _, label in spec["chapters"])
    # the words price, cost and free are fine for what the screen shows ("its price"), but not in
    # what the video says about the product itself: title, hook, chapters, plan line, outro card
    about = " ".join([spec["title"], spec["hook"], spec["learn"], spec["plan_line"], chapter_text] + [str(v) for v in spec.get("outro", {}).values()])
    found = money.findall(" ".join([about, spoken_text, card_text])) + re.findall(r"\b(?:prices?|pricing|cheap|free|costs?)\b", about, re.I)
    need(not found, "no price, plan name or limit is stated (point to the live plans instead)" + (f": {found[:3]}" if found else ""))

    # words: reading speed and one sentence at a time
    words = sum(len(s["text"].split()) for sc in tl["scenes"] for s in sc["sents"])
    spoken = sum(s["dur"] for sc in tl["scenes"] for s in sc["sents"])
    wps = words / spoken
    need(wps <= 3.3, f"narration pace {wps:.1f} words per second (3.3 or fewer)")
    need(all(len(s["text"].split()) <= 28 for sc in tl["scenes"] for s in sc["sents"]), "every sentence has 28 words or fewer")
    srt = os.path.join(dest, f"captions-{lang}.srt")
    need(os.path.exists(srt) and "-->" in open(srt).read(), "captions file exists")
    need(os.path.exists(os.path.join(dest, "youtube-upload-notes.md")), "upload notes exist")
    need(os.path.exists(os.path.join(dest, "video-record.json")), "admin record exists")
    return problems, notes
