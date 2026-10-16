"""Drawing primitives shared by every tutorial video (the Cave tutorial look).

Colours come from the Cave design system (README, "Tutorial videos"); fonts are the
app's own (Hero for display titles, Poppins for text). Nothing here knows about a
particular video: a video sets `cfg` first (see engine.py) and draws with these.
"""
import math, os
from functools import lru_cache
from types import SimpleNamespace
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops

W, H, FPS = 1920, 1080, 30

# Set by the engine before anything is drawn.
cfg = SimpleNamespace(
    pos_dir=os.environ.get("POS_DIR") or os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..")),
    frames_dir=os.environ.get("TUTORIAL_FRAMES", ""),
    lang="en",
    footer_text="Cave POS  ·  Tutorial",
    total=100.0,
    product_logo="",
)

BG = (248, 248, 248)
NAVY = (24, 38, 67)
LAGOON = (4, 114, 131)
TEAL = (23, 157, 159)
SOFT = (221, 244, 238)
MUTED = (82, 92, 114)
BORDER = (217, 222, 230)
WHITE = (255, 255, 255)
BEZEL = (27, 39, 64)

CAVE_MARK_REL = "website/assets/Cave-Logo.png"
POS_LOGO_REL = "assets/images/cave_pos_logo.png"


def asset(rel):
    return os.path.join(cfg.pos_dir, rel)


# Material icon names used in the videos (codepoints of the Flutter SDK's font).
ICONS = {
    "point_of_sale": 0xE4D8, "desktop_windows": 0xE1C3, "check_circle": 0xE159, "close": 0xE16A,
    "visibility_off": 0xE6BE, "language": 0xE366, "tablet_mac": 0xE63F, "link": 0xE380,
    "edit": 0xE21A, "play_arrow": 0xE4CB, "settings": 0xE57F, "wifi": 0xE6E7, "lock": 0xE3AE,
    "keyboard": 0xE351, "wifi_off": 0xE6EB, "currency_exchange": 0xF04DC, "payments": 0xE482, "receipt_long": 0xE50D,
}


def ic(name):
    return chr(ICONS[name])


def ease(x):
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x)


def lerp(a, b, x):
    return a + (b - a) * x


@lru_cache(maxsize=None)
def font(name, size):
    files = {
        "hero": "assets/fonts/Hero.otf",
        "light": "assets/fonts/Poppins-Light.ttf",
        "reg": "assets/fonts/Poppins-Regular.ttf",
        "med": "assets/fonts/Poppins-Medium.ttf",
        "semi": "assets/fonts/Poppins-SemiBold.ttf",
        "bold": "assets/fonts/Poppins-Bold.ttf",
    }
    if name == "icons":
        root = os.environ.get("FLUTTER_ROOT", "/opt/homebrew/Caskroom/flutter/3.29.3/flutter")
        return ImageFont.truetype(root + "/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf", size)
    return ImageFont.truetype(asset(files[name]), size)


@lru_cache(maxsize=None)
def frame(name):
    """A real app screen rendered by the Flutter tool (frames/<name>-<lang>.png)."""
    return Image.open(f"{cfg.frames_dir}/{name}-{cfg.lang}.png").convert("RGB")



@lru_cache(maxsize=None)
def logo(name, h):
    im = Image.open(name).convert("RGBA")
    im = im.crop(im.getbbox())
    return im.resize((round(im.width * h / im.height), h), Image.LANCZOS)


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
    lg = logo(cfg.product_logo, 40)
    put(base, lg, (96, H - 40 - 34))
    d.text((96 + lg.width + 14, H - 54), cfg.footer_text, font=font("med", 22), fill=MUTED, anchor="lm")
    # a thin progress line at the very bottom
    d.rectangle((0, H - 6, round(W * T / cfg.total), H), fill=TEAL)


def chip(base, text, cx, y, t, t0, **kw):
    p, dy = appear(t, t0, 0.5)
    im = pill(text, **kw)
    put(base, im, (cx - im.width / 2, y + dy), p)


