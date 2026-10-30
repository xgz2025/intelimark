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
# The iPhone App Previews: cuts of the screen recordings, each with its caption, at
# 886x1920 (portrait, under the caption) or 1920x886 (landscape, the iPhone Duo's
# open display, beside it), 30 fps, H.264 High Profile Level 4.0 at 10-12 Mbps with a
# silent stereo AAC track, 15 to 30 seconds (App Store Connect's app preview specs).
import os
import subprocess
import sys
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compose as c

WORK = os.path.join(os.path.dirname(c.OUT), "video_work")
OUT = os.path.join(os.path.dirname(c.OUT), "preview")
RADIUS = 44
FADE = 0.3


class Layout:
    """Where the caption and the footage go: under the caption in portrait; beside it in
    landscape, the footage at its own proportions (the iPhone Duo's open display is
    nearly square; stretched to 1920x886 it would be distorted)."""
    def __init__(self, portrait, aspect):
        self.portrait = portrait
        if portrait:
            self.W, self.H = 886, 1920
            self.VW = 700
            self.VH = round(self.VW / aspect)
            self.VX, self.VY = (self.W - self.VW) // 2, 360
        else:
            self.W, self.H = 1920, 886
            self.VH = self.H - 80
            self.VW = round(self.VH * aspect)
            self.VX, self.VY = self.W - self.VW - 40, 40


# Each preview: its recordings' folder, orientation, caption language and cuts. App
# Store Connect takes 886x1920 or 1920x886 for every iPhone with Face ID, the Duo too.
PREVIEWS = {
    "iphone_en": ("iPhone", True, "en"),
    "iphone_duo_en": ("iPhone_Duo/English", False, "en"),
    "iphone_duo_zh-Hans": ("iPhone_Duo/Chinese", False, "zh-Hans"),
}

# (source, start, end, speed, caption): the hook first, the core loop after. A still
# (.png) is shown for end - start seconds.
CUTS = {
    "iphone_en": [
        ("online_shopping_price_comparing.mov", 46.5, 49.8, 1.0, ("Same watch. Five shops.", "Cheapest first.")),
        ("online_shopping_price_comparing.mov", 14.5, 21.0, 1.3, ("Share from any shop.", "Saved with its price.")),
        ("airline_ticket.mp4", 1.0, 13.0, 2.0, ("Save your flight.", "Get reminded in time.")),
        ("highlight.mov", 5.0, 9.0, 1.6, ("Highlight it now.", "Jump right back later.")),
        ("highlight.mov", 9.5, 16.5, 1.8, ("Highlight it now.", "Jump right back later.")),
        ("highlight.mov", 22.5, 32.5, 1.6, ("Highlight it now.", "Jump right back later.")),
        ("online_shopping_price_comparing.mov", 38.0, 40.5, 1.0, ("Laterwise", "From saved to done.")),
    ],
    "iphone_duo_en": [
        ("inner_price_compare.png", 0.0, 3.2, 1.0, ("Same watch.", "Four shops.", "Cheapest first.")),
        ("online_shopping_add_and_compare_price.mp4", 6.0, 12.8, 1.4, ("Share from", "any shop.", "Price saved.")),
        ("airline_ticket.mp4", 4.0, 12.0, 2.0, ("Save your flight.", "Get reminded", "in time.")),
        ("airline_ticket.mp4", 16.0, 21.5, 1.2, ("Save your flight.", "Get reminded", "in time.")),
        ("highlight.mov", 8.0, 18.5, 2.4, ("Highlight it now.", "Jump right back", "later.")),
        ("highlight.mov", 26.0, 35.0, 1.6, ("Highlight it now.", "Jump right back", "later.")),
        ("online_shopping_add_and_compare_price.mp4", 66.0, 68.5, 1.0, ("Laterwise", "From saved", "to done.")),
    ],
    "iphone_duo_zh-Hans": [
        ("add_product_and_compare_price.mp4", 18.0, 21.5, 1.0, ("同款商品", "多家比价", "最低价在前")),
        ("add_product_and_compare_price.mp4", 4.5, 13.0, 1.6, ("任意网店", "一键保存", "价格自动记下")),
        ("airline_ticket.mp4", 4.0, 13.0, 2.0, ("保存机票", "起飞前", "准时提醒")),
        ("airline_ticket.mp4", 15.5, 21.0, 1.2, ("保存机票", "起飞前", "准时提醒")),
        ("highlight.mp4", 9.0, 22.0, 2.6, ("现在划线", "以后一键", "回到原处")),
        ("highlight.mp4", 30.0, 36.7, 1.5, ("现在划线", "以后一键", "回到原处")),
        ("highlight.mp4", 0.0, 2.2, 1.0, ("留一手", "从保存到完成")),
    ],
}


