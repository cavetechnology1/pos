"""Tutorial 01: Customer display (Cave POS, English).

Copy this folder to start another tutorial, then change: the metadata, the
narration, the scenes, and the Flutter frames test (see README.md and STYLE.md).
"""
from lib.draw import sent
from videos.customer_display import scenes as sc
from lib import common_scenes as common

SPEC = {
    "slug": "customer-display",
    "number": 1,
    "product": "cave-pos",
    "playlist": "Cave POS",
    "language": "en",
    # -- what viewers read -------------------------------------------------
    "title": "Cave POS Tutorial: Customer Display on a Second Screen",
    "title_display": "Customer display",
    "subtitle": "Show your customers their order on a second screen",
    "hook": "Show your customers their order live, on a second screen, with Cave POS.",
    "learn": (
        "In this short tutorial you will learn how to set up the customer display: connect a second "
        "monitor or TV, turn it on in Settings, and watch every item, the total, the change and a "
        "thank-you screen appear for your customer as you sell."
    ),
    "plan_line": "Customer display is part of selected Cave plans, and you can add it to any plan. See today's plans: https://shops.cave.technology",
    "links": [
        ("Download Cave POS (Windows and macOS)", "https://pos.cave.technology/downloads"),
        ("Help article", "https://shops.cave.technology/help/customer-display"),
        ("Cave POS", "https://pos.cave.technology"),
        ("Cave Shops (your online shop and WhatsApp orders)", "https://shops.cave.technology"),
    ],
    "tags": [
        "Cave POS", "customer display", "second screen POS", "POS tutorial", "point of sale", "POS system",
        "dual screen POS", "customer facing display", "cafe POS", "retail POS", "Lebanon POS", "Cave Shops",
    ],
    "hashtags": ["#CavePOS", "#CustomerDisplay", "#POS"],
    "thumbnail": {"lines": ["Show your", "customers", "their order"], "chip": "Customer display tutorial", "frame": "display-sell-4"},
    # -- the pictures ------------------------------------------------------
    "frames_test": "tool_screens/tutorial_customer_display_test.dart",
    "frames_env": {"IMAGES": "../shops.cave.technology/docs/demo-shops/images"},
    "intro_frames": ["till-4", "display-sell-4"],
    "cards_header": {"pill": "GOOD TO KNOW", "title": "Made for the counter"},
    "cards": [
        {"icon": "visibility_off", "title": "Private by design", "text": "Never shows your costs, your stock or other customers.", "at": [0, 0.0]},
        {"icon": "language", "title": "English and Arabic", "text": "It follows your language, or you choose one for the screen.", "at": [1, 0.0]},
        {"icon": "tablet_mac", "title": "Tablet or phone too", "text": "Use any device on your Wi-Fi: open the address, type the code.", "at": [1, 0.55]},
    ],
    "outro": {
        "plan_title": "Part of selected plans, or add it to any plan",
        "plan_sub": "See today's plans and add-ons on Cave Shops",
        "plan_pill": "shops.cave.technology",
        "url": "pos.cave.technology",
    },
    # -- the words (one string per sentence) --------------------------------
    "order": ["intro", "what", "connect", "settings", "sell", "pay", "thanks", "good", "outro"],
    "min_scene": {"intro": 6.0, "outro": 9.5},
    "narration": {
        "intro": [
            "Welcome to Cave POS.",
            "In this short tutorial, you'll learn how to show your customers their order, live, on a second screen.",
        ],
        "what": [
            "The customer display is a second screen that faces your customer.",
            "As you scan items, they see each item, its price, and the total.",
        ],
        "connect": [
            "Step one. Connect a monitor or a TV to your computer.",
            "Set it to extend your desktop, not mirror it.",
        ],
        "settings": [
            "Step two. Open Settings, then Customer display.",
            "Turn on, Show on a second monitor. Cave POS finds the other screen by itself.",
            "Add a welcome message, and try it any time with, Show a sample sale.",
        ],
        "sell": [
            "Step three. Sell as usual.",
            "Every item you add appears on the customer's screen right away, with its picture, quantity, and price.",
            "And the total keeps up.",
        ],
        "pay": [
            "Step four. When you charge, the customer sees the amount due, the cash received, and the change, as you type.",
        ],
        "thanks": [
            "When the sale is saved, a thank you screen shows the change and the receipt number, with a QR code to rate the visit.",
            "Then it goes back to your welcome screen.",
        ],
        "good": [
            "The screen never shows your costs, your stock, or other customers.",
            "It speaks English or Arabic, and you can also use a tablet or phone on your Wi-Fi.",
        ],
        "outro": [
            "The customer display is part of selected plans, and you can add it to any plan.",
            "See today's plans at shops dot cave dot technology, and download Cave POS at pos dot cave dot technology.",
        ],
    },
    # YouTube chapters: (first scene of the chapter, label). Each must last 10 s or more.
    "chapters": [
        ("intro", "Introduction and overview"),
        ("connect", "Steps 1 and 2: Connect the screen and turn it on"),
        ("sell", "Step 3: Sell as usual"),
        ("pay", "Steps 4 and 5: Payment and thank you"),
        ("good", "Good to know"),
        ("outro", "Plans and add-ons"),
    ],
    # Facts the video states: check them when you publish.
    "facts": [
        "Customer display is part of selected plans and can be added to any plan (check the live plans on Cave Shops; the video states no price and names no plan).",
        'Settings > Customer display, switch "Show on a second monitor"; buttons "Preview in a window" and "Show a sample sale".',
        "It never shows costs, stock or other customers; English or Arabic; also works on a tablet or phone over Wi-Fi.",
    ],
}

# Scenes that draw the video: name -> function(base, t, S, spec).
SCENES = {
    "intro": common.sc_intro,
    "what": lambda b, t, S, spec: sc.sc_what(b, t, S),
    "connect": lambda b, t, S, spec: sc.sc_connect(b, t, S),
    "settings": lambda b, t, S, spec: sc.sc_settings(b, t, S),
    "sell": lambda b, t, S, spec: sc.sc_sell(b, t, S),
    "pay": lambda b, t, S, spec: sc.sc_pay(b, t, S),
    "thanks": lambda b, t, S, spec: sc.sc_thanks(b, t, S),
    "good": common.sc_cards,
    "outro": common.sc_outro,
}


def sfx(tl):
    """(absolute time, cue) for the small sounds. Mirrors the timing the scenes use."""
    scenes = {s["name"]: s for s in tl["scenes"]}
    ev = []
    for s in tl["scenes"][1:]:
        ev.append((s["start"] - 0.05, "whoosh"))

    def at(name, rel):
        return scenes[name]["start"] + rel

    # what: items appear on both screens
    a, b = sent(scenes["what"], 1)
    step = (b - a) / 4.2
    for i in range(4):
        ev.append((at("what", a + 0.2 + i * step), "pop"))
    # connect: the cable is plugged in, then the screen lights up
    a, _ = sent(scenes["connect"], 0)
    ev.append((at("connect", a + 3.0), "plug"))
    # settings: the switch flips
    b0, _ = sent(scenes["settings"], 1)
    ev.append((at("settings", b0 + 1.7), "tick"))
    # sell: items appear
    b0, b1 = sent(scenes["sell"], 1)
    for i in range(4):
        ev.append((at("sell", b0 + 0.1 + i * (b1 - b0 - 0.6) / 4), "pop"))
    # pay: the amount is typed
    a0, _ = sent(scenes["pay"], 0)
    ev.append((at("pay", a0 + 3.2), "tick"))
    # thanks: the chime when the thank-you screen shows
    ev.append((at("thanks", 0.9), "chime"))
    return ev
