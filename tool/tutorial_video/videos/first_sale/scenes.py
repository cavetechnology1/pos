"""Make your first sale: the scenes that are about this task (the till, step by step)."""
from lib.draw import *

WIN = (130, 262, 1660, 640)         # the window for most steps
WIN_METHOD = (430, 262, 1060, 700)  # the cart column: customer, payment, totals, Checkout
WIN_DIALOG = (380, 262, 1160, 700)  # checkout: the button, then the dialog
WIN_DONE = (190, 262, 1540, 700)    # confirm: the dialog's button, then the saved sale


def sc_till(base, t, S):
    header(base, t, "OVERVIEW", "The till at a glance", "Products, the cart and Checkout, on one screen.")
    m = Mon.get(980)
    x, y = W / 2 - m.w / 2, 285
    p, dy = appear(t, 0.9, 0.8)
    m.draw(base, x, y + dy, frame("sale-0"), p)
    k = m.sw / 1920
    ox, oy = m.screen_xy(x, y)
    a, b = sent(S, 1)
    d = b - a
    stages = [
        ("Products", (364, 192, 1268, 565), a + 0.1, a + d * 0.38),
        ("Cart", (1290, 10, 1920, 330), a + d * 0.38, a + d * 0.7),
        ("Checkout", (1310, 994, 1900, 1062), a + d * 0.7, b + 1.4),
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


def sc_add(base, t, S):
    header(base, t, "STEP 1", "Add items", "Tap a product, or scan a barcode.")
    a1, b1 = sent(S, 1)
    a2, b2 = sent(S, 2)
    a3, b3 = sent(S, 3)
    tap = a1 + (b1 - a1) * 0.6
    typed = a2 + (b2 - a2) * 0.55
    enter = a2 + (b2 - a2) * 0.93
    src = seq(["sale-0", "sale-1", "sale-search", "sale-2"], [0, tap, typed, enter], t)
    mp = camera_window(base, t, src, WIN, (340, 0, 1580))
    window_rings(base, WIN, mp, [
        (364, 192, 654, 563, a1 + 0.1, tap + 0.5),
        (364, 22, 1266, 80, a2 + 0.2, b3 + 0.8),
    ], t)
    window_label(base, WIN, [
        ("Tap a product", ic("point_of_sale"), a1 + 0.1),
        ("Scan or type a barcode, then Enter", ic("keyboard"), a2 + 0.2),
        ("F2 jumps to the search box", ic("keyboard"), a3 + 0.1),
    ], t)


def sc_cart(base, t, S):
    header(base, t, "STEP 2", "Check the cart", "Change a quantity or remove a line.")
    a1, b1 = sent(S, 1)
    d = b1 - a1
    plus = a1 + d * 0.3
    src = seq(["sale-2", "sale-qty"], [0, plus], t)
    mp = camera_window(base, t, src, WIN, (1290, 0, 630))
    window_rings(base, WIN, mp, [
        (1738, 98, 1836, 144, a1 + 0.1, a1 + d * 0.6),   # minus and plus
        (1838, 98, 1886, 144, a1 + d * 0.62, b1 + 1.2),  # the bin
    ], t, pad=6, radius=18)
    window_label(base, WIN, [
        ("Plus and minus change the quantity", ic("check_circle"), a1 + 0.1),
        ("The bin removes a line", ic("close"), a1 + d * 0.62),
    ], t)


def sc_method(base, t, S):
    header(base, t, "STEP 3", "Choose how they pay", "A customer is optional.")
    a0, b0 = sent(S, 0)
    a1, b1 = sent(S, 1)
    opened = a1 + 0.9
    src = seq(["sale-qty", "sale-method"], [0, opened], t)
    mp = camera_window(base, t, src, WIN_METHOD, (1280, 640, 640))
    window_rings(base, WIN_METHOD, mp, [
        (1311, 694, 1840, 762, a0 + 0.8, b0 + 0.3),
        (1280, 766, 1920, 974, opened + 0.2, b1 + 1.4),
    ], t, pad=6, radius=14)
    window_label(base, WIN_METHOD, [
        ("Walk-in, or choose a customer", ic("check_circle"), a0 + 0.8),
        ("Cash, Card or Due", ic("payments"), opened + 0.2),
    ], t)


def sc_checkout(base, t, S):
    header(base, t, "STEP 4", "Checkout", "Press Checkout, or F8, and type the amount received.")
    a0, b0 = sent(S, 0)
    a1, b1 = sent(S, 1)
    d1 = b1 - a1
    shows = b0 - 0.2                 # the dialog opens
    typed = a1 + d1 * 0.5
    keys = [(0, 1280, 690, 640), (shows - 0.2, 1280, 690, 640), (shows + 0.7, 550, 285, 840)]
    vx, vy, vw = cam(keys, t)
    src = seq(["sale-qty", "sale-checkout-0", "sale-checkout"], [0, shows, typed], t)
    mp = camera_window(base, t, src, WIN_DIALOG, (vx, vy, vw))
    window_rings(base, WIN_DIALOG, mp, [
        (1311, 994, 1898, 1058, a0 + 0.8, shows + 0.2),    # the Checkout button
        (680, 534, 1153, 592, a1 + 0.2, typed),             # the amount, before it is typed
        (680, 484, 1153, 541, typed, typed + 2.6),          # the amount, typed
        (680, 575, 886, 598, typed + 0.8, b1 + 1.4),        # the change due
    ], t, pad=6, radius=14)
    window_label(base, WIN_DIALOG, [
        ("Checkout, or F8", ic("keyboard"), a0 + 0.8),
        ("The amount received", ic("payments"), a1 + 0.2),
        ("The change shows right away", ic("check_circle"), typed + 0.8),
    ], t)


def sc_done(base, t, S):
    header(base, t, "STEP 5", "Confirm the sale", "It is saved, ready to print, ready for WhatsApp.")
    a0, b0 = sent(S, 0)
    a1, b1 = sent(S, 1)
    a2, b2 = sent(S, 2)
    pressed = b0 + 0.1
    src = seq(["sale-checkout", "sale-done"], [0, pressed], t)
    vx, vy, vw = cam([(0, 840, 560, 640), (pressed + 0.2, 840, 560, 640), (pressed + 1.2, 0, 207, 1920)], t)
    mp = camera_window(base, t, src, WIN_DONE, (vx, vy, vw))
    window_rings(base, WIN_DONE, mp, [
        (1120, 703, 1240, 745, a0 + 0.5, pressed),         # Confirm
        (12, 995, 1908, 1075, pressed + 0.6, a2 - 0.2),    # the saved sale
        (1690, 1012, 1884, 1058, a2 + 0.2, b2 + 1.6),      # WhatsApp receipt
    ], t, pad=5, radius=18)
    window_label(base, WIN_DONE, [
        ("Confirm", ic("check_circle"), a0 + 0.5),
        ("Order completed", ic("receipt_long"), pressed + 0.6),
        ("WhatsApp receipt", ic("check_circle"), a2 + 0.2),
    ], t)
