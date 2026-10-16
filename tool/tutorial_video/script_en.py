# The narration, scene by scene. One string per sentence: each sentence is spoken
# on its own so the pictures can follow the words exactly.
VOICE = "Flo (English (US))"
RATE = 172  # words per minute: a little slower than default, for a tutorial

SCENES = {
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
        "The customer display is included in the POS, Pro, and Multi-branch plans, or add it for three dollars a month.",
        "Learn more at pos dot cave dot technology.",
    ],
}
ORDER = ["intro", "what", "connect", "settings", "sell", "pay", "thanks", "good", "outro"]
