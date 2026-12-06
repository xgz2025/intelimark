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
# The YouTube user guides: one 1920x1080 video per feature (highlights, saving articles,
# price comparison, the price tracker, book scanning), made from the screen recordings
# in xgz2025/Laterwise_screenshots. Each opens with a title card, then one step at a time:
# the recording in an iPhone (or a Mac window) on the left, the step's number, what to do
# and why on the right, a progress bar under it; tips between steps; a closing card. Under
# it, a calm music bed synthesised here, with a soft pop on each step.
#
# Besides each video it writes a 1280x720 thumbnail, subtitles (English, Japanese and
# Simplified Chinese, timed to the steps) and the YouTube title, description with
# chapters, and tags.
#   guides.py [name ...]      names: see GUIDES; none builds them all
import json
import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(REPO, "scripts", "promo"))
import audio  # noqa: E402  (the promo films' synthesiser)
import copy_guides as words  # noqa: E402

ROOT = os.environ.get("SCREENSHOTS_DIR", os.path.expanduser("~/laterwise_screenshots"))
OUT = os.environ.get("OUTPUT_DIR", os.path.join(HERE, "out"))
WORK = os.path.join(OUT, "work")
ICON = os.path.join(REPO, "App/Shared/Assets.xcassets/AppIcon.appiconset/AppIcon-iOS.png")
INTER = os.environ.get("INTER_DIR", "/usr/share/fonts/opentype/inter/")

W, H, FPS = 1920, 1080, 30
STEP_FADE = 0.4      # between steps
CUT_FADE = 0.2       # between two recordings within a step
CARD_IN, CARD_OUT = 4.5, 6.0

CORAL = (232, 85, 63)
INK = (28, 28, 32)
GREY = (98, 98, 108)
LIGHT = (226, 214, 208)
CREAM_TOP, CREAM_BOTTOM = (255, 238, 230), (255, 250, 247)

# The iPhone, on the left: its screen (the recording's shape) inside a thin bezel.
SW, SH = 470, 1022
BEZEL = 13
PX, PY = 300 - SW // 2 + 160, (H - SH) // 2
SCREEN_R = 62
# The words, on the right.
TX, TW = 900, 880
# A Mac recording, wide across the top, with the words under it.
MAC_MAX_W, MAC_MAX_H, MAC_Y = 1720, 700, 56


def font(weight, size):
    name = {"bold": "InterDisplay-Bold.otf", "semi": "Inter-SemiBold.otf", "medium": "Inter-Medium.otf",
            "black": "InterDisplay-Black.otf"}[weight]
    return ImageFont.truetype(INTER + name, size)


def wrap(text, f, width):
    """Lines of `text` that fit `width` in font `f`."""
    lines = []
    for paragraph in text.split("\n"):
        line = ""
        for word in paragraph.split(" "):
            trial = (line + " " + word).strip()
            if f.getlength(trial) <= width or not line:
                line = trial
            else:
                lines.append(line)
                line = word
        lines.append(line)
    return lines


def background():
    grad = Image.new("RGB", (1, H))
    for y in range(H):
        t = y / (H - 1)
        grad.putpixel((0, y), tuple(int(CREAM_TOP[i] + (CREAM_BOTTOM[i] - CREAM_TOP[i]) * t) for i in range(3)))
    return grad.resize((W, H)).convert("RGBA")


def icon(size):
    image = Image.open(ICON).convert("RGBA").resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), round(size * 0.225), fill=255)
    image.putalpha(mask)
    return image


def shadow(canvas, box, radius, blur=26, offset=16, alpha=80):
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    x0, y0, x1, y1 = box
    ImageDraw.Draw(layer).rounded_rectangle((x0, y0 + offset, x1, y1 + offset), radius, fill=(110, 35, 15, alpha))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(blur)))


