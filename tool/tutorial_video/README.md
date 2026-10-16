# Tutorial videos

Builds a how-to video from the real app screens: the screens are rendered by a
Flutter test (so they are the app's own pixels), the voice is the macOS
`say` command, and the video is drawn with Python and encoded with ffmpeg.
Nothing here is shipped; the videos are not in the repo.

First tutorial: **Customer display** (English, about 1:43).

```bash
# 1. The real screens (1920x1080 PNGs): the till, the customer display, Settings.
export FLUTTER_ROOT=/opt/homebrew/Caskroom/flutter/3.29.3/flutter
SCREENS_OUT=/tmp/tut/frames IMAGES=../shops.cave.technology/docs/demo-shops/images \
  flutter test tool_screens/tutorial_customer_display_test.dart

# 2. A Python with Pillow, numpy and imageio-ffmpeg (a venv is fine).
python3 -m venv /tmp/tut/venv && /tmp/tut/venv/bin/pip install pillow numpy imageio-ffmpeg

# 3. Speak the script and lay out the timeline (writes timeline.json, narration.wav, captions.srt).
cd tool/tutorial_video && /tmp/tut/venv/bin/python audio.py

# 4. Look at a still, then render the video.
TUTORIAL_FRAMES=/tmp/tut/frames /tmp/tut/venv/bin/python make_video.py still 40 /tmp/still.png
TUTORIAL_FRAMES=/tmp/tut/frames /tmp/tut/venv/bin/python make_video.py render /tmp/tutorial.mp4
TUTORIAL_FRAMES=/tmp/tut/frames /tmp/tut/venv/bin/python make_video.py thumb /tmp/thumb.png
```

- The words are in `script_en.py` (one string per sentence). The pictures follow the
  sentences, so change the words and re-run step 3 and 4.
- `make_video.py` holds one function per scene. It uses the Cave fonts in `assets/fonts`
  and the Cave POS logo.
- Output for YouTube: 1920x1080, 30 fps, H.264 High, AAC 48 kHz, about -16 LUFS.
- Only the demo shop ("Corner Shop") appears on screen. Never record a real shop.
