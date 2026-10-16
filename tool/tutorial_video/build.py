#!/usr/bin/env python3
"""Builds a tutorial video and its whole upload kit.

  python build.py <slug> [stage ...]      stages: frames audio video kit lint  (default: all)
  python build.py <slug> still <seconds> <out.png>
  python build.py --channel               rewrite CHANNEL.md from channel.json

Environment
  TUTORIAL_OUT      where intermediate files go (default tool/tutorial_video/out)
  TUTORIAL_KIT      where the finished kit goes (default out/<slug>/kit)
  TUTORIAL_FRAMES   the folder of real-app PNGs (default out/<slug>/frames)
  FLUTTER_ROOT      the Flutter SDK (for the Material icon font and the frames test)
"""
import os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from lib import engine, audio, kit, lint  # noqa: E402


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    if sys.argv[1] == "--channel":
        open(os.path.join(HERE, "CHANNEL.md"), "w").write(kit.channel_doc())
        print("wrote CHANNEL.md")
        return
    slug = sys.argv[1]
    stages = sys.argv[2:] or ["frames", "audio", "video", "kit", "lint"]
    mod = engine.load_spec(slug)
    spec = mod.SPEC
    out = engine.out_dir(slug)
    dest = os.environ.get("TUTORIAL_KIT") or os.path.join(out, "kit")
    pos = os.path.abspath(os.path.join(HERE, "..", ".."))

    if stages[0] == "still":
        engine.configure(spec, out)
        engine.Renderer(mod, out).frame_at(float(stages[1])).save(stages[2])
        return

    if "frames" in stages:
        frames = os.environ.get("TUTORIAL_FRAMES") or os.path.join(out, "frames")
        os.makedirs(frames, exist_ok=True)
        env = dict(os.environ, SCREENS_OUT=frames, TUTORIAL_LANG=spec["language"])
        for k, v in spec.get("frames_env", {}).items():
            env[k] = os.path.abspath(os.path.join(pos, v))
        if "frames_web" in spec:
            # the real web app in Chrome against local emulators (shops.cave.technology/tool_screens)
            shops = os.path.abspath(os.path.join(pos, "..", "shops.cave.technology"))
            print("== frames: capturing the real web app (emulators + Chrome)")
            subprocess.run([os.path.join(shops, "tool_screens", "run_tutorial_frames.sh"), spec["frames_web"]], cwd=shops, env=env, check=True)
        else:
            print("== frames: rendering the real app screens (flutter test)")
            subprocess.run(["flutter", "test", spec["frames_test"]], cwd=pos, env=env, check=True)

    if "audio" in stages:
        print("== audio: voice, music, cues, master")
        audio.build_audio(spec, out, mod.sfx)

    if "video" in stages:
        print("== video: drawing and encoding")
        engine.render_video(mod, out, os.path.join(out, "video.mp4"), os.path.join(out, "master.wav"))
        engine.remux(os.path.join(out, "video.mp4"), os.path.join(out, "master_voice.wav"), os.path.join(out, "video-no-music.mp4"))

    if "kit" in stages:
        print("== kit")
        import json
        tl = json.load(open(os.path.join(out, "timeline.json")))
        engine.configure(spec, out)
        print("   ", kit.write_kit(spec, tl, out, dest))

    if "lint" in stages:
        import json
        tl = json.load(open(os.path.join(out, "timeline.json")))
        problems, notes = lint.check(spec, tl, dest)
        print("== lint")
        print("\n".join(notes + problems))
        if problems:
            raise SystemExit(f"{len(problems)} rule(s) broken")
        print("All style rules pass.")


if __name__ == "__main__":
    main()
