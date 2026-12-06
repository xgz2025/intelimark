#!/usr/bin/env python3
#
#  Copyright © 2026 Gaoliang Luo. All rights reserved.
#
#  This software and associated documentation are proprietary
#  and confidential. Unauthorized copying, modification,
#  distribution, or use of this software is strictly prohibited.
#
#  Created by Gaoliang Luo.
#
# The guides' Shorts: one 1080x1920 video per feature, about 20 to 30 s, for YouTube
# Shorts (and TikTok or Reels). A hook over the payoff in the first two seconds, then each
# step as a numbered line over a quicker cut of the guide's recordings, in an iPhone, and
# a closing card. The words stay out of the Shorts overlay (the bottom and the right edge).
# Under it, the promo films' upbeat track with a whoosh on each cut.
#
# Besides each video it writes a cover (1080x1920) and the Shorts title, description and tags.
#   shorts.py [name ...]      names: see copy_guides.SHORTS; none builds them all
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import guides as g  # noqa: E402
from guides import audio, words  # noqa: E402

OUT = os.path.join(g.OUT, "shorts")
WORK = os.path.join(g.WORK, "shorts")
W, H, FPS = 1080, 1920, 30
FADE = 0.15
END = 3.2
# The phone: its screen at the recordings' shape, under the words.
SW, SH = 620, 1348
BEZEL = 15
PX, PY = (W - SW) // 2, 470
SCREEN_R = 84
TEXT_W = 900


def background():
    grad = Image.new("RGB", (1, H))
    for y in range(H):
        t = y / (H - 1)
        grad.putpixel((0, y), tuple(int(g.CREAM_TOP[i] + (g.CREAM_BOTTOM[i] - g.CREAM_TOP[i]) * t) for i in range(3)))
    return grad.resize((W, H)).convert("RGBA")


def phone(canvas):
    box = (PX - BEZEL, PY - BEZEL, PX + SW + BEZEL, PY + SH + BEZEL)
    g.shadow(canvas, box, SCREEN_R + BEZEL, blur=34, offset=22, alpha=95)
    ImageDraw.Draw(canvas).rounded_rectangle(box, SCREEN_R + BEZEL, fill=(24, 24, 28, 255))


def lines_fitted(text, weight, size, width, max_lines):
    while True:
        f = g.font(weight, size)
        lines = g.wrap(text, f, width)
        if len(lines) <= max_lines or size <= 44:
            return f, lines
        size -= 4


