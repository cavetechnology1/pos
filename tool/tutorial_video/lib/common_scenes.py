"""Scenes every tutorial shares, so the first and last seconds always look the same.

intro: product logo, display title, one-line subtitle, two screens that fill in.
cards: "Good to know" - up to three icon cards, one per sentence of narration.
outro: title, the plan line, the website, and Powered by Cave.
"""
from lib.draw import *


def sc_intro(base, t, S, spec):
    p, dy = appear(t, 0.2, 0.7)
    lg = logo(cfg.product_logo, 150)
    put(base, lg, (W / 2 - lg.width / 2, 130 + dy), p)
    p, dy = appear(t, 0.5, 0.7)
    l = Image.new("RGBA", (1400, 150), (0, 0, 0, 0))
    ImageDraw.Draw(l).text((700, 75), spec["title_display"], font=font("hero", 112), fill=NAVY + (255,), anchor="mm")
    put(base, l, (W / 2 - 700, 320 + dy), p)
    p, dy = appear(t, 0.9, 0.7)
    l = Image.new("RGBA", (1500, 60), (0, 0, 0, 0))
    ImageDraw.Draw(l).text((750, 30), spec["subtitle"], font=font("light", 38), fill=MUTED + (255,), anchor="mm")
    put(base, l, (W / 2 - 750, 484 + dy), p)
    left, right = spec["intro_frames"]
    m = Mon.get(430)
    gap = 90
    x0 = W / 2 - (2 * m.w + gap) / 2
    p, dy = appear(t, 1.2, 0.8)
    m.draw(base, x0, 640 + dy, frame(left), p)
    p, dy = appear(t, 1.5, 0.8)
    m.draw(base, x0 + m.w + gap, 640 + dy, frame(right), p)
    arrow_chip(base, W / 2, 640 + m.h / 2, t, appear(t, 1.9)[0])


def sc_cards(base, t, S, spec):
    """Up to three icon cards. Each card appears at a sentence of the narration:
    {"icon", "title", "text", "at": [sentence, fraction of that sentence]}."""
    header(base, t, spec["cards_header"]["pill"], spec["cards_header"]["title"])
    cw, ch_, gap = 540, 440, 48
    n = len(spec["cards"])
    x0 = W / 2 - (n * cw + (n - 1) * gap) / 2
    for i, card in enumerate(spec["cards"]):
        a, b = sent(S, card["at"][0])
        ts = a + (b - a) * card["at"][1] + 0.1
        p, dy = appear(t, ts, 0.6)
        put(base, card_img(ic(card["icon"]), card["title"], card["text"], cw, ch_), (x0 + i * (cw + gap), 310 + dy), p)


@lru_cache(maxsize=None)
def plan_card(title, sub, price):
    w, h = 1180, 300
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    body = ss((w, h), lambda d, k: d.rounded_rectangle((0, 0, w * k - 1, h * k - 1), radius=26 * k, fill=WHITE + (255,), outline=BORDER + (255,), width=2 * k))
    im.alpha_composite(body)
    d = ImageDraw.Draw(im)
    d.text((w / 2, 70), title, font=font("semi", 38), fill=NAVY + (255,), anchor="mm")
    d.text((w / 2, 134), sub, font=font("reg", 32), fill=MUTED + (255,), anchor="mm")
    pr = pill(price, 36, WHITE, LAGOON, None, 34, 12, "semi")
    im.alpha_composite(pr, (w // 2 - pr.width // 2, 188))
    return im


def sc_outro(base, t, S, spec):
    o = spec["outro"]
    p, dy = appear(t, 0.2, 0.7)
    lg = logo(cfg.product_logo, 130)
    put(base, lg, (W / 2 - lg.width / 2, 120 + dy), p)
    p, dy = appear(t, 0.5, 0.7)
    l = Image.new("RGBA", (1400, 130), (0, 0, 0, 0))
    ImageDraw.Draw(l).text((700, 65), spec["title_display"], font=font("hero", 96), fill=NAVY + (255,), anchor="mm")
    put(base, l, (W / 2 - 700, 285 + dy), p)
    a0, _ = sent(S, 0)
    b0, _ = sent(S, 1)
    p, dy = appear(t, a0 + 0.2, 0.6)
    im = plan_card(o["plan_title"], o["plan_sub"], o["plan_pill"])
    put(base, im, (W / 2 - im.width / 2, 450 + dy), p)
    p, dy = appear(t, b0 + 0.2, 0.6)
    u = pill(o["url"], 44, LAGOON, SOFT, None, 44, 18, "semi", ic("link"))
    put(base, u, (W / 2 - u.width / 2, 800 + dy), p)
    p, dy = appear(t, b0 + 1.0, 0.6)
    powered_by(base, 935 + dy, p)


def powered_by(base, y, alpha):
    """Powered by [Cave mark] Cave: the same line as in every Cave app and page."""
    cm = logo(asset(CAVE_MARK_REL), 30)
    f, f2 = font("reg", 26), font("semi", 26)
    tw1, tw2 = f.getlength("Powered by"), f2.getlength("Cave")
    total = tw1 + 10 + cm.width + 8 + tw2
    lay = Image.new("RGBA", (int(total) + 10, 40), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lay)
    ld.text((0, 20), "Powered by", font=f, fill=MUTED + (255,), anchor="lm")
    lay.alpha_composite(cm, (int(tw1 + 10), 5))
    ld.text((tw1 + 10 + cm.width + 8, 20), "Cave", font=f2, fill=MUTED + (255,), anchor="lm")
    put(base, lay, (W / 2 - total / 2, y), alpha)
