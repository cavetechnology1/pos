"""The upload kit: thumbnail, title, description, chapters, tags, captions, notes.

Every video gets the same kit built from the same templates, so nothing is
written by hand and nothing differs between videos. `write_kit` puts it all in one folder:

  <NN> <slug>/
    <slug>.mp4                  the video
    thumbnail-1280x720.jpg
    captions-<lang>.srt
    youtube-upload-notes.md     title, description, tags, settings, checklist (paste-ready)
    script-<lang>.txt           the narration
"""
import json, os, shutil
from PIL import Image, ImageDraw

from lib.draw import W, H, WHITE, NAVY, LAGOON, TEAL, ss, pill, logo, font, frame, asset, cfg, POS_LOGO_REL
from lib.draw import Mon

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CHANNEL = json.load(open(os.path.join(HERE, "channel.json")))


def product(spec):
    return CHANNEL["products"][spec["product"]]


def mmss(x):
    return f"{int(x // 60)}:{int(x % 60):02d}"


def chapters(spec, tl):
    start = {s["name"]: s["start"] for s in tl["scenes"]}
    rows = [("0:00", spec["chapters"][0][1])]
    rows += [(mmss(start[name]), label) for name, label in spec["chapters"][1:]]
    return rows


def chapter_lengths(spec, tl):
    start = {s["name"]: s["start"] for s in tl["scenes"]}
    marks = [0.0] + [start[n] for n, _ in spec["chapters"][1:]] + [tl["total"]]
    return [marks[i + 1] - marks[i] for i in range(len(marks) - 1)]


def description(spec, tl):
    p = product(spec)
    lines = [spec["hook"], "", spec["learn"], "", "Chapters"]
    lines += [f"{t} {label}" for t, label in chapters(spec, tl)]
    lines += ["", spec["plan_line"], ""]
    lines += [f"{label}: {url}" for label, url in spec["links"]]
    lines += ["", CHANNEL["standardLinksFooter"], "", " ".join(spec["hashtags"])]
    return "\n".join(lines)


def pinned_comment(spec):
    p = product(spec)
    if spec.get("pinned_comment"):
        return spec["pinned_comment"]
    return f"Download {p['name']} and try it: {p['site']}/downloads  |  Questions? Ask here and we will answer."