def frame(short, step, number, path):
    """The words over the phone: the hook, or a step's number and line (and Pro)."""
    canvas = background()
    draw = ImageDraw.Draw(canvas)
    phone(canvas)
    if step is None:
        first, second = short["hook"]
        f1, l1 = lines_fitted(first, "black", 92, TEXT_W, 1)
        f2, l2 = lines_fitted(second, "black", min(f1.size, 76), TEXT_W, 1)
        rows = [(l, f1, g.INK) for l in l1] + [(l, f2, g.CORAL) for l in l2]
    else:
        f, lines = lines_fitted(step["title"], "bold", 80, TEXT_W - 40, 2)
        rows = [(l, f, g.INK) for l in lines]
    height = sum(round(f.size * 1.12) for _, f, _ in rows) + (96 if step is not None else 0)
    y = max(150, (PY - 40 - height) // 2 + 40)
    if step is not None:
        # The step's number in a coral disc, and Pro beside it.
        d = 76
        x = W // 2 - (d + (130 if step["pro"] else 0)) // 2
        draw.ellipse((x, y, x + d, y + d), fill=g.CORAL)
        draw.text((x + d / 2, y + d / 2 + 2), str(number), font=g.font("black", 46), fill=(255, 255, 255), anchor="mm")
        if step["pro"]:
            g.pill(draw, x + d + 20, y + 14, "PRO", size=30)
        y += 96
    for line, f, color in rows:
        draw.text((W // 2, y), line, font=f, fill=color, anchor="ma")
        y += round(f.size * 1.12)
    if step is not None and step.get("still"):
        g.fill_window(canvas, g.screen_image(*step["still"]), (PX, PY, SW, SH), SCREEN_R)
    else:
        g.punch(canvas, (PX, PY, PX + SW - 1, PY + SH - 1), SCREEN_R)
    canvas.save(path)


def closing(name, short, path):
    canvas = background()
    draw = ImageDraw.Draw(canvas)
    y = 430
    mark = g.icon(260)
    canvas.alpha_composite(mark, ((W - 260) // 2, y))
    y += 300
    draw.text((W // 2, y), "Laterwise", font=g.font("black", 110), fill=g.INK, anchor="ma")
    y += 150
    draw.text((W // 2, y), "Save it now.", font=g.font("bold", 64), fill=g.INK, anchor="ma")
    y += 80
    draw.text((W // 2, y), "It comes back when it matters.", font=g.font("bold", 56), fill=g.CORAL, anchor="ma")
    y += 150
    f = g.font("semi", 44)
    text = "Search “Laterwise” on the App Store"
    w = f.getlength(text) + 80
    draw.rounded_rectangle(((W - w) / 2, y, (W + w) / 2, y + 96), 48, fill=g.INK)
    draw.text((W // 2, y + 48), text, font=f, fill=(255, 255, 255), anchor="mm")
    y += 150
    draw.text((W // 2, y), "iPhone · iPad · Mac", font=g.font("medium", 40), fill=g.GREY, anchor="ma")
    y += 70
    f = g.font("medium", 34)
    for line in g.wrap(short["closing"], f, TEXT_W):
        draw.text((W // 2, y), line, font=f, fill=g.GREY, anchor="ma")
        y += 46
    canvas.convert("RGB").save(path)


ENCODE = ["-an", "-c:v", "libx264", "-preset", "medium", "-crf", "16", "-r", str(FPS), "-pix_fmt", "yuv420p"]


def footage(frame_png, c, hold, out):
    """A cut in the phone's window (with its blurs), and `hold` s of its last frame."""
    path = os.path.join(g.ROOT, c["src"])
    size = g.size_of(path)
    cw, ch, cx, cy = g.fitted_crop(size, SW / SH, c.get("crop"))
    graph, label = ["[0:v]setpts=PTS-STARTPTS[s0]"], "[s0]"
    for i, (t0, t1, bx, by, bw, bh) in enumerate(c.get("blur", [])):
        X, Y = int(bx * size[0]) // 2 * 2, int(by * size[1]) // 2 * 2
        BW, BH = int(bw * size[0]) // 2 * 2, int(bh * size[1]) // 2 * 2
        graph.append(f"{label}split[a{i}][b{i}];[b{i}]crop={BW}:{BH}:{X}:{Y},boxblur=28:3[k{i}];"
                     f"[a{i}][k{i}]overlay={X}:{Y}:enable='between(t,{t0 - c['start']:.3f},{t1 - c['start']:.3f})'[s{i + 1}]")
        label = f"[s{i + 1}]"
    graph.append(f"{label}setpts=PTS/{c['speed']},fps={FPS},crop={cw}:{ch}:{cx}:{cy},scale={SW}:{SH}:flags=lanczos,"
                 f"setsar=1,tpad=stop_mode=clone:stop_duration={hold:.3f}[v];"
                 f"color=c=white:s={W}x{H}:r={FPS}[bg];[bg][v]overlay={PX}:{PY}:shortest=1[b];"
                 f"[b][1:v]overlay=0:0:shortest=1,format=yuv420p[out]")
    g.run(["ffmpeg", "-y", "-v", "error", "-ss", f"{c['start']}", "-to", f"{c['end']}", "-i", path,
           "-loop", "1", "-i", frame_png, "-filter_complex", ";".join(graph), "-map", "[out]", *ENCODE, out])


def still(png, seconds, out, zoom=0.02):
    frames = round(seconds * FPS)
    g.run(["ffmpeg", "-y", "-v", "error", "-loop", "1", "-framerate", str(FPS), "-t", f"{seconds}", "-i", png,
           "-vf", f"scale={W * 2}:{H * 2},zoompan=z='1+{zoom}*on/{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)'"
                  f":d=1:s={W}x{H}:fps={FPS},format=yuv420p", *ENCODE, out])


def reading(text):
    return 1.1 + 0.2 * len(text.split())


def build(name):
    short = words.SHORTS[name]
    os.makedirs(WORK, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(g.WORK, exist_ok=True)
    clips = []                  # (path, seconds)
    firsts = []                 # index of each part's first clip: the hook, the steps, the end
    png = os.path.join(WORK, f"{name}_hook.png")
    frame(short, None, 0, png)
    hook = short["hook_cut"]
    play = (hook["end"] - hook["start"]) / hook["speed"]
    path = os.path.join(WORK, f"{name}_hook.mp4")
    footage(png, hook, max(0.3, reading(" ".join(short["hook"])) - play), path)
    firsts.append(len(clips))
    clips.append((path, g.duration_of(path)))
    for i, step in enumerate(short["steps"]):
        png = os.path.join(WORK, f"{name}_{i}.png")
        frame(short, step, i + 1, png)
        firsts.append(len(clips))
        if not step["cuts"]:
            path = os.path.join(WORK, f"{name}_{i}.mp4")
            still(png, max(2.2, reading(step["title"])), path, zoom=0.012)
            clips.append((path, g.duration_of(path)))
            continue
        plays = sum((c["end"] - c["start"]) / c["speed"] for c in step["cuts"])
        hold = max(0.35, reading(step["title"]) - plays)
        for k, c in enumerate(step["cuts"]):
            path = os.path.join(WORK, f"{name}_{i}_{k}.mp4")
            footage(png, c, hold if k == len(step["cuts"]) - 1 else 0.0, path)
            clips.append((path, g.duration_of(path)))
    png = os.path.join(WORK, f"{name}_end.png")
    closing(name, short, png)
    path = os.path.join(WORK, f"{name}_end.mp4")
    still(png, END, path)
    firsts.append(len(clips))
    clips.append((path, END))

    starts, t = [], 0.0
    for k, (_, seconds) in enumerate(clips):
        if k:
            t -= FADE
        starts.append(t)
        t += seconds
    total = t
    graph, label = [], "[0:v]"
    for k in range(1, len(clips)):
        graph.append(f"{label}[{k}:v]xfade=transition=fade:duration={FADE}:offset={starts[k]:.3f}[x{k}]")
        label = f"[x{k}]"
    graph.append(f"{label}format=yuv420p[v]")

    # Sound: the promo track (its drop as the first step comes in, its home chord on the
    # closing card), a whoosh on each part, a pop as each step's words land.
    drop, outro = starts[firsts[1]], starts[firsts[-1]]
    music = audio.track(total, drop, outro)
    cues = [(starts[f] - 0.18, "whoosh", 0.8) for f in firsts[1:]]
    cues += [(starts[f] + 0.1, "pop", 1.0) for f in firsts[1:-1]]
    for i, kind in short.get("sfx", {}).items():
        step_clips = firsts[i + 1:i + 3]
        at = starts[step_clips[0]] + (starts[step_clips[1]] - starts[step_clips[0]]) * 0.45
        cues.append((at, kind, 1.0))
    cues.append((outro + 0.05, "hit", 0.6))
    fx = audio.effects(total, cues)
    mix = np.tanh((music * 0.8 + fx) * 1.1) / np.tanh(1.1)
    wav = os.path.join(WORK, f"{name}.wav")
    audio.write_wav(wav, mix * 0.9)

    video = os.path.join(OUT, f"{name}_short.mp4")
    inputs = sum((["-i", p] for p, _ in clips), [])
    g.run(["ffmpeg", "-y", "-v", "error", *inputs, "-i", wav, "-filter_complex", ";".join(graph),
           "-map", "[v]", "-map", f"{len(clips)}:a", "-t", f"{total:.3f}",
           "-c:v", "libx264", "-profile:v", "high", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p",
           "-r", str(FPS), "-c:a", "aac", "-b:a", "192k", "-ar", "48000",
           "-af", "loudnorm=I=-14:TP=-1.5:LRA=9", "-movflags", "+faststart", video])
    # The cover: the hook's frame, with the phone showing the payoff.
    cover = Image.open(os.path.join(WORK, f"{name}_hook.png")).convert("RGBA")
    g.fill_window(cover, g.screen_image(hook["src"], hook["start"] + (hook["end"] - hook["start"]) * 0.6),
                  (PX, PY, SW, SH), SCREEN_R)
    cover.convert("RGB").save(os.path.join(OUT, f"{name}_short_cover.png"), optimize=True)
    text = short["description"] + "\n\n" + words.FOOTER.split("\n\n")[1] + "\n\n#Shorts #Laterwise #iPhone"
    data = {"title": short["title"], "description": text, "tags": short["tags"], "duration": round(total, 1)}
    with open(os.path.join(OUT, f"{name}_short_youtube.txt"), "w", encoding="utf-8") as f:
        f.write(f"TITLE\n{data['title']}\n\nDESCRIPTION\n{text}\n\nTAGS\n{', '.join(data['tags'])}\n")
    with open(os.path.join(OUT, f"{name}_short_youtube.json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    print(video, f"{total:.1f}s")


if __name__ == "__main__":
    for name in sys.argv[1:] or list(words.SHORTS):
        build(name)
