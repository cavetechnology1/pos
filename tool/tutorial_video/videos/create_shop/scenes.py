"""Create your shop: the scenes that are about this task (the real Cave Shops web app, step by step)."""
import json
from lib.draw import *

WIN = (130, 262, 1660, 640)          # the wide window (the dashboard, the list)
WIN_FORM = (430, 262, 1060, 640)     # the add-shop form
WIN_REG = (560, 262, 800, 600)       # the register card
_coords = {}


def R(key):
    """A highlight's place in the 1920x1080 picture, written by the web frames script."""
    if not _coords:
        _coords.update(json.load(open(f"{cfg.frames_dir}/coords-{cfg.lang}.json")))
    return tuple(_coords[key])


def sc_what(base, t, S):
    header(base, t, "OVERVIEW", "Your shop's home", "A dashboard, a checklist, and a link to share.")
    m = Mon.get(980)
    x, y = W / 2 - m.w / 2, 285
    p, dy = appear(t, 0.9, 0.8)
    m.draw(base, x, y + dy, frame("cs-dash-1"), p)
    k = m.sw / 1920
    ox, oy = m.screen_xy(x, y)
    a, b = sent(S, 0)
    d = b - a
    sh = R("cs-dash-1/share")
    stages = [
        ("Dashboard", (0, 86, 346, 1010), a + 0.1, a + d * 0.45),
        ("Checklist", (400, 365, 1866, 955), a + d * 0.45, a + d * 0.8),
        ("Share link", (sh[0], sh[1], sh[2], sh[3]), a + d * 0.8, b + 3.2),
    ]
    cur = None
    for text, (x0, y0, x1, y1), on, off in stages:
        al = ease((t - on) / 0.3) * (1 - ease((t - off) / 0.4))
        if al > 0:
            ring(base, ox + x0 * k, oy + y0 * k, ox + x1 * k, oy + y1 * k, t, al, pad=6, radius=14)
        if t >= on:
            cur = (text, on)
    if cur:
        text, on = cur
        pp, dy2 = appear(t, on, 0.4)
        im = pill(text, 28, WHITE, LAGOON, None, 28, 12, "semi")
        put(base, im, (W / 2 - im.width / 2, y + m.total_h + 22 + dy2), pp)


def sc_account(base, t, S):
    header(base, t, "STEP 1", "Create your account", "One Cave account for Cave Shops and Cave POS.")
    a1, b1 = sent(S, 1)
    a2, b2 = sent(S, 2)
    d = b1 - a1
    mp = camera_window(base, t, frame("cs-register-0"), WIN_REG, (555, 195, 850))
    n, e, pw, bt = R("cs-register-0/name"), R("cs-register-0/email"), R("cs-register-0/password"), R("cs-register-0/button")
    window_rings(base, WIN_REG, mp, [
        (*n, a1 + 0.2, a1 + d * 0.32),
        (*e, a1 + d * 0.32, a1 + d * 0.62),
        (*pw, a1 + d * 0.62, a1 + d * 0.84),
        (*bt, a1 + d * 0.84, b2 + 0.6),
    ], t, pad=6, radius=16)
    window_label(base, WIN_REG, [
        ("Name, email, password", ic("edit"), a1 + 0.2),
        ("Press Register", ic("check_circle"), a1 + d * 0.84),
        ("The same account for Cave POS", ic("link"), a2 + 0.3),
    ], t)


def sc_shop(base, t, S):
    header(base, t, "STEP 2", "Add your shop", "A name, a short line, your WhatsApp number.")
    a0, b0 = sent(S, 0)
    a1, b1 = sent(S, 1)
    a2, b2 = sent(S, 2)
    a3, b3 = sent(S, 3)
    d1 = b1 - a1
    to_form = b0 - 0.1               # the form opens
    typed = a1 + d1 * 0.5            # the name and the line are typed
    scrolled = a2 + 0.2              # the contact block comes into view
    keys = [(0, 460, 400, 1000), (to_form - 0.2, 460, 400, 1000), (to_form + 0.7, 390, 370, 1140),
            (typed - 0.2, 390, 370, 1140), (typed + 0.7, 390, 330, 1140), (scrolled - 0.1, 390, 330, 1140), (scrolled + 0.8, 390, 380, 1140)]
    vx, vy, vw = cam(keys, t)
    src = seq(["cs-intro", "cs-form-0", "cs-form-1", "cs-form-2"], [0, to_form, typed, scrolled], t)
    mp = camera_window(base, t, src, WIN_FORM, (vx, vy, vw))
    cr = R("cs-intro/create")
    nm0, nm1, ds, wa, sv = R("cs-form-0/name"), R("cs-form-1/name"), R("cs-form-1/desc"), R("cs-form-2/whatsapp"), R("cs-form-2/save")
    window_rings(base, WIN_FORM, mp, [
        (*cr, a0 + 0.8, to_form),
        (*nm0, a1 + 0.2, typed),
        (*nm1, typed + 0.7, typed + d1 * 0.3),
        (*ds, typed + d1 * 0.3, b1 + 0.8),
        (*wa, a2 + 1.0, b2 + 0.4),
        (*sv, a3 + 0.2, b3 + 1.6),
    ], t, pad=6, radius=14)
    window_label(base, WIN_FORM, [
        ("Create your first shop", ic("point_of_sale"), a0 + 0.8),
        ("Shop name and a short line", ic("edit"), a1 + 0.2),
        ("Your WhatsApp number", ic("check_circle"), a2 + 1.0),
        ("Save", ic("check_circle"), a3 + 0.2),
    ], t)


