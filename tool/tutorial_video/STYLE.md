# Cave tutorial videos: the style

Every Cave tutorial must look, sound and read like the first one
(`videos/customer_display`). This page is the rulebook. The code (`lib/`) makes
most of it automatic, and `python build.py <slug> lint` checks the rest, so a
video that passes both is on style.

## What a tutorial is

- **One task, one video.** A viewer finishes it knowing how to do one thing.
- **1 to 2 minutes** (the lint accepts 1 to 4). Longer means two videos.
- **Real screens only.** Every picture of the app is rendered by the app itself
  (the Flutter frames test), never drawn by hand, never a stock photo.
- **The demo shop only** ("Corner Shop", from `docs/demo-shops`). Never a real
  customer, shop, phone number, email or price list. **No personal names or emails on
  screen**, not even invented ones that look real: the demo owner is "Demo Owner", the
  cashier "Demo Cashier", emails are `owner@example.com` and are never shown (leave an
  email field empty on screen, or show it masked). Check every frame before you build.
- **Everyone is "you".** Plain words, present tense, no jargon, no hype.

## The shape (in this order)

| Part | What it is | Made by |
|---|---|---|
| Intro (6 to 10 s) | Product logo, display title in Hero, one-line subtitle, the two screens filling in | `common_scenes.sc_intro` |
| Overview (10 s) | One picture that shows the result before the steps | the video |
| Steps | "Step 1" ... "Step n": a teal step pill, a title, a one-line subtitle, then the picture | the video, with `header()` |
| Good to know (10 s, optional) | Up to three icon cards (privacy, languages, devices) | `common_scenes.sc_cards` |
| Outro (10 to 12 s) | Title, a pointer to the live plans (no price), the website, **Powered by [Cave mark] Cave** | `common_scenes.sc_outro` |

Steps are numbered in the order a person does them. A step is one action. Five
steps is plenty.

## Look

- **Background** `#F8F8F8`, text navy `#182643`, muted `#525C72`, actions
  lagoon `#047283`, highlight teal `#179D9F`, tint `#DDF4EE`. These are the Cave
  design-system tokens; do not add colours.
- **Fonts** Hero for the display title only; Poppins (SemiBold titles, Regular
  text, Medium labels). Never anything else. Arabic: Almarai Light at about 1.18
  times the English size, right to left (not built yet, see "Arabic").
- **Screens** always inside the monitor frame (`Mon`), with a soft shadow. Two
  screens side by side have a teal arrow between them. The customer's screen is
  always on the right.
- **Highlights** a pulsing teal ring on exactly what to press, and a teal
  label pill ("Show on a second monitor") that names it. One highlight at a time.
- **Motion** every element fades and rises 26 px over about half a second,
  scenes dissolve for 0.35 s, the camera moves with a smooth ease. No bounces,
  no spins, no zoom-ins on faces, nothing faster than a third of a second.
- **Footer** the product logo and "Cave POS · <title> tutorial" bottom left, a
  thin teal progress line along the very bottom. Nothing else.
- **Text on screen** short. A title is 2 to 6 words. A label is 2 to 5 words.
  Never put the whole narration on screen (that is what the captions are for).
- **Safe area** keep everything 96 px from the left and right edges and out of
  the bottom 90 px (the footer).

## Sound

Three layers, all made in `lib/audio.py`, nothing to license:

1. **Voice** a warm, natural female voice of about 30 years (English: Kokoro
   "af_heart", a neural voice that runs on this Mac), one sentence at a time, about
   3 words a second. Each sentence has at most 28 words. Spell abbreviations
   the way they are said ("P O S"): `_pronounce()` in `lib/audio.py`.
2. **Music** a soft pad, a kalimba-like arpeggio and a light bass, in C major at
   64 bpm. It sits about 11 dB under the voice and dips further while someone is
   speaking, swells in the gaps, fades in over 1 s and out over 3 s.
3. **Cues** tiny sounds that tie the picture to the sound: a pop when an item
   appears, a tick when a switch flips, a click-and-rise when a cable is plugged
   in, a chime at the thank-you, a soft whoosh between scenes. One per event,
   never more.

