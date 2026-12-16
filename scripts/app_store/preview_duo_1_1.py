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
# The 1.1.0 iPhone Duo app preview: landscape, 1920x886 (the size App Store Connect
# takes for iPhone previews), 30 fps, 15-30 s, from the English recordings of the
# Duo's inner display. The caption sits in a panel on the left (it plays muted), the
# recording fills the rest, and the payoff comes first: the offline Reader.
#
#   SCREENSHOTS_DIR, CJK_DIR, OUTPUT_DIR as for compose_1_1.py; needs ffmpeg.
#
# python3 scripts/app_store/preview_duo_1_1.py
import os
import subprocess
import sys
import tempfile
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compose_1_1 as c

VW, VH, FPS = 1920, 886, 30
PANEL = 660  # the caption panel; the recording, scaled to 886 high, takes the other 1260
DUO = "iPhone_Duo/English/v1_1_0/"

# (kind, source, start s, end s, speed, headline, line). A still shows for (end - start)
# seconds. The arXiv recording starts after the paper's header, which shows its
# author's email (7-10 s).
PARTS = [
    ("clip", DUO + "add_article.mp4", 45.5, 49.0, 1.0, "Read later.", "Even offline."),
    ("clip", DUO + "highlight_add_article.mp4", 16.5, 25.0, 2.0, "Highlight in Safari", "with Pro"),
    ("clip", DUO + "add_article.mp4", 15.0, 22.0, 2.0, "Save from Safari", "with a reason and a reminder"),
    ("still", "iPhone_Duo/English/reader_math_formular_figure_en.png", 0, 2.2, 1, "Made for papers", "formulas included"),
    ("clip", DUO + "add_online_shopping_product_en.mov", 34.2, 37.2, 1.0, "Compare shops", "cheapest first (Pro)"),
    ("end", None, 0, 2.6, 1, "", ""),
]


def wrapped(text, f, width):
    words, lines = text.split(), [""]
    for word in words:
        trial = (lines[-1] + " " + word).strip()
        if f.getlength(trial) <= width or not lines[-1]:
            lines[-1] = trial
        else:
            lines.append(word)
    return lines


def panel(head, line):
    """The caption panel and an empty right side, where the recording goes."""
    img = Image.new("RGBA", (VW, VH), c.TOP + (255,))
    draw = ImageDraw.Draw(img)
    f1, f2 = c.font("en", True, 76), c.font("en", True, 50)
    heads, lines = wrapped(head, f1, PANEL - 100), wrapped(line, f2, PANEL - 100)
    total = len(heads) * f1.size * 1.2 + 24 + len(lines) * f2.size * 1.25
    y = (VH - total) / 2
    for text in heads:
        draw.text((PANEL // 2, y), text, font=f1, fill=c.INK, anchor="ma")
        y += f1.size * 1.2
    y += 24
    for text in lines:
        draw.text((PANEL // 2, y), text, font=f2, fill=c.CORAL, anchor="ma")
        y += f2.size * 1.25
    img.paste((0, 0, 0, 0), (PANEL, 0, VW, VH))
    return img


def end_card():
    img = Image.new("RGB", (VW, VH), c.BOTTOM)
    icon = Image.open(c.ICON).convert("RGBA").resize((300, 300), Image.LANCZOS)
    mask = Image.new("L", icon.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 299, 299), 68, fill=255)
    img.paste(icon, (420, (VH - 300) // 2), mask)
    draw = ImageDraw.Draw(img)
    draw.text((800, 250), "Laterwise", font=c.font("en", True, 110), fill=c.INK)
    draw.text((806, 410), "Read later. Even offline.", font=c.font("en", True, 64), fill=c.CORAL)
    draw.text((806, 510), "Highlights · Price alerts · Book scans", font=c.font("en", False, 44), fill=c.GREY)
    return img


def run(args):
    subprocess.run(["ffmpeg", "-v", "error", "-y"] + args, check=True)


if __name__ == "__main__":
    out = os.path.join(c.OUT, "preview")
    os.makedirs(out, exist_ok=True)
    tmp = tempfile.mkdtemp()
    pieces = []
    frame = f"scale=-2:{VH},crop={VW - PANEL}:{VH},pad={VW}:{VH}:{PANEL}:0:color=0xFFFAF7"
    for n, (kind, src, start, end, speed, head, line) in enumerate(PARTS):
        piece = os.path.join(tmp, f"{n:02d}.mp4")
        if kind == "end":
            still = os.path.join(tmp, f"{n:02d}.png")
            end_card().save(still)
            run(["-loop", "1", "-t", str(end), "-i", still, "-r", str(FPS), "-vf", "format=yuv420p", "-an", piece])
        else:
            cap = os.path.join(tmp, f"{n:02d}_panel.png")
            panel(head, line).save(cap)
            path = os.path.join(c.ROOT, src)
            if kind == "still":
                inputs = ["-loop", "1", "-t", str(end), "-i", path]
                video = f"[0:v]{frame},fps={FPS}[v]"
            else:
                inputs = ["-ss", str(start), "-t", str(end - start), "-i", path]
                video = f"[0:v]setpts=PTS/{speed},{frame},fps={FPS}[v]"
            run(inputs + ["-i", cap, "-filter_complex", f"{video};[v][1:v]overlay=0:0,format=yuv420p[o]",
                          "-map", "[o]", "-an", "-r", str(FPS), piece])
        pieces.append(piece)
    listing = os.path.join(tmp, "list.txt")
    with open(listing, "w") as f:
        f.writelines(f"file '{p}'\n" for p in pieces)
    final = os.path.join(out, "preview_iphone_duo_en.mp4")
    # App Store Connect wants a stereo audio track, even a silent one.
    run(["-f", "concat", "-safe", "0", "-i", listing, "-f", "lavfi", "-i", "anullsrc=r=44100:cl=stereo",
         "-shortest", "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p", "-r", str(FPS),
         "-level:v", "4.0", "-b:v", "11M", "-minrate", "11M", "-maxrate", "11M", "-bufsize", "11M",
         "-x264-params", "nal-hrd=cbr", "-c:a", "aac", "-b:a", "256k", "-ar", "44100", "-movflags", "+faststart", final])
    poster = os.path.join(out, "preview_iphone_duo_en_poster.png")
    run(["-ss", "1.5", "-i", final, "-frames:v", "1", poster])
    print(final)
    print(poster)