def pill(draw, x, y, text, fill=CORAL, color=(255, 255, 255), size=26):
    f = font("bold", size)
    w = f.getlength(text)
    h = round(size * 1.55)
    draw.rounded_rectangle((x, y, x + w + size * 1.1, y + h), h // 2, fill=fill)
    draw.text((x + size * 0.55, y + h / 2), text, font=f, fill=color, anchor="lm")
    return x + w + size * 1.1


def punch(canvas, box, radius):
    """Clears a rounded window in `canvas`, for the footage under it."""
    hole = Image.new("L", canvas.size, 255)
    ImageDraw.Draw(hole).rounded_rectangle(box, radius, fill=0)
    canvas.putalpha(Image.composite(canvas.getchannel("A"), Image.new("L", canvas.size, 0), hole))


def phone_frame(canvas):
    """The iPhone's body around the screen's window (the window itself is left for the
    footage, or filled by `still`)."""
    x0, y0, x1, y1 = PX - BEZEL, PY - BEZEL, PX + SW + BEZEL, PY + SH + BEZEL
    shadow(canvas, (x0, y0, x1, y1), SCREEN_R + BEZEL, blur=30, offset=20, alpha=95)
    ImageDraw.Draw(canvas).rounded_rectangle((x0, y0, x1, y1), SCREEN_R + BEZEL, fill=(24, 24, 28, 255))


def mac_box(aspect):
    w = MAC_MAX_W
    h = round(w / aspect)
    if h > MAC_MAX_H:
        h = MAC_MAX_H
        w = round(h * aspect)
    w, h = w // 2 * 2, h // 2 * 2
    return (W - w) // 2, MAC_Y, w, h


def mac_frame(canvas, box):
    x, y, w, h = box
    bar = 34
    shadow(canvas, (x, y - bar, x + w, y + h), 16, blur=26, offset=16, alpha=85)
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle((x - 1, y - bar, x + w + 1, y + h + 1), 14, fill=(236, 233, 232, 255), outline=(205, 200, 198, 255))
    for i, color in enumerate(((255, 95, 87), (254, 188, 46), (40, 200, 64))):
        d.ellipse((x + 18 + i * 26, y - bar / 2 - 7, x + 32 + i * 26, y - bar / 2 + 7), fill=color)


def progress(draw, x, y, width, count, current):
    gap = 10
    seg = (width - gap * (count - 1)) / count
    for i in range(count):
        fill = CORAL if i <= current else LIGHT
        draw.rounded_rectangle((x + i * (seg + gap), y, x + i * (seg + gap) + seg, y + 8), 4, fill=fill)


def header(draw, canvas, guide, x, y):
    canvas.alpha_composite(icon(56), (x, y))
    draw.text((x + 74, y + 28), "Laterwise", font=font("bold", 32), fill=INK, anchor="lm")
    name_w = font("bold", 32).getlength("Laterwise")
    draw.text((x + 74 + name_w + 16, y + 28), "·  " + guide["short"], font=font("medium", 30), fill=GREY, anchor="lm")


def step_text(draw, label, pro, title, detail, x, y, width, title_size=68, detail_size=38, max_title_lines=3):
    """The step's label (and Pro), title and detail, from (x, y); returns the bottom."""
    f_label = font("bold", 28)
    draw.text((x, y), label, font=f_label, fill=CORAL)
    if pro:
        pill(draw, x + f_label.getlength(label) + 18, y - 6, "PRO", size=24)
    y += 64
    size = title_size
    while True:
        f_title = font("bold", size)
        lines = wrap(title, f_title, width)
        if len(lines) <= max_title_lines or size < 40:
            break
        size -= 4
    for line in lines:
        draw.text((x, y), line, font=f_title, fill=INK)
        y += round(size * 1.14)
    y += 22
    if detail:
        f_detail = font("medium", detail_size)
        for line in wrap(detail, f_detail, width):
            draw.text((x, y), line, font=f_detail, fill=GREY)
            y += round(detail_size * 1.38)
    return y


def screen_image(source, t=None, crop=None):
    """A still for the phone's (or Mac's) window: a screenshot, or a recording's frame."""
    path = os.path.join(ROOT, source)
    if t is not None:
        frame = os.path.join(WORK, "frame_" + source.replace("/", "_") + f"_{t:.2f}.png")
        if not os.path.exists(frame):
            run(["ffmpeg", "-y", "-v", "error", "-ss", f"{t}", "-i", path, "-frames:v", "1", frame])
        path = frame
    image = Image.open(path).convert("RGB")
    if crop:
        image = image.crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3]))
    return image


