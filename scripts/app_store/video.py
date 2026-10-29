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
# The iPhone App Preview: cuts of the screen recordings, each under a caption, at
# 886x1920, 30 fps, H.264 with a silent stereo track, under 30 seconds.
import os
import subprocess
import sys
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compose as c

SRC = os.path.join(c.ROOT, "iPhone")
WORK = os.path.join(os.path.dirname(c.OUT), "video_work")
OUT = os.path.join(os.path.dirname(c.OUT), "preview")
W, H = 886, 1920
VW = 700
VH = round(VW * 1920 / 886)
VX, VY = (W - VW) // 2, 360
RADIUS = 44
FADE = 0.3

# (source, start, end, speed, caption): the hook first, the core loop after.
CUTS = {
    "en": [
        ("online_shopping_price_comparing.mov", 46.5, 49.8, 1.0, ("Same watch. Five shops.", "Cheapest first.")),
        ("online_shopping_price_comparing.mov", 14.5, 21.0, 1.3, ("Share from any shop.", "Saved with its price.")),
        ("airline_ticket.mp4", 1.0, 13.0, 2.0, ("Save your flight.", "Get reminded in time.")),
        ("highlight.mov", 5.0, 9.0, 1.6, ("Highlight it now.", "Jump right back later.")),
        ("highlight.mov", 9.5, 16.5, 1.8, ("Highlight it now.", "Jump right back later.")),
        ("highlight.mov", 22.5, 32.5, 1.6, ("Highlight it now.", "Jump right back later.")),
        ("online_shopping_price_comparing.mov", 38.0, 40.5, 1.0, ("Laterwise", "From saved to done.")),
    ],
}


def frame(lang, lines, path):
    """The background, caption and shadow, with a clear rounded window for the video."""
    canvas = c.background(W, H).convert("RGBA")
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((VX, VY + 14, VX + VW, VY + VH + 14), RADIUS, fill=(120, 40, 20, 70))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(22)))
    draw = ImageDraw.Draw(canvas)
    head = c.fitted(lang, "bold", 64, list(lines), W - 90)
    y = 92
    for i, line in enumerate(lines):
        draw.text((W // 2, y), line, font=head, fill=c.INK if i == 0 else c.CORAL, anchor="ma")
        y += int(head.size * 1.2)
    hole = Image.new("L", (W, H), 255)
    ImageDraw.Draw(hole).rounded_rectangle((VX, VY, VX + VW - 1, VY + VH - 1), RADIUS, fill=0)
    canvas.putalpha(Image.composite(canvas.getchannel("A"), Image.new("L", (W, H), 0), hole))
    canvas.save(path)


def run(args):
    subprocess.run(args, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)


def build(lang):
    os.makedirs(WORK, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    clips = []
    for i, (source, start, end, speed, lines) in enumerate(CUTS[lang]):
        png = os.path.join(WORK, f"{lang}_{i}.png")
        frame(lang, lines, png)
        clip = os.path.join(WORK, f"{lang}_{i}.mp4")
        run(["ffmpeg", "-y", "-v", "error", "-ss", str(start), "-to", str(end), "-i", os.path.join(SRC, source), "-i", png,
             "-filter_complex",
             f"[0:v]setpts=(PTS-STARTPTS)/{speed},fps=30,scale={VW}:{VH}:flags=lanczos,setsar=1[v];"
             f"color=c=white:s={W}x{H}:r=30[bg];[bg][v]overlay={VX}:{VY}:shortest=1[b];"
             f"[b][1:v]overlay=0:0,format=yuv420p[out]",
             "-map", "[out]", "-an", "-c:v", "libx264", "-preset", "slow", "-crf", "14", "-r", "30", clip])
        clips.append(clip)
    # Cross-fades between the cuts.
    lengths = [float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", p],
                                    capture_output=True, text=True).stdout) for p in clips]
    inputs = sum((["-i", p] for p in clips), [])
    graph, label, offset = [], "[0:v]", 0.0
    for i in range(1, len(clips)):
        offset += lengths[i - 1] - FADE
        out = f"[x{i}]"
        graph.append(f"{label}[{i}:v]xfade=transition=fade:duration={FADE}:offset={offset:.3f}{out}")
        label = out
    total = sum(lengths) - FADE * (len(clips) - 1)
    path = os.path.join(OUT, f"iphone_preview_{lang}.mp4")
    run(["ffmpeg", "-y", "-v", "error", *inputs, "-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=48000",
         "-filter_complex", ";".join(graph) + f";{label}format=yuv420p[v]",
         "-map", "[v]", "-map", f"{len(clips)}:a", "-t", f"{total:.3f}",
         "-c:v", "libx264", "-profile:v", "high", "-level", "4.2", "-preset", "slow", "-b:v", "10M", "-maxrate", "12M",
         "-bufsize", "20M", "-pix_fmt", "yuv420p", "-r", "30",
         "-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-ac", "2", "-movflags", "+faststart", path])
    print(path, f"{total:.1f}s")


if __name__ == "__main__":
    for lang in sys.argv[1:] or ["en"]:
        build(lang)
