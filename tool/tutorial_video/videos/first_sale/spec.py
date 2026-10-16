"""Tutorial 02: Make your first sale (Cave POS, English)."""
from lib.draw import sent
from videos.first_sale import scenes as sc
from lib import common_scenes as common

SPEC = {
    "slug": "first-sale",
    "number": 2,
    "product": "cave-pos",
    "playlist": "Cave POS",
    "language": "en",
    # -- what viewers read -------------------------------------------------
    "title": "Cave POS Tutorial: Make Your First Sale",
    "title_display": "Your first sale",
    "subtitle": "Add items, take the payment, send the receipt",
    "hook": "Make your first sale with Cave POS: add items, take the payment and get the receipt.",
    "learn": (
        "In this short tutorial you will make a complete sale on the Cave POS till: add items by tapping "
        "or scanning, check the cart, choose how the customer pays, take the payment and see the change, "
        "then confirm and get the receipt."
    ),
    "plan_line": "Cave POS runs on Windows and macOS. Download it and see today's plans on Cave Shops: https://shops.cave.technology",
    "links": [
        ("Download Cave POS (Windows and macOS)", "https://pos.cave.technology/downloads"),
        ("Help article", "https://shops.cave.technology/help/install-cave-pos"),
        ("Cave POS", "https://pos.cave.technology"),
        ("Cave Shops (your online shop and WhatsApp orders)", "https://shops.cave.technology"),
    ],
    "tags": [
        "Cave POS", "how to make a sale", "POS tutorial", "point of sale", "POS system", "cashier training",
        "POS checkout", "barcode scanner POS", "receipt", "cafe POS", "retail POS", "Lebanon POS", "Cave Shops",
    ],
    "hashtags": ["#CavePOS", "#POSTutorial", "#PointOfSale"],
    "thumbnail": {"lines": ["Make your", "first sale", "in minutes"], "chip": "Cave POS tutorial", "frame": "sale-2"},
    # -- the pictures ------------------------------------------------------
    "frames_test": "tool_screens/tutorial_first_sale_test.dart",
    "frames_env": {"IMAGES": "../shops.cave.technology/docs/demo-shops/images"},
    "intro_frames": ["sale-0", "sale-2"],
    "cards_header": {"pill": "GOOD TO KNOW", "title": "Faster at the counter"},
    "cards": [
        {"icon": "keyboard", "title": "Keyboard shortcuts", "text": "F2 search, F4 discount, F8 checkout, Esc cancels the current sale.", "at": [0, 0.0]},
        {"icon": "wifi_off", "title": "Works offline", "text": "Keep selling without internet. Sales sync when it is back.", "at": [1, 0.0]},
        {"icon": "currency_exchange", "title": "More than one currency", "text": "Take cash in the currencies you set up and give the change in one.", "at": [2, 0.0]},
    ],
    "outro": {
        "plan_title": "Download Cave POS for Windows and macOS",
        "plan_sub": "Then add your online shop with Cave Shops",
        "plan_pill": "pos.cave.technology",
        "url": "shops.cave.technology",
    },
    # -- the words (one string per sentence) --------------------------------
    "order": ["intro", "till", "add", "cart", "method", "checkout", "done", "good", "outro"],
    "min_scene": {"intro": 6.0, "outro": 9.5},
    "narration": {
        "intro": [
            "Welcome to Cave POS.",
            "In this short tutorial, you'll make your first sale, from the first item to the receipt.",
        ],
        "till": [
            "This is the till.",
            "Your products are on the left, the cart is on the right, and Checkout is at the bottom.",
        ],
        "add": [
            "Step one. Add items.",
            "Tap a product to put it in the cart.",
            "Or scan a barcode, or type it in the search box, and press Enter.",
            "The F2 key takes you straight to the search box.",
        ],
        "cart": [
            "Step two. Check the cart.",
            "Use plus and minus to change a quantity, and the bin to remove a line.",
        ],
        "method": [
            "Step three. Leave Walk-in Customer for a quick sale, or choose a customer.",
            "Then choose how they pay: cash, card, or due, to add it to a customer's balance.",
        ],
        "checkout": [
            "Step four. Press Checkout, or F8.",
            "Type the amount you received. The change shows right away.",
        ],
        "done": [
            "Step five. Press Confirm.",
            "The sale is saved, and the receipt is ready to print.",
            "You can also send it to your customer on WhatsApp.",
        ],
        "good": [
            "F2 searches, F4 adds a discount, F8 checks out, and Escape cancels the current sale.",
            "Cave POS keeps selling without internet, and syncs your sales later.",
            "And you can take cash in more than one currency.",
        ],
        "outro": [
            "Download Cave POS at pos dot cave dot technology, for Windows and macOS.",
            "Then open your online shop with Cave Shops, at shops dot cave dot technology.",
        ],
    },
    # YouTube chapters: (first scene of the chapter, label). Each must last 10 s or more.
    "chapters": [
        ("intro", "Introduction and the till"),
        ("add", "Steps 1 and 2: Add items and check the cart"),
        ("method", "Steps 3 to 5: Payment, checkout and receipt"),
        ("good", "Faster at the counter"),
        ("outro", "Download Cave POS"),
    ],
    # Facts the video states: check them when you publish.
    "facts": [
        'Buttons and fields are named as in the app today: "Checkout", "Confirm", "Walk-in Customer", Payment Method (Cash, Card, Due), "Amount Tendered", "Change Due", "Order completed!", "WhatsApp receipt".',
        "Shortcuts: F2 jumps to the search box, F4 adds a discount, F8 checks out, Esc cancels the current sale (it asks first when the cart is not empty).",
        "Due needs a customer (not Walk-in) and adds the sale to that customer's balance.",
        "Selling works offline and syncs later; cash can be taken in more than one currency once the currencies are set up in Settings.",
        "The receipt prints on the connected printer, or opens a receipt preview when there is none.",
    ],
}

