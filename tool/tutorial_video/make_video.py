"""Draws the customer display tutorial from the real screens and the timeline.

  python make_video.py still  <seconds> out.png
  python make_video.py render out.mp4
  python make_video.py thumb  out.png
"""
import json, math, os, subprocess, sys
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
import numpy as np
import imageio_ffmpeg

HERE = os.path.dirname(os.path.abspath(__file__))
POS = os.environ.get("POS_DIR") or os.path.abspath(os.path.join(HERE, "..", ".."))
FRAMES = os.environ.get("TUTORIAL_FRAMES") or f"{HERE}/frames"
W, H, FPS = 1920, 1080, 30
TL = json.load(open(f"{HERE}/timeline.json"))
SC = {s["name"]: s for s in TL["scenes"]}

BG = (248, 248, 248)
NAVY = (24, 38, 67)
LAGOON = (4, 114, 131)
TEAL = (23, 157, 159)
SOFT = (221, 244, 238)
MUTED = (82, 92, 114)
BORDER = (217, 222, 230)
WHITE = (255, 255, 255)
BEZEL = (27, 39, 64)

# ---------------------------------------------------------------- basics
def ease(x):
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x)


def lerp(a, b, x):
    return a + (b - a) * x


@lru_cache(maxsize=None)
def font(name, size):
    files = {
        "hero": f"{POS}/assets/fonts/Hero.otf",
        "light": f"{POS}/assets/fonts/Poppins-Light.ttf",
        "reg": f"{POS}/assets/fonts/Poppins-Regular.ttf",
        "med": f"{POS}/assets/fonts/Poppins-Medium.ttf",
        "semi": f"{POS}/assets/fonts/Poppins-SemiBold.ttf",
        "bold": f"{POS}/assets/fonts/Poppins-Bold.ttf",
        "icons": os.environ.get("FLUTTER_ROOT", "/opt/homebrew/Caskroom/flutter/3.29.3/flutter") + "/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf",
    }
    return ImageFont.truetype(files[name], size)


@lru_cache(maxsize=None)
def frame(name):
    return Image.open(f"{FRAMES}/{name}-en.png").convert("RGB")


@lru_cache(maxsize=None)
def logo(name, h):
    im = Image.open(name).convert("RGBA")
    im = im.crop(im.getbbox())
    return im.resize((round(im.width * h / im.height), h), Image.LANCZOS)


POS_LOGO = f"{POS}/assets/images/cave_pos_logo.png"
CAVE_MARK = f"{POS}/website/assets/Cave-Logo.png"


