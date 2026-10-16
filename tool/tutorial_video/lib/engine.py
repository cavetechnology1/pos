"""Loads a video spec, draws frames from the timeline, encodes the video."""
import importlib, json, os, subprocess, sys
import imageio_ffmpeg
from PIL import Image

from lib import draw
from lib.draw import W, H, FPS, BG, cfg, ease, footer, asset, POS_LOGO_REL

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FF = imageio_ffmpeg.get_ffmpeg_exe()


def load_spec(slug):
    """slug 'customer-display' -> videos/customer_display/spec.py"""
    if HERE not in sys.path:
        sys.path.insert(0, HERE)
    mod = importlib.import_module(f"videos.{slug.replace('-', '_')}.spec")
    return mod


def out_dir(slug):
    d = os.environ.get("TUTORIAL_OUT") or os.path.join(HERE, "out")
    d = os.path.join(d, slug)
    os.makedirs(d, exist_ok=True)
    return d


# The product's name and logo for the footer, intro and outro (a new product adds one line).
PRODUCT_LOOK = {
    "cave-pos": ("Cave POS", lambda: asset(POS_LOGO_REL)),
    "cave-shops": ("Cave Shops", lambda: os.path.abspath(os.path.join(cfg.pos_dir, "..", "shops.cave.technology", "public", "logos", "cave-shops-v2.png"))),
}


def configure(spec, out):
    cfg.lang = spec["language"]
    cfg.frames_dir = os.environ.get("TUTORIAL_FRAMES") or os.path.join(out, "frames")
    name, logo_path = PRODUCT_LOOK[spec["product"]]
    cfg.product_logo = logo_path()
    cfg.footer_text = {"en": name + "  ·  " + spec["title_display"] + " tutorial"}.get(spec["language"], "")
    tl = json.load(open(os.path.join(out, "timeline.json")))
    cfg.total = tl["total"]
    return tl


class Renderer:
    def __init__(self, mod, out):
        self.spec = mod.SPEC
        self.scenes_fn = mod.SCENES
        self.tl = configure(self.spec, out)
        self.sc = {s["name"]: s for s in self.tl["scenes"]}

    def scene(self, name, T):
        S = self.sc[name]
        base = Image.new("RGB", (W, H), BG)
        self.scenes_fn[name](base, T - S["start"], S, self.spec)
        return base

    def frame_at(self, T):
        active = [s for s in self.tl["scenes"] if s["start"] <= T < s["start"] + s["dur"]] or [self.tl["scenes"][-1]]
        img = self.scene(active[0]["name"], T)
        if len(active) > 1:
            inc = active[-1]
            a = ease((T - inc["start"]) / self.tl["overlap"])
            img = Image.blend(img, self.scene(inc["name"], T), a) if a < 1 else self.scene(inc["name"], T)
        footer(img, T)
        return img


def render_video(mod, out, mp4, audio):
    r = Renderer(mod, out)
    n = int(r.tl["total"] * FPS)
    cmd = [FF, "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
           "-i", audio,
           "-c:v", "libx264", "-preset", "slow", "-crf", "17", "-pix_fmt", "yuv420p", "-profile:v", "high", "-level", "4.2",
           "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
           "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-shortest", "-movflags", "+faststart", mp4]
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    for i in range(n):
        proc.stdin.write(r.frame_at(i / FPS).tobytes())
        if i % 300 == 0:
            print(f"  frame {i}/{n}", flush=True)
    proc.stdin.close()
    proc.wait()
    if proc.returncode:
        raise SystemExit("ffmpeg failed")


def remux(video_mp4, audio_wav, dst):
    """The same picture with another sound (the picture is copied, so it is fast)."""
    subprocess.run([FF, "-y", "-loglevel", "error", "-i", video_mp4, "-i", audio_wav, "-map", "0:v", "-map", "1:a",
                    "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-shortest", "-movflags", "+faststart", dst], check=True)
