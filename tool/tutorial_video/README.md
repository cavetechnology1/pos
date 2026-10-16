# Tutorial videos

Makes a Cave how-to video and everything needed to upload it. The pictures are
the real app (rendered by a Flutter test), the voice, music and sounds are made
here, and the video is drawn in Python and encoded with ffmpeg. Videos are not
stored in the repo.

**Read [STYLE.md](STYLE.md) first.** It is the rulebook; `lint` enforces it.
The channel (name, playlists, About text) is in [channel.json](channel.json), written out
in [CHANNEL.md](CHANNEL.md). The list of video titles (made and next) is [VIDEOS.md](VIDEOS.md).
The prompt to ask for a new video is [PROMPT.md](PROMPT.md) (also in the web console, Platform settings).

## Make a video

```bash
# one time: Python 3.12 or newer with the libraries (a venv is fine) and the voice model
/opt/homebrew/bin/python3.12 -m venv ~/.cave-video
~/.cave-video/bin/pip install pillow numpy imageio-ffmpeg kokoro-onnx soundfile
mkdir -p ~/.cave-video/models && cd ~/.cave-video/models
for f in kokoro-v1.0.onnx voices-v1.0.bin; do
  curl -L -O https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/$f; done
cd -
export PY=~/.cave-video/bin/python FLUTTER_ROOT=/opt/homebrew/Caskroom/flutter/3.29.3/flutter

cd tool/tutorial_video
$PY build.py customer-display            # frames, audio, video, kit, lint
$PY build.py customer-display audio video kit lint   # skip the (slow) Flutter frames
$PY build.py customer-display still 40 /tmp/still.png # one picture, to check a moment
```

Output: `out/<slug>/kit/` (or `TUTORIAL_KIT=...`). It holds the video, the
voice-only copy, the thumbnail, captions, upload notes and the script. The English voice is Kokoro (a neural voice, `af_heart`, about 330 MB, local, nothing is
sent anywhere); change it per video with `"voice": {"voice": "af_bella"}` in `spec.py`. Arabic uses
the macOS `say` voice for now, so the build needs a Mac.

Environment: `TUTORIAL_OUT` (work folder), `TUTORIAL_KIT` (final folder),
`TUTORIAL_FRAMES` (reuse a folder of app screens), `FLUTTER_ROOT`.

## Make the next one

1. **Pick one task** a shop owner does, and write the steps (STYLE.md, "The shape").
2. **Frames.** Cave POS: copy `tool_screens/tutorial_first_sale_test.dart` (it uses the shared demo shop in
   `tool_screens/tutorial_harness.dart`), change what it taps and captures. Cave Shops (web): copy
   `shops.cave.technology/tool_screens/tutorial_create_shop.mjs` (real app in Chrome on local emulators; set
   `"frames_web"` in the spec, setup in that folder's README). Every screenshot is named (`till-1`, `settings-on` ...) and
   written as `<name>-<lang>.png`. Use the demo shop only.
3. **Folder.** Copy `videos/customer_display/` to `videos/<new_slug>/` (use
   underscores in the folder, hyphens in the `slug`).
4. **`spec.py`.** Change the metadata (title, hook, learn, links, tags, hashtags,
   thumbnail), the `narration` (one string per sentence), the `chapters`, the
   `facts`, and the `SCENES` and `sfx` functions.
5. **`scenes.py`.** Reuse the pieces in `lib/draw.py` (`Mon`, `header`, `chip`,
   `ring`, `callout`, `two_screens`, `arrow_chip`, `seq`) and the shared scenes in
   `lib/common_scenes.py` (`sc_intro`, `sc_cards`, `sc_outro`). Only write what is
   new to this video.
6. `build.py <slug> still <seconds> out.png` for the moments you doubt, then the full build.
7. Fix whatever `lint` reports. Do not change `lib/` or STYLE.md for one video; if
   a rule is wrong for every video, change it once and say so in the commit.

## Layout

```
STYLE.md            the rulebook
PROMPT.md           the prompt to ask for a new video (also in the web console)
VIDEOS.md           the list of video titles: made, published, next
channel.json        channel name, handle options, About, playlists, defaults
CHANNEL.md          the channel written out (made from channel.json)
build.py            the command line
lib/draw.py         the look: colours, fonts, monitor frame, pills, rings, header, footer
lib/common_scenes.py   intro, cards, outro: the same for every video
lib/audio.py        voice, music, cues, ducking, master (-16 LUFS)
lib/engine.py       timeline, frames, encoding
lib/kit.py          thumbnail, title, description, chapters, notes, CHANNEL.md
lib/lint.py         the style checks
videos/<slug>/      spec.py (words + metadata) and scenes.py (this video's pictures)
```
