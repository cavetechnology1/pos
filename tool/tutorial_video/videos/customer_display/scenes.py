"""Customer display tutorial: the scenes that are about this feature."""
from lib.draw import *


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
    chip(base, "Your till", x0 + m.w / 2, 900, t, 1.4, icon=ic("point_of_sale"))  # point_of_sale-like glyph
    chip(base, "Customer's screen", x0 + m.w + gap + m.w / 2, 900, t, 1.6, icon=ic("desktop_windows"))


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
    chip(base, "Extend these displays", W / 2 - 270, 905, t, s2a + 0.1, fg=WHITE, bg=LAGOON, border=None, weight="semi", icon=ic("check_circle"))
    chip(base, "Not Mirror", W / 2 + 230, 905, t, s2a + 0.5, fg=MUTED, icon=ic("close"))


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
    lbl = [("Show on a second monitor", b0 + 0.9, ic("check_circle")), ("Add a welcome message", c0 + 0.9, ic("edit")), ("Try  Show a sample sale", c0 + (c1 - c0) * 0.55 + 1.0, ic("play_arrow"))]
    cur = None
    for text, ts, glyph in lbl:
        if t >= ts:
            cur = (text, ts, glyph)
    nav = ("Settings  >  Customer display", a0 + 0.3, ic("settings"))
    show = cur or (nav if t >= nav[1] else None)
    if show:
        text, ts, glyph = show
        p, dy = appear(t, ts, 0.4)
        im = pill(text, 26, WHITE, LAGOON, None, 26, 11, "semi", glyph)
        put(base, im, (win[0] + win[2] - im.width, win[1] + win[3] + 26 + dy), p)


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
    chip(base, "Customer's screen", xb + big.w / 2, yb + big.total_h + 22, t, 1.4, icon=ic("desktop_windows"))
    chip(base, "Your till", xs + small.w / 2, ys + small.total_h + 24, t, 1.6, icon=ic("point_of_sale"))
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
    chip(base, "Cashier types the amount", x0 + m.w / 2, y + m.total_h + 26, t, 1.4, icon=ic("point_of_sale"))
    chip(base, "Customer sees the change", x0 + m.w + gap + m.w / 2, y + m.total_h + 26, t, 1.6, icon=ic("desktop_windows"))
    if typed:
        sc_ = m.sw / 1920
        ox, oy = m.screen_xy(x0 + m.w + gap, y)
        al = ease((t - (a0 + 3.8)) / 0.4)
        ring(base, ox + 1015 * sc_, oy + 640 * sc_, ox + 1480 * sc_, oy + 805 * sc_, t, al, pad=6, radius=16)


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
