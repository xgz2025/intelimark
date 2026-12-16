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
# The 1.1.0 iPhone app preview (6.9", 886x1920, 30 fps, under 30 s), from the English
# screen recordings in the screenshots repo: only Laterwise's own screens, a caption
# on each part (it plays muted), and the payoff first: the offline Reader.
#
#   SCREENSHOTS_DIR, CJK_DIR, OUTPUT_DIR as for compose_1_1.py; needs ffmpeg.
#
# python3 scripts/app_store/preview_1_1.py
import os
import subprocess
import sys
import tempfile
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compose_1_1 as c

VW, VH, FPS = 886, 1920, 30
EN = "iPhone/English/v1_1_0/"

# (kind, source, start s, end s, speed, caption headline, caption line). A still shows
# for (end - start) seconds.
PARTS = [
    ("clip", EN + "reader_offline_en.MP4", 3.0, 6.1, 1.0, "Read later.", "Even offline."),
    ("clip", EN + "highlight_en.mov", 16.0, 22.0, 1.5, "Highlight in Safari", "with Pro"),
    ("clip", EN + "highlight_en.mov", 55.0, 63.0, 2.0, "Find it in the Reader", "every highlight, in place"),
    ("clip", EN + "highlight_en.mov", 44.0, 51.0, 2.0, "Made for papers", "formulas and figures"),
    ("still", EN + "price_drop_$300_en_clean.PNG", 0, 1.6, 1, "Price drops", "from any shop (Pro)"),
    ("still", EN + "in_stock_notification_en.png", 0, 1.6, 1, "Back in stock", "the moment it is (Pro)"),
    ("still", EN + "price_comparing_en.PNG", 0, 1.6, 1, "Compare shops", "cheapest first (Pro)"),
    ("clip", EN + "book_scan_en.MP4", 4.0, 9.0, 2.0, "Scan book pages", "into a clean PDF"),
    ("clip", EN + "book_scan_en.MP4", 36.6, 39.8, 1.2, "Scan book pages", "searchable, ready for notes"),
    ("end", None, 0, 2.6, 1, "Read later. Even offline.", "Laterwise"),
]
BAND = 300  # the caption band at the top, over the status bar


def band(head, line):
    """The caption band: the app's warm background, the headline and a coral line."""
    img = Image.new("RGBA", (VW, BAND), c.TOP + (255,))
    draw = ImageDraw.Draw(img)
    f1 = c.fitted("en", True, 76, [head], VW - 80)
    f2 = c.fitted("en", True, 60, [line], VW - 80)
    draw.text((VW // 2, 58), head, font=f1, fill=c.INK, anchor="ma")
    draw.text((VW // 2, 58 + int(f1.size * 1.25)), line, font=f2, fill=c.CORAL, anchor="ma")
    return img


def end_card():
    img = Image.new("RGB", (VW, VH), c.BOTTOM)
    icon = Image.open(c.ICON).convert("RGBA").resize((300, 300), Image.LANCZOS)
    mask = Image.new("L", icon.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 299, 299), 68, fill=255)
    img.paste(icon, ((VW - 300) // 2, 640), mask)
    draw = ImageDraw.Draw(img)
    draw.text((VW // 2, 1010), "Laterwise", font=c.font("en", True, 96), fill=c.INK, anchor="ma")
    draw.text((VW // 2, 1140), "Read later. Even offline.", font=c.font("en", True, 58), fill=c.CORAL, anchor="ma")
    draw.text((VW // 2, 1230), "Highlights · Price alerts · Book scans", font=c.font("en", False, 40), fill=c.GREY, anchor="ma")
    return img


def run(args):
    subprocess.run(["ffmpeg", "-v", "error", "-y"] + args, check=True)


if __name__ == "__main__":
    out = os.path.join(c.OUT, "preview")
    os.makedirs(out, exist_ok=True)
    tmp = tempfile.mkdtemp()
    pieces = []
    for n, (kind, src, start, end, speed, head, line) in enumerate(PARTS):
        piece = os.path.join(tmp, f"{n:02d}.mp4")
        # Without the status bar and the recording indicator (the top 300 of 2622),
        # scaled into the space under the caption band.
        frame = (f"crop=iw:ih-ih*300/2622:0:ih*300/2622,scale=-2:{VH - BAND},"
                 f"pad={VW}:{VH}:(ow-iw)/2:{BAND}:color=0xFFFAF7")
        if kind == "end":
            still = os.path.join(tmp, f"{n:02d}.png")
            end_card().save(still)
            run(["-loop", "1", "-t", str(end), "-i", still, "-r", str(FPS), "-vf", "format=yuv420p", "-an", piece])
        else:
            cap = os.path.join(tmp, f"{n:02d}_band.png")
            band(head, line).save(cap)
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
    final = os.path.join(out, "preview_iphone_en.mp4")
    # App Store Connect wants a stereo audio track, even a silent one.
    run(["-f", "concat", "-safe", "0", "-i", listing, "-f", "lavfi", "-i", "anullsrc=r=44100:cl=stereo",
         "-shortest", "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p", "-r", str(FPS),
         "-b:v", "10M", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", final])
    poster = os.path.join(out, "preview_iphone_en_poster.png")
    run(["-ss", "1.5", "-i", final, "-frames:v", "1", poster])
    print(final)
    print(poster)