def ss(size, draw_fn, k=3):
    """A supersampled RGBA tile: draw_fn(draw, k) then shrink, for smooth edges."""
    im = Image.new("RGBA", (size[0] * k, size[1] * k), (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(im), k)
    return im.resize(size, Image.LANCZOS)


def put(base, img, xy, alpha=1.0):
    """Paste an RGBA image onto the RGB base with an opacity."""
    if alpha <= 0:
        return
    x, y = int(round(xy[0])), int(round(xy[1]))
    a = img.getchannel("A")
    if alpha < 1:
        a = a.point(lambda v: int(v * alpha))
    base.paste(img.convert("RGB"), (x, y), a)


def appear(t, t0, dur=0.55):
    p = ease((t - t0) / dur)
    return p, (1 - p) * 26  # opacity, rise in pixels


# ---------------------------------------------------------------- pieces
@lru_cache(maxsize=None)
def pill(text, size=26, fg=NAVY, bg=WHITE, border=BORDER, padx=26, pady=13, weight="med", icon=None):
    f = font(weight, size)
    tw = f.getlength(text)
    iw = (size + 14) if icon else 0
    w, h = round(tw + 2 * padx + iw), round(size * 1.25 + 2 * pady)

    def fn(d, k):
        d.rounded_rectangle((0, 0, w * k - 1, h * k - 1), radius=h * k // 2, fill=bg + (255,), outline=(border + (255,)) if border else None, width=2 * k)
    im = ss((w, h), fn)
    d = ImageDraw.Draw(im)
    x = padx
    if icon:
        d.text((x, h / 2), icon, font=font("icons", size + 4), fill=fg + (255,), anchor="lm")
        x += iw
    d.text((x, h / 2 + 1), text, font=f, fill=fg + (255,), anchor="lm")
    return im


@lru_cache(maxsize=None)
def numbadge(n, d_=52):
    def fn(d, k):
        d.ellipse((0, 0, d_ * k - 1, d_ * k - 1), fill=TEAL + (255,), outline=WHITE + (255,), width=4 * k)
    im = ss((d_, d_), fn)
    ImageDraw.Draw(im).text((d_ / 2, d_ / 2 + 1), str(n), font=font("bold", 26), fill=NAVY + (255,), anchor="mm")
    return im


@lru_cache(maxsize=None)
def shadow(w, h, r, blur=34, alpha=60, dy=18):
    pad = blur * 3
    im = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
    ImageDraw.Draw(im).rounded_rectangle((pad, pad + dy, pad + w, pad + h + dy), radius=r, fill=(15, 25, 50, alpha))
    return im.filter(ImageFilter.GaussianBlur(blur)), pad


class Mon:
    """A monitor with a stand; the picture is put in its screen."""
    cache = {}

    def __init__(self, sw):
        self.sw = sw
        self.sh = round(sw * 9 / 16)
        self.b = max(10, round(sw * 0.016))
        self.r = round(sw * 0.026)
        self.w, self.h = sw + 2 * self.b, self.sh + 2 * self.b
        self.neck = round(sw * 0.07)
        self.base = round(sw * 0.012)
        self.total_h = self.h + self.neck + self.base
        w, h, b, r = self.w, self.h, self.b, self.r

        def fn(d, k):
            d.rounded_rectangle((0, 0, w * k - 1, h * k - 1), radius=r * k, fill=BEZEL + (255,))
            # the screen opening
            d.rounded_rectangle((b * k, b * k, (w - b) * k - 1, (h - b) * k - 1), radius=(r - b // 2) * k, fill=(0, 0, 0, 0))
        # drawing a transparent hole needs the alpha to be replaced, not blended
        im = Image.new("RGBA", (w * 3, self.total_h * 3), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        k = 3
        d.rounded_rectangle((0, 0, w * k - 1, h * k - 1), radius=r * k, fill=BEZEL + (255,))
        hole = Image.new("L", im.size, 255)
        ImageDraw.Draw(hole).rounded_rectangle((b * k, b * k, (w - b) * k - 1, (h - b) * k - 1), radius=(r - b // 2) * k, fill=0)
        im.putalpha(ImageChops.multiply(im.getchannel("A"), hole))
        d = ImageDraw.Draw(im)
        nw = round(sw * 0.12)
        d.polygon([((w - nw) // 2 * k, (h - 2) * k), ((w + nw) // 2 * k, (h - 2) * k), ((w + nw * 1.25) // 2 * k, (h + self.neck) * k), ((w - nw * 1.25) // 2 * k, (h + self.neck) * k)], fill=(44, 56, 84, 255))
        bw = round(sw * 0.34)
        d.rounded_rectangle(((w - bw) // 2 * k, (h + self.neck) * k, (w + bw) // 2 * k, (h + self.neck + self.base) * k), radius=self.base * k // 2, fill=BEZEL + (255,))
        self.frame = im.resize((w, self.total_h), Image.LANCZOS)
        mask = Image.new("L", (sw * 3, self.sh * 3), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw * 3 - 1, self.sh * 3 - 1), radius=(r - b // 2) * 3, fill=255)
        self.mask = mask.resize((sw, self.sh), Image.LANCZOS)
        self.shadow, self.pad = shadow(w, self.total_h - self.neck // 2, r)

    @classmethod
    def get(cls, sw):
        if sw not in cls.cache:
            cls.cache[sw] = cls(sw)
        return cls.cache[sw]

    def draw(self, base, x, y, content, alpha=1.0, dy=0):
        """content: an RGB image (any size) or a colour tuple."""
        y = y + dy
        sh_img, pad = self.shadow, self.pad
        put(base, sh_img, (x - pad, y - pad), alpha)
        if isinstance(content, tuple):
            screen = Image.new("RGB", (self.sw, self.sh), content)
        else:
            screen = fit(content, self.sw, self.sh)
        layer = Image.new("RGBA", (self.w, self.total_h), (0, 0, 0, 0))
        layer.paste(screen.convert("RGBA"), (self.b, self.b), self.mask)
        layer.alpha_composite(self.frame)
        put(base, layer, (x, y), alpha)

    def screen_xy(self, x, y):
        return x + self.b, y + self.b


_fit_cache = {}


def fit(img, w, h):
    key = (id(img), w, h)
    if key not in _fit_cache:
        _fit_cache[key] = img.resize((w, h), Image.LANCZOS)
    return _fit_cache[key]


def mix(a, b, x):
    return a if x <= 0 else b if x >= 1 else Image.blend(a, b, x)


def seq(names, times, t):
    """The picture for a time: names change at the given times (a short dissolve)."""
    cur = 0
    for i, ts in enumerate(times):
        if t >= ts:
            cur = i
    nxt = cur + 1
    if nxt < len(names) and t >= times[nxt] - 0.001:
        pass
    img = frame(names[cur])
    if cur > 0:
        x = (t - times[cur]) / 0.28
        if x < 1:
            img = mix(frame(names[cur - 1]), img, ease(x))
    return img


def arrow_chip(base, cx, cy, t, alpha=1.0):
    d = 76
    pulse = 1 + 0.06 * math.sin(t * 5)
    s = round(d * pulse)
    im = ss((s, s), lambda dr, k: dr.ellipse((0, 0, s * k - 1, s * k - 1), fill=TEAL + (255,)))
    dr = ImageDraw.Draw(im)
    c = s / 2
    dr.line([(c - 15, c), (c + 13, c)], fill=WHITE + (255,), width=5)
    dr.line([(c + 3, c - 11), (c + 14, c), (c + 3, c + 11)], fill=WHITE + (255,), width=5, joint="curve")
    put(base, im, (cx - s / 2, cy - s / 2), alpha)


def ring(base, x0, y0, x1, y1, t, alpha=1.0, pad=10, radius=18):
    """A pulsing highlight around a rectangle (screen coordinates)."""
    pulse = (math.sin(t * 5.2) + 1) / 2
    grow = 4 + 8 * pulse
    w, h = int(x1 - x0 + 2 * (pad + grow)), int(y1 - y0 + 2 * (pad + grow))
    if w <= 0 or h <= 0:
        return
    im = ss((w, h), lambda d, k: d.rounded_rectangle((0, 0, w * k - 1, h * k - 1), radius=(radius + grow) * k, outline=TEAL + (255,), width=6 * k))
    put(base, im, (x0 - pad - grow, y0 - pad - grow), alpha * (0.75 + 0.25 * (1 - pulse)))


def center_text(d, xy, text, f, fill, anchor="mm"):
    d.text(xy, text, font=f, fill=fill, anchor=anchor)


def header(base, t, step, title, sub=None):
    p, dy = appear(t, 0.45)
    d = ImageDraw.Draw(base)
    if step:
        put(base, pill(step, 24, WHITE, LAGOON, None, 22, 8, "semi"), (96, 62 + dy), p)
    tl = font("semi", 56)
    layer = Image.new("RGBA", (1500, 90), (0, 0, 0, 0))
    ImageDraw.Draw(layer).text((0, 0), title, font=tl, fill=NAVY + (255,))
    put(base, layer, (96, 118 + dy), p)
    if sub:
        p2, dy2 = appear(t, 0.7)
        l2 = Image.new("RGBA", (1700, 50), (0, 0, 0, 0))
        ImageDraw.Draw(l2).text((0, 0), sub, font=font("reg", 28), fill=MUTED + (255,))
        put(base, l2, (96, 196 + dy2), p2)


def footer(base, T):
    d = ImageDraw.Draw(base)
    lg = logo(POS_LOGO, 40)
    put(base, lg, (96, H - 40 - 34))
    d.text((96 + lg.width + 14, H - 54), "Cave POS  ·  Customer display tutorial", font=font("med", 22), fill=MUTED, anchor="lm")
    # a thin progress line at the very bottom
    d.rectangle((0, H - 6, round(W * T / TL["total"]), H), fill=TEAL)


def chip(base, text, cx, y, t, t0, **kw):
    p, dy = appear(t, t0, 0.5)
    im = pill(text, **kw)
    put(base, im, (cx - im.width / 2, y + dy), p)


def sent(S, i):
    s = S["sents"][i]
    return s["start"], s["start"] + s["dur"]


# ---------------------------------------------------------------- scenes
def sc_intro(base, t, S):
    d = ImageDraw.Draw(base)
    p, dy = appear(t, 0.2, 0.7)
    lg = logo(POS_LOGO, 150)
    put(base, lg, (W / 2 - lg.width / 2, 130 + dy), p)
    p, dy = appear(t, 0.5, 0.7)
    l = Image.new("RGBA", (1400, 150), (0, 0, 0, 0))
    ImageDraw.Draw(l).text((700, 75), "Customer display", font=font("hero", 112), fill=NAVY + (255,), anchor="mm")
    put(base, l, (W / 2 - 700, 320 + dy), p)
    p, dy = appear(t, 0.9, 0.7)
    l = Image.new("RGBA", (1500, 60), (0, 0, 0, 0))
    ImageDraw.Draw(l).text((750, 30), "Show your customers their order on a second screen", font=font("light", 38), fill=MUTED + (255,), anchor="mm")
    put(base, l, (W / 2 - 750, 484 + dy), p)
    sw = 430
    m = Mon.get(sw)
    gap = 90
    x0 = W / 2 - (2 * m.w + gap) / 2
    p, dy = appear(t, 1.2, 0.8)
    m.draw(base, x0, 640 + dy, frame("till-4"), p)
    p, dy = appear(t, 1.5, 0.8)
    m.draw(base, x0 + m.w + gap, 640 + dy, frame("display-sell-4"), p)
    arrow_chip(base, W / 2, 640 + m.h / 2, t, appear(t, 1.9)[0])


def sc_what(base, t, S):
    header(base, t, "OVERVIEW", "A screen that faces your customer", "They see each item, its price and the total, live.")
    sw = 780
    m = Mon.get(sw)
    gap = 110
    x0 = W / 2 - (2 * m.w + gap) / 2
    y = 330
    s2a, s2b = sent(S, 1)
    # the customer's screen starts at the welcome screen, then the sale appears
    p, dy = appear(t, 0.9, 0.8)
    names = ["display-idle", "display-sell-1", "display-sell-2", "display-sell-3", "display-sell-4"]
    step = (s2b - s2a) / 4.2
    times = [0] + [s2a + 0.2 + i * step for i in range(4)]
    till = ["till-0", "till-1", "till-2", "till-3", "till-4"]
    tl_img = seq(till, times, t)
    m.draw(base, x0, y + dy, tl_img, p)
    m.draw(base, x0 + m.w + gap, y + dy, seq(names, times, t), appear(t, 1.2, 0.8)[0])
    arrow_chip(base, W / 2, y + m.h / 2, t, appear(t, 1.8)[0])
    chip(base, "Your till", x0 + m.w / 2, 900, t, 1.4, icon="")  # point_of_sale-like glyph
    chip(base, "Customer's screen", x0 + m.w + gap + m.w / 2, 900, t, 1.6, icon="")


def sc_connect(base, t, S):
    header(base, t, "STEP 1", "Connect a second screen", "Any monitor or TV will do. Set it to extend your desktop.")
    sw = 700
    m = Mon.get(sw)
    gap = 220
    x0 = W / 2 - (2 * m.w + gap) / 2
    y = 330
    p, dy = appear(t, 0.9, 0.8)
    m.draw(base, x0, y + dy, frame("till-4"), p)
    # the second screen: dark until the cable is plugged, then it lights up
    s1a, s1b = sent(S, 0)
    plug_start, plug_end = s1a + 1.3, s1a + 3.0
    light = ease((t - plug_end) / 0.6)
    right = mix(Image.new("RGB", (16, 9), (14, 22, 38)).resize((1920, 1080)), frame("display-idle"), light)
    m.draw(base, x0 + m.w + gap, y + dy, right, appear(t, 1.1, 0.8)[0])
    # the cable runs under the stands from one monitor to the other
    cx1, cx2 = x0 + m.w / 2, x0 + m.w + gap + m.w / 2
    by = y + m.total_h + 4
    pts = [(cx1, by), (cx1, by + 62), (cx2, by + 62), (cx2, by)]
    prog = ease((t - plug_start) / (plug_end - plug_start))
    total_len = sum(math.dist(pts[i], pts[i + 1]) for i in range(3))
    drawn = prog * total_len
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    acc = 0.0
    for i in range(3):
        seg = math.dist(pts[i], pts[i + 1])
        take = min(max(drawn - acc, 0), seg)
        if take > 0:
            a, b = pts[i], pts[i + 1]
            e = (a[0] + (b[0] - a[0]) * take / seg, a[1] + (b[1] - a[1]) * take / seg)
            ld.line([a, e], fill=TEAL + (255,), width=12)
            ld.ellipse((a[0] - 6, a[1] - 6, a[0] + 6, a[1] + 6), fill=TEAL + (255,))
            ld.ellipse((e[0] - 6, e[1] - 6, e[0] + 6, e[1] + 6), fill=TEAL + (255,))
        acc += seg
    base.paste(layer.convert("RGB"), (0, 0), layer.getchannel("A"))
    s2a, s2b = sent(S, 1)
    chip(base, "Extend these displays", W / 2 - 270, 905, t, s2a + 0.1, fg=WHITE, bg=LAGOON, border=None, weight="semi", icon="")
    chip(base, "Not Mirror", W / 2 + 230, 905, t, s2a + 0.5, fg=MUTED, icon="")


def mapper(view, win):
    vx, vy, vw = view
    wx, wy, ww, wh = win
    k = ww / vw
    return lambda x, y: (wx + (x - vx) * k, wy + (y - vy) * k), k


def sc_settings(base, t, S):
    header(base, t, "STEP 2", "Turn it on in Settings", "Settings  >  Customer display")
    d = ImageDraw.Draw(base)
    win = (130, 262, 1660, 690)  # x, y, w, h of the window
    a0, a1 = sent(S, 0)
    b0, b1 = sent(S, 1)
    c0, c1 = sent(S, 2)
    # camera keys: (time, x0, y0, width)
    keys = [
        (0.0, 0, 0, 1920),
        (a0 + 0.9, 250, 500, 1000),
        (b0 - 0.2, 250, 500, 1000),
        (b0 + 0.9, 740, 158, 1120),
        (c0 - 0.1, 740, 158, 1120),
        (c0 + 0.9, 740, 620, 1120),
        (c0 + (c1 - c0) * 0.55, 740, 620, 1120),
        (c0 + (c1 - c0) * 0.55 + 1.0, 740, 158, 1120),
    ]
    def cam(t):
        if t <= keys[0][0]:
            return keys[0][1:]
        for i in range(1, len(keys)):
            if t <= keys[i][0]:
                a, b = keys[i - 1], keys[i]
                x = ease((t - a[0]) / (b[0] - a[0]))
                return tuple(lerp(a[j], b[j], x) for j in (1, 2, 3))
        return keys[-1][1:]
    vx, vy, vw = cam(t)
    vh = vw * win[3] / win[2]
    flip = ease((t - (b0 + 1.7)) / 0.35)
    src = mix(frame("settings-off"), frame("settings-on"), flip)
    box = (vx, vy, vx + vw, vy + vh)
    view = src.transform((win[2], win[3]), Image.EXTENT, box, Image.BICUBIC)
    # window chrome: shadow, rounded clip
    sh, pad = shadow(win[2], win[3], 26)
    put(base, sh, (win[0] - pad, win[1] - pad), min(1, appear(t, 0.6)[0]))
    mask = ss((win[2], win[3]), lambda dr, k: dr.rounded_rectangle((0, 0, win[2] * k - 1, win[3] * k - 1), radius=26 * k, fill=(255, 255, 255, 255))).getchannel("A")
    pa = appear(t, 0.6)[0]
    layer = view.convert("RGBA")
    layer.putalpha(mask)
    put(base, layer, (win[0], win[1]), pa)
    mp, k = mapper((vx, vy, vw), win)
    # highlights and labels (in the settings picture's own coordinates)
    def inside(x0, y0, x1, y1):
        px0, py0 = mp(x0, y0)
        px1, py1 = mp(x1, y1)
        return px0 >= win[0] - 4 and py0 >= win[1] - 4 and px1 <= win[0] + win[2] + 4 and py1 <= win[1] + win[3] + 4
    clip = Image.new("L", (W, H), 0)
    ImageDraw.Draw(clip).rounded_rectangle((win[0], win[1], win[0] + win[2], win[1] + win[3]), radius=26, fill=255)
    over = Image.new("RGB", (W, H))
    over.paste(base)
    # nav item "Customer display"
    if a0 + 0.3 < t < b0 + 0.6:
        al = ease((t - (a0 + 0.3)) / 0.3) * (1 - ease((t - (b0 + 0.2)) / 0.4))
        x0, y0 = mp(344, 700)
        x1, y1 = mp(656, 768)
        ring(over, x0, y0, x1, y1, t, al)
    # the toggle
    if b0 + 0.9 < t < c0 + 0.4:
        al = ease((t - (b0 + 0.9)) / 0.3) * (1 - ease((t - (c0 - 0.2)) / 0.5))
        x0, y0 = mp(1688, 268)
        x1, y1 = mp(1782, 336)
        ring(over, x0, y0, x1, y1, t, al, pad=8, radius=24)
    # welcome message fields
    if c0 + 0.9 < t < c0 + (c1 - c0) * 0.55 + 0.3:
        al = ease((t - (c0 + 0.9)) / 0.3) * (1 - ease((t - (c0 + (c1 - c0) * 0.55 - 0.1)) / 0.4))
        x0, y0 = mp(800, 895)
        x1, y1 = mp(1778, 962)
        ring(over, x0, y0, x1, y1, t, al, pad=6, radius=14)
    # the sample-sale button
    if t > c0 + (c1 - c0) * 0.55 + 1.0:
        al = ease((t - (c0 + (c1 - c0) * 0.55 + 1.0)) / 0.3)
        x0, y0 = mp(1076, 512)
        x1, y1 = mp(1354, 570)
        ring(over, x0, y0, x1, y1, t, al, pad=6, radius=14)
    base.paste(over, (0, 0), clip.point(lambda v: v))
    # step chips under the window
    lbl = [("Show on a second monitor", b0 + 0.9, ""), ("Add a welcome message", c0 + 0.9, ""), ("Try  Show a sample sale", c0 + (c1 - c0) * 0.55 + 1.0, "")]
    cur = None
    for text, ts, ic in lbl:
        if t >= ts:
            cur = (text, ts, ic)
    nav = ("Settings  >  Customer display", a0 + 0.3, "")
    show = cur or (nav if t >= nav[1] else None)
    if show:
        text, ts, ic = show
        p, dy = appear(t, ts, 0.4)
        im = pill(text, 26, WHITE, LAGOON, None, 26, 11, "semi", ic)
        put(base, im, (win[0] + win[2] - im.width, win[1] + win[3] + 26 + dy), p)


def two_screens(base, t, S, left, right, y=330, sw=800, gap=110):
    m = Mon.get(sw)
    x0 = W / 2 - (2 * m.w + gap) / 2
    p, dy = appear(t, 0.8, 0.8)
    m.draw(base, x0, y + dy, left, p)
    m.draw(base, x0 + m.w + gap, y + dy, right, appear(t, 1.1, 0.8)[0])
    arrow_chip(base, W / 2, y + m.h / 2, t, appear(t, 1.6)[0])
    return m, x0, y, gap


def sc_sell(base, t, S):
    header(base, t, "STEP 3", "Sell as usual", "Every item appears on the customer's screen right away.")
    a0, a1 = sent(S, 0)
    b0, b1 = sent(S, 1)
    c0, c1 = sent(S, 2)
    # the customer's screen is the big one; the till sits beside it
    big, small = Mon.get(900), Mon.get(540)
    xb, yb = 110, 290
    xs, ys = W - 110 - small.w, 372
    times = [0] + [b0 + 0.1 + i * (b1 - b0 - 0.6) / 4 for i in range(4)]
    till = seq(["till-0", "till-1", "till-2", "till-3", "till-4"], times, t)
    disp = seq(["display-idle", "display-sell-1", "display-sell-2", "display-sell-3", "display-sell-4"], times, t)
    p, dy = appear(t, 0.8, 0.8)
    big.draw(base, xb, yb + dy, disp, p)
    small.draw(base, xs, ys + dy, till, appear(t, 1.0, 0.8)[0])
    chip(base, "Customer's screen", xb + big.w / 2, yb + big.total_h + 22, t, 1.4, icon="")
    chip(base, "Your till", xs + small.w / 2, ys + small.total_h + 24, t, 1.6, icon="")
    # arrow between them
    arrow_chip(base, (xb + big.w + xs) / 2, yb + big.h / 2 + 30, t, appear(t, 1.8)[0])
    # call-outs on the customer's screen once there are items
    sc_ = big.sw / 1920
    ox, oy = big.screen_xy(xb, yb)
    if t > times[3] + 0.8:
        chip(base, "Picture, quantity, price", ox + 640 * sc_, oy + 800 * sc_, t, times[3] + 0.8, size=24, fg=WHITE, bg=LAGOON, border=None, weight="semi", padx=22, pady=10)
    if t > c0 + 0.1:
        chip(base, "The total keeps up", ox + 1544 * sc_, oy + 805 * sc_, t, c0 + 0.1, size=24, fg=WHITE, bg=LAGOON, border=None, weight="semi", padx=22, pady=10)


def sc_pay(base, t, S):
    header(base, t, "STEP 4", "Take the payment", "The customer sees the amount, what they paid, and the change.")
    a0, a1 = sent(S, 0)
    typed = t > a0 + 3.2
    # the amount is typed on the till; the customer's screen follows
    till = frame("till-checkout")
    disp = frame("display-paying") if typed else frame("display-sell-4")
    if t > a0 + 3.2:
        disp = mix(frame("display-sell-4"), frame("display-paying"), ease((t - (a0 + 3.2)) / 0.35))
    m, x0, y, gap = two_screens(base, t, S, till, disp, y=320, sw=800)
    chip(base, "Cashier types the amount", x0 + m.w / 2, y + m.total_h + 26, t, 1.4, icon="")
    chip(base, "Customer sees the change", x0 + m.w + gap + m.w / 2, y + m.total_h + 26, t, 1.6, icon="")
    if typed:
        sc_ = m.sw / 1920
        ox, oy = m.screen_xy(x0 + m.w + gap, y)
        al = ease((t - (a0 + 3.8)) / 0.4)
        ring(base, ox + 1015 * sc_, oy + 640 * sc_, ox + 1480 * sc_, oy + 805 * sc_, t, al, pad=6, radius=16)


def callout(base, text, px, py, side, t, t0, dist=150):
    """A label with a short line to the point (px, py), on its left or right."""
    p, dy = appear(t, t0, 0.5)
    im = pill(text, 24, WHITE, LAGOON, None, 22, 10, "semi")
    if side == "left":
        x1 = px - dist
        lx0, lx1 = x1, px - 6
        ix = x1 - im.width
    else:
        x1 = px + dist
        lx0, lx1 = px + 6, x1
        ix = x1
    iy = py - im.height / 2
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.line([(lx0, py), (lx1, py)], fill=LAGOON + (255,), width=4)
    ld.ellipse((px - 7, py - 7, px + 7, py + 7), fill=LAGOON + (255,))
    a = layer.getchannel("A").point(lambda v: int(v * p))
    base.paste(layer.convert("RGB"), (0, 0), a)
    put(base, im, (ix, iy + dy), p)


def sc_thanks(base, t, S):
    header(base, t, "STEP 5", "A thank you for every sale", "Then it returns to your welcome screen by itself.")
    a0, a1 = sent(S, 0)
    b0, b1 = sent(S, 1)
    m = Mon.get(940)
    x, y = W / 2 - m.w / 2, 275
    p, dy = appear(t, 0.8, 0.8)
    base_img = frame("display-thanks")
    welcome = frame("display-idle")
    img = mix(base_img, welcome, ease((t - (b0 + 0.5)) / 0.6)) if t > b0 + 0.5 else base_img
    m.draw(base, x, y + dy, img, p)
    k = m.sw / 1920
    ox, oy = m.screen_xy(x, y)
    if t < b0 + 0.5:
        callout(base, "Change", ox + 676 * k, oy + 708 * k, "left", t, a0 + 1.6)
        callout(base, "Receipt number", ox + 546 * k, oy + 838 * k, "left", t, a0 + 3.2)
        callout(base, "Rate the visit", ox + 1372 * k, oy + 540 * k, "right", t, a0 + 5.2)


def sc_good(base, t, S):
    header(base, t, "GOOD TO KNOW", "Made for the counter")
    a0, a1 = sent(S, 0)
    b0, b1 = sent(S, 1)
    cards = [
        ("", "Private by design", "Never shows your costs, your stock or other customers.", a0 + 0.2),
        ("", "English and Arabic", "It follows your language, or you choose one for the screen.", b0 + 0.1),
        ("", "Tablet or phone too", "Use any device on your Wi-Fi: open the address, type the code.", b0 + (b1 - b0) * 0.55),
    ]
    cw, ch_, gap = 540, 440, 48
    x0 = W / 2 - (3 * cw + 2 * gap) / 2
    for i, (ic, title, text, ts) in enumerate(cards):
        p, dy = appear(t, ts, 0.6)
        card = card_img(ic, title, text, cw, ch_)
        put(base, card, (x0 + i * (cw + gap), 310 + dy), p)


@lru_cache(maxsize=None)
def card_img(ic, title, text, w, h):
    sh, pad = shadow(w, h, 24, blur=20, alpha=34, dy=10)
    im = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
    im.alpha_composite(sh)
    body = ss((w, h), lambda d, k: d.rounded_rectangle((0, 0, w * k - 1, h * k - 1), radius=24 * k, fill=WHITE + (255,), outline=BORDER + (255,), width=2 * k))
    im.alpha_composite(body, (pad, pad))
    d = ImageDraw.Draw(im)
    circ = ss((104, 104), lambda dr, k: dr.ellipse((0, 0, 104 * k - 1, 104 * k - 1), fill=SOFT + (255,)))
    im.alpha_composite(circ, (pad + 40, pad + 44))
    d.text((pad + 92, pad + 96), ic, font=font("icons", 56), fill=LAGOON + (255,), anchor="mm")
    d.text((pad + 40, pad + 190), title, font=font("semi", 34), fill=NAVY + (255,))
    # wrapped text
    words, line, y = text.split(), "", pad + 250
    f = font("reg", 27)
    for wd in words:
        trial = (line + " " + wd).strip()
        if f.getlength(trial) > w - 80:
            d.text((pad + 40, y), line, font=f, fill=MUTED + (255,))
            y += 40
            line = wd
        else:
            line = trial
    d.text((pad + 40, y), line, font=f, fill=MUTED + (255,))
    return im


def sc_outro(base, t, S):
    # cards are drawn with their own shadow padding: card_img returns padded tiles
    d = ImageDraw.Draw(base)
    p, dy = appear(t, 0.2, 0.7)
    lg = logo(POS_LOGO, 130)
    put(base, lg, (W / 2 - lg.width / 2, 120 + dy), p)
    p, dy = appear(t, 0.5, 0.7)
    l = Image.new("RGBA", (1400, 130), (0, 0, 0, 0))
    ImageDraw.Draw(l).text((700, 65), "Customer display", font=font("hero", 96), fill=NAVY + (255,), anchor="mm")
    put(base, l, (W / 2 - 700, 285 + dy), p)
    a0, a1 = sent(S, 0)
    b0, b1 = sent(S, 1)
    p, dy = appear(t, a0 + 0.2, 0.6)
    im = plan_card()
    put(base, im, (W / 2 - im.width / 2, 450 + dy), p)
    p, dy = appear(t, b0 + 0.2, 0.6)
    u = pill("pos.cave.technology", 44, LAGOON, SOFT, None, 44, 18, "semi", "")
    put(base, u, (W / 2 - u.width / 2, 800 + dy), p)
    p, dy = appear(t, b0 + 1.0, 0.6)
    cm = logo(CAVE_MARK, 30)
    f = font("reg", 26)
    f2 = font("semi", 26)
    tw1, tw2 = f.getlength("Powered by"), f2.getlength("Cave")
    total = tw1 + 10 + cm.width + 8 + tw2
    x = W / 2 - total / 2
    lay = Image.new("RGBA", (int(total) + 10, 40), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    ld.text((0, 20), "Powered by", font=f, fill=MUTED + (255,), anchor="lm")
    lay.alpha_composite(cm, (int(tw1 + 10), 5))
    ld.text((tw1 + 10 + cm.width + 8, 20), "Cave", font=f2, fill=MUTED + (255,), anchor="lm")
    put(base, lay, (x, 935 + dy), p)


@lru_cache(maxsize=None)
def plan_card():
    w, h = 1180, 300
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    body = ss((w, h), lambda d, k: d.rounded_rectangle((0, 0, w * k - 1, h * k - 1), radius=26 * k, fill=WHITE + (255,), outline=BORDER + (255,), width=2 * k))
    im.alpha_composite(body)
    d = ImageDraw.Draw(im)
    d.text((w / 2, 70), "Included in the POS, Pro and Multi-branch plans", font=font("semi", 38), fill=NAVY + (255,), anchor="mm")
    d.text((w / 2, 134), "or add it to any plan", font=font("reg", 32), fill=MUTED + (255,), anchor="mm")
    pr = pill("$3 a month", 36, WHITE, LAGOON, None, 34, 12, "semi")
    im.alpha_composite(pr, (w // 2 - pr.width // 2, 188))
    return im


SCENES = {"intro": sc_intro, "what": sc_what, "connect": sc_connect, "settings": sc_settings, "sell": sc_sell,
          "pay": sc_pay, "thanks": sc_thanks, "good": sc_good, "outro": sc_outro}


def render_scene(name, T):
    S = SC[name]
    base = Image.new("RGB", (W, H), BG)
    SCENES[name](base, T - S["start"], S)
    return base


def render(T):
    active = [s for s in TL["scenes"] if s["start"] <= T < s["start"] + s["dur"]]
    if not active:
        active = [TL["scenes"][-1]]
    img = render_scene(active[0]["name"], T)
    if len(active) > 1:
        # the incoming scene dissolves in over the outgoing one
        inc = active[-1]
        a = ease((T - inc["start"]) / TL["overlap"])
        img = Image.blend(img, render_scene(inc["name"], T), a) if a < 1 else render_scene(inc["name"], T)
    footer(img, T)
    return img


def thumb(path):
    im = Image.new("RGB", (1280, 720), (4, 114, 131))
    d = ImageDraw.Draw(im)
    # a soft lighter band
    band = Image.new("RGB", (1280, 720), (23, 157, 159))
    mask = Image.new("L", (1280, 720), 0)
    ImageDraw.Draw(mask).polygon([(700, 0), (1280, 0), (1280, 720), (480, 720)], fill=255)
    im.paste(band, (0, 0), mask)
    m = Mon.get(640)
    # the monitor at 1280 wide scale
    tmp = Image.new("RGB", (1280, 720), (0, 0, 0))
    tmp.paste(im)
    m.draw(tmp, 600, 150, frame("display-sell-4"))
    im = tmp
    d = ImageDraw.Draw(im)
    lg = logo(POS_LOGO, 62)
    tile = ss((100, 100), lambda dr, k: dr.rounded_rectangle((0, 0, 100 * k - 1, 100 * k - 1), radius=24 * k, fill=WHITE + (255,)))
    im.paste(tile.convert("RGB"), (56, 46), tile.getchannel("A"))
    im.paste(lg, (56 + (100 - lg.width) // 2, 46 + (100 - lg.height) // 2), lg)
    d.text((56 + 100 + 20, 96), "Cave POS", font=font("semi", 38), fill=WHITE, anchor="lm")
    tf = font("hero", 92)
    for i, line in enumerate(["Show your", "customers", "their order"]):
        d.text((60, 200 + i * 112), line, font=tf, fill=WHITE)
    chip = pill("Customer display tutorial", 30, NAVY, WHITE, None, 28, 12, "semi")
    im.paste(chip.convert("RGB"), (60, 560), chip.getchannel("A"))
    im.save(path, quality=92)


if __name__ == "__main__":
    mode = sys.argv[1]
    if mode == "still":
        render(float(sys.argv[2])).save(sys.argv[3])
    elif mode == "thumb":
        thumb(sys.argv[2])
    elif mode == "render":
        out = sys.argv[2]
        ff = imageio_ffmpeg.get_ffmpeg_exe()
        total = TL["total"]
        n = int(total * FPS)
        cmd = [ff, "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
               "-i", f"{HERE}/narration.wav",
               "-c:v", "libx264", "-preset", "slow", "-crf", "17", "-pix_fmt", "yuv420p", "-profile:v", "high", "-level", "4.2",
               "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
               "-af", "loudnorm=I=-16:TP=-1.5:LRA=11,aformat=channel_layouts=stereo",
               "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-shortest", "-movflags", "+faststart", out]
        proc = subprocess.Popen(cmd, stdin=subprocess.PIPE)
        for i in range(n):
            proc.stdin.write(render(i / FPS).tobytes())
            if i % 150 == 0:
                print(f"{i}/{n}", flush=True)
        proc.stdin.close()
        proc.wait()
        print("done")