def sc_sells(base, t, S):
    header(base, t, "STEP 3", "Pick what you sell", "Cave adds starter categories for you.")
    a0, b0 = sent(S, 0)
    a1, b1 = sent(S, 1)
    tapped = b0 + 0.1
    shown = a1 + 1.2
    keys = [(0, 400, 470, 1470), (shown - 0.2, 400, 470, 1470), (shown + 0.8, 380, 395, 1500)]
    vx, vy, vw = cam(keys, t)
    src = seq(["cs-dash-0", "cs-dash-cafe", "cs-categories"], [0, tapped, shown], t)
    mp = camera_window(base, t, src, WIN, (vx, vy, vw))
    cafe = R("cs-dash-0/cafe")
    window_rings(base, WIN, mp, [
        (*cafe, a0 + 0.8, tapped),
        (401, 463, 1865, 742, shown + 0.8, b1 + 2.0),
    ], t, pad=6, radius=18)
    window_label(base, WIN, [
        ("Pick your business, like Café", ic("check_circle"), a0 + 0.8),
        ("Categories, ready to use", ic("check_circle"), shown + 0.8),
    ], t)


def sc_logo(base, t, S):
    header(base, t, "STEP 4", "Add your logo", "It shows on your shop and on shared links.")
    a0, b0 = sent(S, 0)
    a1, b1 = sent(S, 1)
    a2, b2 = sent(S, 2)
    opened = a1 + 1.0
    uploaded = a1 + (b1 - a1) * 0.8
    keys = [(0, 400, 470, 1470), (opened - 0.2, 400, 470, 1470), (opened + 0.8, 400, 380, 1120)]
    vx, vy, vw = cam(keys, t)
    src = seq(["cs-dash-cafe", "cs-logo-0", "cs-logo-1"], [0, opened, uploaded], t)
    mp = camera_window(base, t, src, WIN, (vx, vy, vw))
    lg, up, im = R("cs-dash-cafe/logo"), R("cs-logo-0/upload"), R("cs-logo-1/image")
    window_rings(base, WIN, mp, [
        (*lg, a0 + 0.8, opened),
        (*up, opened + 0.6, uploaded),
        (*im, uploaded + 0.3, b2 + 1.2),
    ], t, pad=6, radius=14)
    window_label(base, WIN, [
        ("Add logo", ic("check_circle"), a0 + 0.8),
        ("Upload image", ic("edit"), opened + 0.6),
        ("Your logo, on your shop", ic("check_circle"), uploaded + 0.3),
    ], t)


def sc_share(base, t, S):
    header(base, t, "STEP 5", "Share your shop", "Send the link on WhatsApp, or anywhere.")
    a0, b0 = sent(S, 0)
    a1, b1 = sent(S, 1)
    opened = b0 + 0.2
    keys = [(0, 900, 560, 1000), (opened - 0.2, 900, 560, 1000), (opened + 0.8, 510, 395, 900)]
    vx, vy, vw = cam(keys, t)
    src = seq(["cs-dash-1", "cs-share"], [0, opened], t)
    mp = camera_window(base, t, src, WIN, (vx, vy, vw))
    sh, cp, wa = R("cs-dash-1/share"), R("cs-share/copy"), R("cs-share/whatsapp")
    window_rings(base, WIN, mp, [
        (*sh, a0 + 0.6, opened),
        (*cp, a1 + 0.8, a1 + (b1 - a1) * 0.55),
        (*wa, a1 + (b1 - a1) * 0.6, b1 + 2.0),
    ], t, pad=6, radius=14)
    window_label(base, WIN, [
        ("Share", ic("link"), a0 + 0.6),
        ("Copy your shop link", ic("link"), a1 + 0.8),
        ("Or send it on WhatsApp", ic("check_circle"), a1 + (b1 - a1) * 0.6),
    ], t)