Mastered to **-16 LUFS** with a true peak under **-1.5 dBFS**. There is no
silence of 2.5 s or more anywhere. Every video also gets a **voice-only** copy
(no music, no cues) in case the music is not wanted.

## The words

- **Pattern** "Step two. Open Settings, then Customer display." Short imperative,
  then the detail. Name the button exactly as it is on screen.
- **Say what the customer sees, not how the code works.** "The total keeps up",
  not "the stream updates".
- **Money** write it the way it is spoken: "three dollars a month".
- **Website** "pos dot cave dot technology".
- **Names** Cave POS, Cave Shops, Cave (the company and the account). In Arabic:
  نقطة مبيع كهف, متاجر كهف, كهف. Never "Cave POS" in Arabic text.
- **Never state a price, a plan name or a limit.** They change and the video does
  not. Say "part of selected plans, or add it to any plan" and send people to the
  live plans page (shops.cave.technology). The lint rejects currency amounts,
  "a month" and plan names in the title, description, narration and outro.
- **Never** promise what is not in the app today, or mention a competitor.

## The kit (what every video ships with)

`python build.py <slug>` writes one folder, built from the same templates every
time:

| File | Rule |
|---|---|
| `<slug>.mp4` | 1920x1080, 30 fps, H.264 High, AAC 48 kHz stereo, -16 LUFS |
| `<slug>-voice-only.mp4` | the same picture, voice only |
| `thumbnail-1280x720.jpg` | teal split, the Cave POS badge on white, a **three-line** Hero title, a white chip with the video's type, the real screen in a monitor. Under 2 MB |
| `captions-<lang>.srt` | one cue per sentence, timed to the voice |
| `youtube-upload-notes.md` | title, description, tags, pinned comment, upload settings, facts to check |
| `script-<lang>.txt` | the narration |

### Title

`<Product> Tutorial: <what you get>` and 70 characters or fewer. Example:
"Cave POS Tutorial: Customer Display on a Second Screen". The product comes first
because the channel holds several products.

### Description (always in this order)

1. **A hook, one line, 125 characters or fewer.** It is the only part search shows.
2. **A paragraph** of what the viewer will learn, in the order of the video.
3. **Chapters** from `0:00`, at least 3, each at least 10 s (YouTube's rule).
4. **The plan line** (a pointer to the live plans, never a price or a plan name).
5. **Links**: download, the help article, the product site, the other product.
6. **Powered by Cave** with the company link.
7. **Three hashtags** (YouTube shows the first three).

### Tags

8 or more, under 450 characters together: the product, the feature, the words a
shop owner would type ("customer display", "second screen POS"), the business
types that use it ("cafe POS", "retail POS"), and the place ("Lebanon POS").

### Upload settings

Channel: Cave. Playlist: the product's. Category: Education. Not made for kids.
First **Unlisted**; check on a phone and a TV; then Public. Captions uploaded.
Pinned comment with the download link. End screen on the last 10 to 20 seconds
linking the next video of the playlist.

## Arabic

One channel, two languages, never mixed in one video. An Arabic video is a new
folder (`videos/<slug>_ar/`) with its own spec and narration, `language: "ar"`,
Arabic frames from the frames test (`TUTORIAL_LANG=ar`), the Arabic product
names, and a human voice recording is preferred (the built-in Arabic voice is
flat; a neural Arabic voice can replace it later). The lint already rejects Latin product names in Arabic titles and
descriptions. The right-to-left layout of the scenes is not built yet: mirror
`lib/draw.py` and the scenes (left and right swap, arrows flip) before the first
Arabic video.

## Before you publish

1. `python build.py <slug> lint` prints "All style rules pass."
2. Watch it once with sound on a phone speaker and once on headphones.
3. Check every "fact" in `youtube-upload-notes.md` against the live app and site.
4. Upload as Unlisted. Check the chapters, the captions and the thumbnail.
5. Make it Public, then mark the video Published in `VIDEOS.md` with its YouTube link.