def fill_window(canvas, image, box, radius):
    x, y, w, h = box
    iw, ih = image.size
    aspect = w / h
    if iw / ih > aspect:
        nw = round(ih * aspect)
        image = image.crop(((iw - nw) // 2, 0, (iw - nw) // 2 + nw, ih))
    else:
        image = image.crop((0, 0, iw, round(iw / aspect)))
    image = image.resize((w, h), Image.LANCZOS)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius, fill=255)
    canvas.paste(image, (x, y), mask)


# Frames ---------------------------------------------------------------------------------

def step_frame(guide, step, index, count, path):
    """The frame of a step: all but the footage's window; returns that window."""
    canvas = background()
    draw = ImageDraw.Draw(canvas)
    tip = step.get("tip")
    label = "TIP" if tip else f"STEP {index + 1} OF {count}"
    current = index if not tip else index - 1
    if step.get("mac"):
        aspect = step["aspect"]
        box = mac_box(aspect)
        mac_frame(canvas, box)
        x, y, w, h = box
        top = y + h + 44
        f_label = font("bold", 28)
        label_w = f_label.getlength(label) + (100 if step.get("pro") else 0)
        draw.text((W // 2 - label_w / 2, top), label, font=f_label, fill=CORAL)
        if step.get("pro"):
            pill(draw, W // 2 - label_w / 2 + f_label.getlength(label) + 18, top - 6, "PRO", size=24)
        f_title = font("bold", 60)
        title = step["title"]
        while f_title.getlength(title) > W - 240 and f_title.size > 40:
            f_title = font("bold", f_title.size - 4)
        draw.text((W // 2, top + 48), title, font=f_title, fill=INK, anchor="ma")
        f_detail = font("medium", 34)
        draw.text((W // 2, top + 48 + f_title.size * 1.3), step["detail"], font=f_detail, fill=GREY, anchor="ma")
        progress(draw, 240, H - 40, W - 480, count, current)
        window = (x, y, w, h)
        radius = 4
    else:
        phone_frame(canvas)
        header(draw, canvas, guide, TX, 96)
        # The words in the middle of the space between the header and the progress bar.
        scratch = ImageDraw.Draw(Image.new("RGBA", (W, H)))
        height = step_text(scratch, label, step.get("pro"), step["title"], step["detail"], TX, 0, TW)
        top = max(230, round((200 + 930 - height) / 2))
        step_text(draw, label, step.get("pro"), step["title"], step["detail"], TX, top, TW)
        progress(draw, TX, 960, TW, count, current)
        window = (PX, PY, SW, SH)
        radius = SCREEN_R
    if step.get("still"):
        fill_window(canvas, screen_image(*step["still"]), window, radius)
    else:
        x, y, w, h = window
        punch(canvas, (x, y, x + w - 1, y + h - 1), radius)
    canvas.save(path)
    return window


def card(guide, path, closing=False):
    """The title card (what this guide shows) or the closing one (what to remember, and
    where to get the app), beside the phone with the guide's screen."""
    canvas = background()
    draw = ImageDraw.Draw(canvas)
    phone_frame(canvas)
    still = guide["outro_still"] if closing else guide["intro_still"]
    fill_window(canvas, screen_image(*still), (PX, PY, SW, SH), SCREEN_R)
    x, y = TX, 150
    if not closing:
        canvas.alpha_composite(icon(120), (x, y))
        draw.text((x + 146, y + 30), "Laterwise", font=font("bold", 46), fill=INK)
        draw.text((x + 146, y + 86), "How-to guide", font=font("medium", 30), fill=GREY)
        y += 200
        f = font("black", 92)
        lines = wrap(guide["title"], f, TW)
        while len(lines) > 3:
            f = font("black", f.size - 6)
            lines = wrap(guide["title"], f, TW)
        for i, line in enumerate(lines):
            draw.text((x, y), line, font=f, fill=INK if i < len(lines) - 1 else CORAL)
            y += round(f.size * 1.08)
        y += 30
        f_sub = font("medium", 38)
        for line in wrap(guide["subtitle"], f_sub, TW):
            draw.text((x, y), line, font=f_sub, fill=GREY)
            y += 52
        y += 26
        right = x
        for tag in guide["tags_on_card"]:
            right = pill(draw, right, y, tag, fill=CORAL if tag.startswith("Pro") else (255, 255, 255),
                         color=(255, 255, 255) if tag.startswith("Pro") else INK, size=26) + 14
    else:
        draw.text((x, y), "Recap", font=font("bold", 30), fill=CORAL)
        y += 60
        f_point = font("semi", 40)
        for point in guide["recap"]:
            lines = wrap(point, f_point, TW - 60)
            draw.ellipse((x, y + 14, x + 18, y + 32), fill=CORAL)
            for line in lines:
                draw.text((x + 44, y), line, font=f_point, fill=INK)
                y += 54
            y += 18
        y = max(y + 30, 640)
        draw.line((x, y, x + TW, y), fill=LIGHT, width=3)
        y += 46
        canvas.alpha_composite(icon(110), (x, y))
        draw.text((x + 136, y + 6), "Laterwise", font=font("bold", 50), fill=INK)
        draw.text((x + 136, y + 70), "Search “Laterwise” on the App Store", font=font("medium", 32), fill=GREY)
        y += 150
        for line in wrap(guide["closing_note"], font("medium", 28), TW):
            draw.text((x, y), line, font=font("medium", 28), fill=GREY)
            y += 38
    canvas.convert("RGB").save(path)


# Clips ------------------------------------------------------------------------------------

def run(args):
    result = subprocess.run(args, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
    if result.returncode:
        raise RuntimeError(" ".join(args[:6]) + "…\n" + result.stderr[-2000:])


def duration_of(path):
    return float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                                capture_output=True, text=True).stdout)


def size_of(path):
    probe = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height",
                            "-of", "csv=p=0:s=x", path], capture_output=True, text=True).stdout.strip()
    return tuple(int(v) for v in probe.split("x")[:2])


def fitted_crop(size, aspect, crop=None):
    """The part of the source shown, at the window's shape, around the crop's centre."""
    w, h = size
    x, y, cw, ch = crop or (0, 0, w, h)
    cx, cy = x + cw / 2, y + ch / 2
    if cw / ch > aspect:
        cw = ch * aspect
    else:
        ch = cw / aspect
    cw, ch = min(cw, w), min(ch, h)
    x = min(max(cx - cw / 2, 0), w - cw)
    y = min(max(cy - ch / 2, 0), h - ch)
    even = lambda v: int(v) // 2 * 2
    return even(cw), even(ch), even(x), even(y)


ENCODE = ["-an", "-c:v", "libx264", "-preset", "medium", "-crf", "16", "-r", str(FPS), "-pix_fmt", "yuv420p"]


def still_clip(png, seconds, out, zoom=0.025):
    """A card or a still, with a slow push in so it isn't frozen."""
    frames = round(seconds * FPS)
    run(["ffmpeg", "-y", "-v", "error", "-loop", "1", "-framerate", str(FPS), "-t", f"{seconds}", "-i", png,
         "-vf", f"scale={W * 2}:{H * 2},zoompan=z='1+{zoom}*on/{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)'"
                f":d=1:s={W}x{H}:fps={FPS},format=yuv420p", *ENCODE, out])


def footage_clip(frame_png, window, cut, hold, out):
    """A recording's cut, sped up or slowed, in the frame's window; `hold` seconds of its
    last frame at the end, to finish reading. Blurs hide people's names and faces in a
    share sheet: (from, to, x, y, w, h), times in the source, the box as its fractions."""
    source, start, end, speed = cut["src"], cut["start"], cut["end"], cut["speed"]
    path = os.path.join(ROOT, source)
    x, y, w, h = window
    size = size_of(path)
    cw, ch, cx, cy = fitted_crop(size, w / h, cut.get("crop"))
    graph = ["[0:v]setpts=PTS-STARTPTS[s0]"]
    label = "[s0]"
    for i, (t0, t1, bx, by, bw, bh) in enumerate(cut.get("blur", [])):
        X, Y, BW, BH = (int(bx * size[0]) // 2 * 2, int(by * size[1]) // 2 * 2,
                        int(bw * size[0]) // 2 * 2, int(bh * size[1]) // 2 * 2)
        graph.append(f"{label}split[a{i}][b{i}];[b{i}]crop={BW}:{BH}:{X}:{Y},boxblur=28:3[k{i}];"
                     f"[a{i}][k{i}]overlay={X}:{Y}:enable='between(t,{t0 - start:.3f},{t1 - start:.3f})'[s{i + 1}]")
        label = f"[s{i + 1}]"
    graph.append(f"{label}setpts=PTS/{speed},fps={FPS},crop={cw}:{ch}:{cx}:{cy},scale={w}:{h}:flags=lanczos,setsar=1,"
                 f"tpad=stop_mode=clone:stop_duration={hold:.3f}[v];"
                 f"color=c=white:s={W}x{H}:r={FPS}[bg];[bg][v]overlay={x}:{y}:shortest=1[b];"
                 f"[b][1:v]overlay=0:0:shortest=1,format=yuv420p[out]")
    run(["ffmpeg", "-y", "-v", "error", "-ss", f"{start}", "-to", f"{end}", "-i", path, "-loop", "1", "-i", frame_png,
         "-filter_complex", ";".join(graph), "-map", "[out]", *ENCODE, out])


def reading_time(step):
    """Seconds to read a step's words, at an unhurried pace."""
    n = len((step["title"] + " " + step.get("detail", "")).split())
    return 2.0 + n * 0.24


# Sound ------------------------------------------------------------------------------------

# A gentle bed at 80 bpm on the same "royal road" as the promos (Fmaj7 G6 Em7 Am7): soft
# pads under a plucked arpeggio and a round bass, no drums, so it sits under the steps.
BED = [([53, 57, 60, 64], 41), ([55, 59, 62, 64], 43), ([52, 55, 59, 62], 40), ([57, 60, 64, 67], 45)]
ARP = [0, 2, 1, 3, 2, 1, 3, 2]


def music(duration):
    beat = 60 / 80
    bar = 4 * beat
    n = int((duration + 3) * audio.SR)
    pads, plucks, bass = (np.zeros((n, 2)) for _ in range(3))
    b = 0
    while b * bar < duration + bar:
        notes, root = BED[b % 4]
        at = b * bar
        audio.place(pads, audio.pad_chord(notes, bar, attack=0.6, release=0.8), at, 0.55)
        audio.place(bass, audio.bass_note(root, bar * 0.9), at, 0.5)
        audio.place(bass, audio.bass_note(root, beat * 1.2), at + 2.5 * beat, 0.25)
        for k, i in enumerate(ARP):
            note = notes[i] + 12
            p = audio.pluck(audio.midi(note), dur=0.55, bright=0.4)
            audio.place(plucks, audio.pan(p, -0.35 if k % 2 else 0.35), at + k * beat / 2, 0.16 + 0.04 * (k == 0))
        b += 1
    pads = audio.fft_filter(pads, hi=1500)
    plucks = audio.fft_filter(plucks, hi=3800)
    mix = audio.reverb(pads + plucks, 2.4, 0.3) + bass
    mix = mix[: int(duration * audio.SR)]
    fade_in, fade_out = int(1.2 * audio.SR), int(3.0 * audio.SR)
    mix[:fade_in] *= np.linspace(0, 1, fade_in)[:, None]
    mix[-fade_out:] *= (np.linspace(1, 0, fade_out) ** 1.5)[:, None]
    return mix


def soundtrack(duration, pops, path):
    bed = music(duration)
    bed *= 0.11 / max(np.sqrt((bed ** 2).mean()), 1e-6)
    fx = audio.effects(duration, [(t, "pop", 0.45) for t in pops])
    mix = np.tanh((bed + fx) * 1.2) / np.tanh(1.2)
    audio.write_wav(path, mix * 0.85)


# Building ---------------------------------------------------------------------------------

def stamp(seconds):
    m, s = divmod(int(round(seconds)), 60)
    return f"{m}:{s:02d}"


def srt_time(seconds):
    ms = int(round(seconds * 1000))
    h, ms = divmod(ms, 3600000)
    m, ms = divmod(ms, 60000)
    s, ms = divmod(ms, 1000)
    return f"{h:02d}:{m:02d}:{s:02d},{ms:03d}"


def build(name):
    guide = words.GUIDES[name]
    os.makedirs(WORK, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    steps = guide["steps"]
    count = sum(1 for s in steps if not s.get("tip"))
    clips = []          # (path, seconds, fade into it)
    timeline = []       # (step or card, start, end)
    n = 0
    png = os.path.join(WORK, f"{name}_intro.png")
    card(guide, png)
    path = os.path.join(WORK, f"{name}_intro.mp4")
    still_clip(png, CARD_IN, path)
    clips.append((path, CARD_IN, 0.0))
    for i, step in enumerate(steps):
        if not step.get("tip"):
            n += 1
        frame = os.path.join(WORK, f"{name}_{i}.png")
        cuts = step.get("cuts", [])
        if step.get("mac") and cuts:
            first = cuts[0]
            size = size_of(os.path.join(ROOT, first["src"]))
            crop = first.get("crop") or (0, 0, *size)
            step["aspect"] = crop[2] / crop[3]
        elif step.get("mac"):
            image = screen_image(*step["still"])
            step["aspect"] = image.size[0] / image.size[1]
        window = step_frame(guide, step, n - 1 if not step.get("tip") else n, count, frame)
        parts = []
        if not cuts:
            seconds = max(reading_time(step), step.get("min", 0))
            path = os.path.join(WORK, f"{name}_{i}.mp4")
            still_clip(frame, seconds, path, zoom=0.012)
            parts.append((path, seconds))
        else:
            plays = [(c["end"] - c["start"]) / c["speed"] for c in cuts]
            joins = CUT_FADE * (len(cuts) - 1)
            hold = max(0.6, reading_time(step) - (sum(plays) - joins))
            for k, cut in enumerate(cuts):
                path = os.path.join(WORK, f"{name}_{i}_{k}.mp4")
                last = k == len(cuts) - 1
                footage_clip(frame, window, cut, hold if last else 0.0, path)
                parts.append((path, duration_of(path)))
        for k, (path, seconds) in enumerate(parts):
            clips.append((path, seconds, STEP_FADE if k == 0 else CUT_FADE))
        timeline.append(step)
    png = os.path.join(WORK, f"{name}_outro.png")
    card(guide, png, closing=True)
    path = os.path.join(WORK, f"{name}_outro.mp4")
    still_clip(png, CARD_OUT, path, zoom=0.02)
    clips.append((path, CARD_OUT, STEP_FADE))

    # Where each clip starts in the joined film (each fade overlaps the one before).
    starts, t = [], 0.0
    for k, (_, seconds, fade) in enumerate(clips):
        t -= fade
        starts.append(t)
        t += seconds
    total = t
    # Step boundaries: the first clip of each step.
    bounds, k = [], 1
    for step in steps:
        parts = max(1, len(step.get("cuts", [])))
        bounds.append((starts[k], starts[k + parts] if k + parts < len(starts) else total))
        k += parts
    outro_start = starts[-1]

    graph, label = [], "[0:v]"
    for k in range(1, len(clips)):
        fade = clips[k][2]
        out = f"[x{k}]"
        graph.append(f"{label}[{k}:v]xfade=transition=fade:duration={fade}:offset={starts[k]:.3f}{out}")
        label = out
    graph.append(f"{label}fade=t=in:st=0:d=0.6,fade=t=out:st={total - 0.8:.3f}:d=0.8,format=yuv420p[v]")
    wav = os.path.join(WORK, f"{name}.wav")
    soundtrack(total, [b[0] + 0.15 for b in bounds], wav)
    video = os.path.join(OUT, f"{name}.mp4")
    inputs = sum((["-i", p] for p, _, _ in clips), [])
    run(["ffmpeg", "-y", "-v", "error", *inputs, "-i", wav, "-filter_complex", ";".join(graph),
         "-map", "[v]", "-map", f"{len(clips)}:a", "-t", f"{total:.3f}",
         "-c:v", "libx264", "-profile:v", "high", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p", "-r", str(FPS),
         "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-movflags", "+faststart", video])

    write_subtitles(name, guide, bounds, outro_start, total)
    write_youtube(name, guide, bounds, outro_start, total)
    thumbnail(name, guide)
    print(video, f"{total:.1f}s")


def write_subtitles(name, guide, bounds, outro_start, total):
    for lang in ("en", "ja", "zh-Hans"):
        lines, k = [], 0
        cues = [(0.3, CARD_IN - 0.2, words.caption(guide, None, lang))]
        for step, (a, b) in zip(guide["steps"], bounds):
            cues.append((a + 0.2, b, words.caption(guide, step, lang)))
        cues.append((outro_start + 0.2, total - 0.3, words.caption(guide, "outro", lang)))
        for a, b, text in cues:
            k += 1
            lines += [str(k), f"{srt_time(a)} --> {srt_time(b)}", text, ""]
        with open(os.path.join(OUT, f"{name}.{lang}.srt"), "w", encoding="utf-8") as f:
            f.write("\n".join(lines))


def write_youtube(name, guide, bounds, outro_start, total):
    """Title, description (with chapters: 10 s or longer, as YouTube wants) and tags."""
    chapters = []
    for step, (a, b) in zip(guide["steps"], bounds):
        chapter = step.get("chapter")
        if chapter and (not chapters or chapter != chapters[-1][1]):
            chapters.append([a, chapter])
    chapters[0][0] = 0.0                      # the title card opens the first chapter
    chapters.append([outro_start, "Recap"])
    # YouTube shows chapters only if each is 10 s or longer: a short one joins the one before
    # it (the first, the one after it).
    while True:
        ends = [c[0] for c in chapters[1:]] + [total]
        short = [i for i, c in enumerate(chapters) if ends[i] - c[0] < 10]
        if not short or len(chapters) < 2:
            break
        i = short[0]
        if i == 0:
            chapters[1][0] = 0.0
        del chapters[i]
    text = [guide["youtube_intro"], ""]
    text += [f"{stamp(at)} {title}" for at, title in chapters]
    text += ["", words.FOOTER.format(pro=guide["pro_line"]), "", " ".join("#" + t for t in guide["hashtags"])]
    data = {"title": guide["youtube_title"], "description": "\n".join(text), "tags": guide["tags"],
            "duration": round(total, 1)}
    with open(os.path.join(OUT, f"{name}_youtube.txt"), "w", encoding="utf-8") as f:
        f.write(f"TITLE\n{data['title']}\n\nDESCRIPTION\n{data['description']}\n\nTAGS\n{', '.join(data['tags'])}\n")
    with open(os.path.join(OUT, f"{name}_youtube.json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)


def thumbnail(name, guide):
    """1280x720: the feature in big words on the left, the phone with its screen leaning in."""
    TWd, THd = 1280, 720
    canvas = Image.new("RGBA", (TWd, THd))
    grad = Image.new("RGB", (1, THd))
    for y in range(THd):
        t = y / (THd - 1)
        grad.putpixel((0, y), tuple(int(CREAM_TOP[i] + (CREAM_BOTTOM[i] - CREAM_TOP[i]) * t) for i in range(3)))
    canvas.paste(grad.resize((TWd, THd)), (0, 0))
    draw = ImageDraw.Draw(canvas)
    # The phone.
    sh = 900
    sw = round(sh * SW / SH)
    shot = screen_image(*guide["thumb_still"])
    tmp = Image.new("RGBA", (sw + 2 * 16 + 200, sh + 2 * 16 + 200), (0, 0, 0, 0))
    td = ImageDraw.Draw(tmp)
    td.rounded_rectangle((100, 112, 100 + sw + 32, 112 + sh + 32), 120, fill=(110, 35, 15, 110))
    tmp = tmp.filter(ImageFilter.GaussianBlur(24))
    ImageDraw.Draw(tmp).rounded_rectangle((100, 100, 100 + sw + 32, 100 + sh + 32), 120, fill=(24, 24, 28, 255))
    box_canvas = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
    fill_window(box_canvas, shot, (0, 0, sw, sh), 104)
    tmp.alpha_composite(box_canvas, (116, 116))
    tmp = tmp.rotate(-8, resample=Image.BICUBIC, expand=True)
    canvas.alpha_composite(tmp, (TWd - tmp.size[0] + 120, 40 + guide.get("thumb_shift", 0)))
    # The words.
    x, y = 64, 70
    canvas.alpha_composite(icon(84), (x, y))
    draw.text((x + 104, y + 42), "Laterwise", font=font("bold", 44), fill=INK, anchor="lm")
    y = 210
    f = font("black", 112)
    lines = guide["thumb_lines"]
    while max(f.getlength(l) for l in lines) > 700:
        f = font("black", f.size - 4)
    for i, line in enumerate(lines):
        draw.text((x, y), line, font=f, fill=INK if i == 0 else CORAL)
        y += round(f.size * 1.05)
    y += 24
    right = pill(draw, x, y, "HOW-TO GUIDE", fill=INK, size=34)
    if guide.get("thumb_pro"):
        pill(draw, right + 16, y, "PRO", size=34)
    canvas.convert("RGB").save(os.path.join(OUT, f"{name}_thumbnail.png"), optimize=True)


if __name__ == "__main__":
    for name in sys.argv[1:] or list(words.GUIDES):
        build(name)