def sent(S, i):
    s = S["sents"][i]
    return s["start"], s["start"] + s["dur"]


def mapper(view, win):
    vx, vy, vw = view
    wx, wy, ww, wh = win
    k = ww / vw
    return lambda x, y: (wx + (x - vx) * k, wy + (y - vy) * k), k


def two_screens(base, t, S, left, right, y=330, sw=800, gap=110):
    m = Mon.get(sw)
    x0 = W / 2 - (2 * m.w + gap) / 2
    p, dy = appear(t, 0.8, 0.8)
    m.draw(base, x0, y + dy, left, p)
    m.draw(base, x0 + m.w + gap, y + dy, right, appear(t, 1.1, 0.8)[0])
    arrow_chip(base, W / 2, y + m.h / 2, t, appear(t, 1.6)[0])
    return m, x0, y, gap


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


# ---------------------------------------------------------------- camera windows
def cam(keys, t):
    """Camera position (x0, y0, width) at time t from keys [(time, x0, y0, width), ...]."""
    if t <= keys[0][0]:
        return keys[0][1:]
    for i in range(1, len(keys)):
        if t <= keys[i][0]:
            a, b = keys[i - 1], keys[i]
            x = ease((t - a[0]) / max(b[0] - a[0], 1e-6))
            return tuple(lerp(a[j], b[j], x) for j in (1, 2, 3))
    return keys[-1][1:]


@lru_cache(maxsize=None)
def window_mask(w, h, r=26):
    return ss((w, h), lambda dr, k: dr.rounded_rectangle((0, 0, w * k - 1, h * k - 1), radius=r * k, fill=(255, 255, 255, 255))).getchannel("A")


def camera_window(base, t, src, win, view, appear_at=0.6):
    """A rounded window showing part of a real app screen (view = x0, y0, width in the
    picture's own pixels). Returns the function that maps picture points to the video."""
    vx, vy, vw = view
    vh = vw * win[3] / win[2]
    img = src.transform((win[2], win[3]), Image.EXTENT, (vx, vy, vx + vw, vy + vh), Image.BICUBIC)
    sh, pad = shadow(win[2], win[3], 26)
    pa = appear(t, appear_at)[0]
    put(base, sh, (win[0] - pad, win[1] - pad), pa)
    layer = img.convert("RGBA")
    layer.putalpha(window_mask(win[2], win[3]))
    put(base, layer, (win[0], win[1]), pa)
    return mapper(view, win)[0]


def window_rings(base, win, mp, rings, t, pad=8, radius=16):
    """Pulsing highlights inside a window. rings: [(x0, y0, x1, y1, t_on, t_off)] in the picture's pixels."""
    over = Image.new("RGB", (W, H))
    over.paste(base)
    drew = False
    for x0, y0, x1, y1, on, off in rings:
        al = ease((t - on) / 0.3) * (1 - ease((t - off) / 0.4))
        if al <= 0:
            continue
        ax, ay = mp(x0, y0)
        bx, by = mp(x1, y1)
        ring(over, ax, ay, bx, by, t, al, pad=pad, radius=radius)
        drew = True
    if drew:
        clip = Image.new("L", (W, H), 0)
        ImageDraw.Draw(clip).rounded_rectangle((win[0], win[1], win[0] + win[2], win[1] + win[3]), radius=26, fill=255)
        base.paste(over, (0, 0), clip)


def window_label(base, win, labels, t):
    """The current label under a window, bottom right: labels = [(text, glyph, t_on)]."""
    cur = None
    for text, glyph, ts in labels:
        if t >= ts:
            cur = (text, glyph, ts)
    if cur:
        text, glyph, ts = cur
        p, dy = appear(t, ts, 0.4)
        im = pill(text, 26, WHITE, LAGOON, None, 26, 11, "semi", glyph)
        put(base, im, (win[0] + win[2] - im.width, win[1] + win[3] + 26 + dy), p)
