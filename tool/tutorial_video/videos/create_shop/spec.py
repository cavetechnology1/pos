"""Tutorial 03: Create your shop (Cave Shops, English). The pictures are the real web app (Chrome, local emulators)."""
from lib.draw import sent
from videos.create_shop import scenes as sc
from lib import common_scenes as common

SPEC = {
    "slug": "create-shop",
    "number": 3,
    "product": "cave-shops",
    "playlist": "Cave Shops",
    "language": "en",
    # -- what viewers read -------------------------------------------------
    "title": "Cave Shops Tutorial: Create Your Shop in 5 Minutes",
    "title_display": "Create your shop",
    "subtitle": "Your online shop, ready to share in minutes",
    "hook": "Create your online shop with Cave Shops in minutes, then share the link on WhatsApp.",
    "learn": (
        "In this short tutorial you will create your Cave account, add your first shop with its name and "
        "WhatsApp number, pick what you sell to get starter categories, add your logo, and copy the link "
        "to share your shop."
    ),
    "plan_line": "Your shop goes online when you choose a plan. See today's plans: https://shops.cave.technology",
    "links": [
        ("Cave Shops (create your shop)", "https://shops.cave.technology"),
        ("Help article", "https://shops.cave.technology/help/create-your-shop"),
        ("Cave POS (the till for your counter)", "https://pos.cave.technology"),
    ],
    "pinned_comment": "Create your shop: https://shops.cave.technology  |  Questions? Ask here and we will answer.",
    "tags": [
        "Cave Shops", "create online shop", "online shop tutorial", "WhatsApp orders", "WhatsApp shop",
        "sell online", "small business", "menu website", "shop link", "cafe online ordering", "Lebanon online shop", "Cave POS",
    ],
    "hashtags": ["#CaveShops", "#OnlineShop", "#WhatsAppOrders"],
    "thumbnail": {"lines": ["Create your", "online shop", "in minutes"], "chip": "Cave Shops tutorial", "frame": "cs-dash-1"},
    # -- the pictures ------------------------------------------------------
    "frames_web": "tool_screens/tutorial_create_shop.mjs",
    "intro_frames": ["cs-register-0", "cs-dash-1"],
    "cards_header": {"pill": "GOOD TO KNOW", "title": "Before you go"},
    "cards": [
        {"icon": "language", "title": "English and Arabic", "text": "Write your shop's name and line in both languages.", "at": [0, 0.0]},
        {"icon": "edit", "title": "Add your products", "text": "Each one gets a photo, a name and a price.", "at": [1, 0.0]},
        {"icon": "link", "title": "Go online", "text": "Choose a plan from the checklist when you are ready.", "at": [2, 0.0]},
    ],
    "outro": {
        "plan_title": "Choose a plan when you are ready",
        "plan_sub": "See today's plans and add-ons on Cave Shops",
        "plan_pill": "In your dashboard checklist",
        "url": "shops.cave.technology",
    },
    # -- the words (one string per sentence) --------------------------------
    "order": ["intro", "what", "account", "shop", "sells", "logo", "share", "good", "outro"],
    "min_scene": {"intro": 6.0, "outro": 9.5},
    "narration": {
        "intro": [
            "Welcome to Cave Shops.",
            "In this short tutorial, you'll create your online shop, and get your first link to share.",
        ],
        "what": [
            "Your shop has a dashboard, a checklist, and a link you can share. In a few minutes, you'll have all three.",
        ],
        "account": [
            "Step one. Create your Cave account.",
            "Type your name, your email, and a password. Then press Register.",
            "It's the same account you'll use for Cave POS.",
        ],
        "shop": [
            "Step two. Press, Create your first shop.",
            "Type your shop name, and one short line about what you sell.",
            "Add your WhatsApp number. That's where your orders arrive.",
            "Then press Save.",
        ],
        "sells": [
            "Step three. On your dashboard, pick what you sell.",
            "Cave adds starter categories for you, and you can change them any time.",
        ],
        "logo": [
            "Step four. Add your logo.",
            "Press Add logo, then Upload image, and choose your picture.",
            "It shows at the top of your shop, and on shared links.",
        ],
        "share": [
            "Step five. Press Share.",
            "Copy your shop link, and send it on WhatsApp, or anywhere you like.",
        ],
        "good": [
            "You can write your shop's name and line in English, and in Arabic.",
            "Next, add your products, each with a photo, a name, and a price.",
            "And when you're ready, choose a plan from the checklist to put your shop online.",
        ],
        "outro": [
            "Cave Shops is your online shop, with your orders on WhatsApp.",
            "See today's plans, and create your shop, at shops dot cave dot technology.",
        ],
    },
    # YouTube chapters: (first scene of the chapter, label). Each must last 10 s or more.
    "chapters": [
        ("intro", "Introduction and overview"),
        ("account", "Step 1: Create your account"),
        ("shop", "Step 2: Add your shop"),
        ("sells", "Steps 3 and 4: Categories and your logo"),
        ("share", "Step 5: Share your shop, and good to know"),
        ("outro", "Plans and add-ons"),
    ],
    # Facts the video states: check them when you publish.
    "facts": [
        'Register page: "One account for Cave Shops and Cave POS"; the dashboard checklist has "What do you sell?", "Add logo" and "Share".',
        "Picking a business (Café here) adds ready-made starter categories; they can be changed any time.",
        "A shop goes online when a plan is chosen (the video states no price and names no plan).",
        "Everything on screen was captured from the real web app against a local demo project (demo shop Corner Shop, Demo Owner, no real email).",
    ],
}

SCENES = {
    "intro": common.sc_intro,
    "what": lambda b, t, S, spec: sc.sc_what(b, t, S),
    "account": lambda b, t, S, spec: sc.sc_account(b, t, S),
    "shop": lambda b, t, S, spec: sc.sc_shop(b, t, S),
    "sells": lambda b, t, S, spec: sc.sc_sells(b, t, S),
    "logo": lambda b, t, S, spec: sc.sc_logo(b, t, S),
    "share": lambda b, t, S, spec: sc.sc_share(b, t, S),
    "good": common.sc_cards,
    "outro": common.sc_outro,
}


def sfx(tl):
    """(absolute time, cue). Mirrors the timing the scenes use."""
    scenes = {s["name"]: s for s in tl["scenes"]}
    ev = [(s["start"] - 0.05, "whoosh") for s in tl["scenes"][1:]]

    def at(name, rel):
        return scenes[name]["start"] + rel

    a1, b1 = sent(scenes["account"], 1)
    ev.append((at("account", a1 + (b1 - a1) * 0.84), "tick"))                 # Register
    _, b0 = sent(scenes["shop"], 0)
    a1, b1 = sent(scenes["shop"], 1)
    a3, _ = sent(scenes["shop"], 3)
    ev += [(at("shop", b0 - 0.1), "tick"), (at("shop", a1 + (b1 - a1) * 0.5), "pop"), (at("shop", a3 + 0.5), "tick")]
    _, b0 = sent(scenes["sells"], 0)
    a1, _ = sent(scenes["sells"], 1)
    ev += [(at("sells", b0 + 0.1), "tick"), (at("sells", a1 + 1.2), "pop")]  # Café, then the categories
    a1, b1 = sent(scenes["logo"], 1)
    ev += [(at("logo", a1 + 1.0), "tick"), (at("logo", a1 + (b1 - a1) * 0.8), "pop")]
    _, b0 = sent(scenes["share"], 0)
    ev.append((at("share", b0 + 0.2), "chime"))
    return ev