SCENES = {
    "intro": common.sc_intro,
    "till": lambda b, t, S, spec: sc.sc_till(b, t, S),
    "add": lambda b, t, S, spec: sc.sc_add(b, t, S),
    "cart": lambda b, t, S, spec: sc.sc_cart(b, t, S),
    "method": lambda b, t, S, spec: sc.sc_method(b, t, S),
    "checkout": lambda b, t, S, spec: sc.sc_checkout(b, t, S),
    "done": lambda b, t, S, spec: sc.sc_done(b, t, S),
    "good": common.sc_cards,
    "outro": common.sc_outro,
}


def sfx(tl):
    """(absolute time, cue). Mirrors the timing the scenes use."""
    scenes = {s["name"]: s for s in tl["scenes"]}
    ev = [(s["start"] - 0.05, "whoosh") for s in tl["scenes"][1:]]

    def at(name, rel):
        return scenes[name]["start"] + rel

    # add: a product is tapped, then the barcode is entered
    a1, b1 = sent(scenes["add"], 1)
    a2, b2 = sent(scenes["add"], 2)
    ev += [(at("add", a1 + (b1 - a1) * 0.6), "pop"), (at("add", a2 + (b2 - a2) * 0.93), "pop")]
    # cart: plus is pressed
    a1, b1 = sent(scenes["cart"], 1)
    ev.append((at("cart", a1 + (b1 - a1) * 0.3), "tick"))
    # method: the list opens
    a1, _ = sent(scenes["method"], 1)
    ev.append((at("method", a1 + 0.9), "tick"))
    # checkout: the dialog opens, the amount is typed
    _, b0 = sent(scenes["checkout"], 0)
    a1, b1 = sent(scenes["checkout"], 1)
    ev += [(at("checkout", b0 - 0.2), "tick"), (at("checkout", a1 + (b1 - a1) * 0.5), "tick")]
    # done: Confirm, and the sale is saved
    _, b0 = sent(scenes["done"], 0)
    ev += [(at("done", b0 + 0.1), "tick"), (at("done", b0 + 0.35), "chime")]
    return ev