# ---------------------------------------------------------------- thumbnail
def thumbnail(spec, path):
    """1280x720: the product badge, a big three-line title, a chip, and the screen."""
    t = spec["thumbnail"]
    im = Image.new("RGB", (1280, 720), (4, 114, 131))
    band = Image.new("RGB", (1280, 720), (23, 157, 159))
    mask = Image.new("L", (1280, 720), 0)
    ImageDraw.Draw(mask).polygon([(700, 0), (1280, 0), (1280, 720), (480, 720)], fill=255)
    im.paste(band, (0, 0), mask)
    m = Mon.get(640)
    tmp = Image.new("RGB", (1280, 720))
    tmp.paste(im)
    m.draw(tmp, 600, 150, frame(t["frame"]))
    im = tmp
    d = ImageDraw.Draw(im)
    lg = logo(cfg.product_logo, 62)
    tile = ss((100, 100), lambda dr, k: dr.rounded_rectangle((0, 0, 100 * k - 1, 100 * k - 1), radius=24 * k, fill=WHITE + (255,)))
    im.paste(tile.convert("RGB"), (56, 46), tile.getchannel("A"))
    im.paste(lg, (56 + (100 - lg.width) // 2, 46 + (100 - lg.height) // 2), lg)
    d.text((176, 96), product(spec)["name"], font=font("semi", 38), fill=WHITE, anchor="lm")
    tf = font("hero", 92)
    for i, line in enumerate(t["lines"]):
        d.text((60, 200 + i * 112), line, font=tf, fill=WHITE)
    chip = pill(t["chip"], 30, NAVY, WHITE, None, 28, 12, "semi")
    im.paste(chip.convert("RGB"), (60, 560), chip.getchannel("A"))
    im.convert("RGB").save(path, quality=92)


# ---------------------------------------------------------------- notes and record
def notes(spec, tl, files):
    p = product(spec)
    ch = chapters(spec, tl)
    d = CHANNEL["defaults"]
    pl = next(x for x in CHANNEL["playlists"] if x["id"] == p["playlist"])
    lines = [
        f"# YouTube upload notes - {p['name']}: {spec['title_display']} ({spec['language'].upper()})",
        "",
        "Files in this folder",
        *[f"- {name}  ({what})" for name, what in files],
        "",
        "## Title",
        spec["title"],
        "",
        "## Description (paste as is)",
        description(spec, tl),
        "",
        "## Tags",
        ", ".join(spec["tags"]),
        "",
        "## Pinned comment",
        pinned_comment(spec),
        "",
        "## Settings to pick when uploading",
        f"- Channel: {CHANNEL['name']} (the company channel)",
        f"- Playlist: {pl['name']}",
        f"- Visibility: {d['firstVisibility'].capitalize()} first. Check it on a phone and a TV, then make it Public.",
        f"- Audience: {'Not made for kids' if not d['madeForKids'] else 'Made for kids'}",
        f"- Category: {d['category']}",
        f"- Language: {'English' if spec['language'] == 'en' else 'Arabic'}. Add captions-{spec['language']}.srt under Subtitles.",
        "- Altered or synthetic content: the voice is an AI voice that does not imitate a real person; this is normally answered No, but check YouTube's current wording when you upload.",
        "- End screen: the last 10-20 seconds (the outro is long enough); link the next tutorial in the playlist.",
        "- Cards: link the help article at the moment it is mentioned.",
        "",
        "## Facts the video states (check them when you publish)",
        *[f"- {f}" for f in spec["facts"]],
        "- The shop on screen, Corner Shop, is a demo shop. No real customer data is shown.",
        "",
    ]
    return "\n".join(lines)


def channel_doc():
    """CHANNEL.md, written from channel.json: the channel's name, About text and playlists."""
    c = CHANNEL
    lines = [
        "# The Cave YouTube channel",
        "",
        "Generated from `channel.json` by `python build.py --channel`. Edit `channel.json`, not this file.",
        "",
        "## Identity",
        f"- Name: **{c['name']}** (Arabic: {c['nameAr']}). One company channel; every product is a playlist.",
        f"- Handle, in order of preference: {', '.join(c['handleOptions'])}",
        f"- Owner: {c['owner']}",
        f"- Category: {c['defaults']['category']}. Made for kids: {'yes' if c['defaults']['madeForKids'] else 'no'}. First visibility: {c['defaults']['firstVisibility']}.",
        "",
        "## About (English)",
        "",
        "```",
        c["about"]["en"],
        "```",
        "",
        "## About (Arabic)",
        "",
        "```",
        c["about"]["ar"],
        "```",
        "",
        "## Playlists",
    ]
    for p in c["playlists"]:
        lines += ["", f"### {p['name']} ({p['nameAr']})", "", p["description"], "", p["descriptionAr"]]
    lines += [
        "",
        "## Set up the channel (once)",
        "1. A company Google account, on the company domain, with two-step verification.",
        "2. Create the channel as a brand account named Cave; add the Arabic name under Customization > Basic info.",
        "3. Claim the first free handle in the list above.",
        "4. Profile picture (the Cave mark on teal) and banner.",
        "5. Paste the About text in English and Arabic and add the three website links.",
        "6. Create the playlists above and paste each description.",
        "7. Verify the channel by phone (custom thumbnails, long videos).",
        "8. Add the team as Managers in YouTube Studio (never share the password).",
        "9. Upload the first video as Unlisted, check it on a phone and a TV, then make it Public.",
        "",
    ]
    return "\n".join(lines)


def write_kit(spec, tl, out, dest):
    os.makedirs(dest, exist_ok=True)
    slug, lang = spec["slug"], spec["language"]
    files = [
        (f"{slug}.mp4", f"{round(tl['total'])} s, 1920x1080, 30 fps, H.264 + AAC, about -16 LUFS: voice, soft music and small sound cues"),
        (f"{slug}-voice-only.mp4", "the same video with the voice only (no music or cues), if you prefer it"),
        ("thumbnail-1280x720.jpg", "upload as the custom thumbnail"),
        (f"captions-{lang}.srt", "upload as subtitles"),
        (f"script-{lang}.txt", "the narration, if you want to record your own voice"),
    ]
    shutil.copy(os.path.join(out, "video.mp4"), os.path.join(dest, f"{slug}.mp4"))
    nm = os.path.join(out, "video-no-music.mp4")
    if os.path.exists(nm):
        shutil.copy(nm, os.path.join(dest, f"{slug}-voice-only.mp4"))
    shutil.copy(os.path.join(out, "captions.srt"), os.path.join(dest, f"captions-{lang}.srt"))
    thumbnail(spec, os.path.join(dest, "thumbnail-1280x720.jpg"))
    open(os.path.join(dest, f"script-{lang}.txt"), "w").write(
        "\n\n".join(" ".join(spec["narration"][n]) for n in spec["order"]) + "\n")
    open(os.path.join(dest, "youtube-upload-notes.md"), "w").write(notes(spec, tl, files))
    return dest