def frame(lang, lines, path, at):
    """The background, caption and shadow, with a clear rounded window for the video."""
    W, H, VX, VY, VW, VH = at.W, at.H, at.VX, at.VY, at.VW, at.VH
    canvas = c.background(W, H).convert("RGBA")
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((VX, VY + 14, VX + VW, VY + VH + 14), RADIUS, fill=(120, 40, 20, 70))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(22)))
    draw = ImageDraw.Draw(canvas)
    if at.portrait:
        head = c.fitted(lang, "bold", 64, list(lines), W - 90)
        x, y = W // 2, 92
    else:
        # Beside the footage: the scene above, its payoff below it, in the left column.
        head = c.fitted(lang, "bold", 76, list(lines), VX - 80)
        x, y = VX // 2, (H - int(head.size * 1.2) * len(lines)) // 2
    for i, line in enumerate(lines):
        draw.text((x, y), line, font=head, fill=c.INK if i == 0 else c.CORAL, anchor="ma")
        y += int(head.size * 1.2)
    hole = Image.new("L", (W, H), 255)
    ImageDraw.Draw(hole).rounded_rectangle((VX, VY, VX + VW - 1, VY + VH - 1), RADIUS, fill=0)
    canvas.putalpha(Image.composite(canvas.getchannel("A"), Image.new("L", (W, H), 0), hole))
    canvas.save(path)


def run(args):
    subprocess.run(args, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)


def aspect_of(path):
    probe = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height",
                            "-of", "csv=p=0:s=x", path], capture_output=True, text=True).stdout.strip()
    w, h = (int(v) for v in probe.split("x")[:2])
    return w / h


def build(name):
    os.makedirs(WORK, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    folder, portrait, lang = PREVIEWS[name]
    at = Layout(portrait, aspect_of(os.path.join(c.ROOT, folder, CUTS[name][1][0])))
    W, H, VX, VY, VW, VH = at.W, at.H, at.VX, at.VY, at.VW, at.VH
    clips = []
    for i, (source, start, end, speed, lines) in enumerate(CUTS[name]):
        png = os.path.join(WORK, f"{name}_{i}.png")
        frame(lang, lines, png, at)
        clip = os.path.join(WORK, f"{name}_{i}.mp4")
        path = os.path.join(c.ROOT, folder, source)
        if source.endswith(".png"):
            # A still of the app's own screen, held.
            source_args = ["-loop", "1", "-framerate", "30", "-t", str(end - start), "-i", path]
        else:
            source_args = ["-ss", str(start), "-to", str(end), "-i", path]
        run(["ffmpeg", "-y", "-v", "error", *source_args, "-i", png,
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
    path = os.path.join(OUT, f"{name}.mp4")
    run(["ffmpeg", "-y", "-v", "error", *inputs, "-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=48000",
         "-filter_complex", ";".join(graph) + f";{label}format=yuv420p[v]",
         "-map", "[v]", "-map", f"{len(clips)}:a", "-t", f"{total:.3f}",
         "-c:v", "libx264", "-profile:v", "high", "-level", "4.0", "-preset", "slow", "-b:v", "10M", "-minrate", "10M",
         "-maxrate", "10M", "-bufsize", "20M", "-x264-params", "nal-hrd=cbr", "-pix_fmt", "yuv420p", "-r", "30",
         "-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-ac", "2", "-movflags", "+faststart", path])
    print(path, f"{total:.1f}s")


if __name__ == "__main__":
    for name in sys.argv[1:] or list(PREVIEWS):
        build(name)
