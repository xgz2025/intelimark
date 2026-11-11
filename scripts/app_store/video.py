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
# The App Previews: an opening card that says in two seconds what Laterwise is and
# what it does best (its icon, name, purpose and three headline features on the app's
# own screens), then cuts of the screen recordings in the order people care about
# (price comparison, highlights, trips, papers), each with its caption, and a closing
# card. App Store Connect's specs: iPhone 886x1920 portrait or 1920x886 landscape (the
# iPhone Duo's open display, beside its caption), iPad 1200x1600, Mac 1920x1080; 30 fps,
# H.264 High Profile Level 4.0 at 10 Mbps with a silent stereo AAC track, 15 to 30 s.
import os
import subprocess
import sys
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compose as c
import creative

WORK = os.path.join(os.path.dirname(c.OUT), "video_work")
OUT = os.path.join(os.path.dirname(c.OUT), "preview")
ICON = os.path.join(os.path.dirname(os.path.dirname(c.HERE)), "App/Shared/Assets.xcassets/AppIcon.appiconset/AppIcon-iOS.png")
FADE = 0.3
CARD = 2.2

NAME = {"en": "Laterwise", "zh-Hans": "留一手", "ja": "あとで使う"}
PURPOSE = {
    "en": ("Save it now.", "It comes back when it matters."),
    "zh-Hans": ("现在存下", "需要时自动提醒你"),
    "ja": ("いま保存して", "ちょうどいい時にお知らせ"),
}
FEATURES = {
    "en": "Price drops · Highlights · Trips",
    "zh-Hans": "比价降价 · 高亮摘录 · 行程提醒",
    "ja": "値下がり · ハイライト · 旅の予定",
}
CLOSING = {"en": "From saved to done.", "zh-Hans": "从保存到完成", "ja": "保存から完了まで"}
# The three screens of the opening card, as the header's: a ticket, a comparison, a highlight.
CARD_SCREENS = {
    "en": ["iPhone/Airline_ticket.PNG", "iPhone/Price_Compare.PNG", "iPhone/Highlight.PNG"],
    "zh-Hans": ["iPhone/Chinese/airline_ticket.PNG", "iPhone/Chinese/Price_Compare_Chinese.PNG", "iPhone/Chinese/highlight.PNG"],
    "ja": ["iPhone/Japannese/airline_ticket.PNG", "iPhone/Japannese/price_compare.PNG", "iPhone/Japannese/highlight.PNG"],
}
MAC_CARD_SCREEN = {"en": "Mac/Later_list.png", "zh-Hans": "Mac/Later_list_Chinese.png"}


class Layout:
    """Where the caption and the footage go, by the preview's kind."""
    def __init__(self, kind):
        self.kind = kind
        if kind == "iphone":      # under a two-line caption
            self.W, self.H, self.VW, self.VH, self.VX, self.VY = 886, 1920, 700, 1522, 93, 360
        elif kind == "duo":       # beside a three-line caption, at the open display's own shape
            self.W, self.H = 1920, 886
            self.VH = self.H - 80
            self.VW = round(self.VH * 2852 / 2006)
            self.VX, self.VY = self.W - self.VW - 40, 40
        elif kind == "ipad":      # under a two-line caption
            self.W, self.H, self.VW, self.VH, self.VX, self.VY = 1200, 1600, 960, 1280, 120, 280
        else:                     # mac: under a one-line caption, as wide as it goes
            self.W, self.H = 1920, 1080
            self.VH = 900
            self.VW = round(self.VH * 3456 / 2168)
            self.VX, self.VY = (self.W - self.VW) // 2, 150
        self.radius = 18 if kind == "mac" else 44


# Each preview: layout and caption language, then its cuts:
# (source under SCREENSHOTS_DIR, start, end, speed, caption lines[, crop]); "@card" is the
# opening card and "@end" the closing one; a still (.png) is held for end - start seconds.
# A crop (x, y, w, h, in the source's pixels) zooms in where a full screen's words would
# be too small to read; it's widened to the footage's shape around its centre.
PREVIEWS = {
    "iphone_en": ("iphone", "en", [
        ("@card", 0, CARD, 1, ()),
        ("iPhone/online_shopping_price_comparing.mov", 46.0, 49.6, 1.0, ("Same watch. Five shops.", "Cheapest first.")),
        ("iPhone/online_shopping_price_comparing.mov", 14.0, 22.4, 1.7, ("Share from any shop.", "Saved with its price.")),
        ("iPhone/highlight.mov", 3.0, 9.4, 1.5, ("Highlight in color,", "right on the page.")),
        ("iPhone/highlight.mov", 33.0, 43.5, 2.1, ("Open it later:", "every highlight is there.")),
        ("iPhone/airline_ticket.mp4", 7.0, 14.8, 1.6, ("Save your flight.", "Get reminded in time.")),
        ("iPhone/Add_Article.mov", 19.0, 23.0, 1.3, ("Save any paper.", "Read it when it suits.")),
        ("@end", 0, CARD, 1, ()),
    ]),
    "iphone_zh-Hans": ("iphone", "zh-Hans", [
        ("@card", 0, CARD, 1, ()),
        ("iPhone/Chinese/online_shopping_price_comparing.mp4", 63.0, 66.8, 1.0, ("同款商品，多家比价", "最低价在前")),
        ("iPhone/Chinese/Add_products_from_taobao_JD.MP4", 57.0, 67.5, 2.1, ("淘宝、京东一键保存", "价格自动记下")),
        ("iPhone/Chinese/highlight.mov", 4.0, 10.0, 1.4, ("彩色高亮", "直接标在网页上")),
        ("iPhone/Chinese/highlight.mov", 36.0, 49.0, 2.6, ("以后打开", "高亮都在原处")),
        ("iPhone/Chinese/airline_ticket.MP4", 5.0, 17.0, 2.3, ("保存机票", "起飞前准时提醒")),
        ("@end", 0, CARD, 1, ()),
    ]),
    # Its flight and paper scenes start after the save sheet (whose title there is
    # Safari's "スタートページ"), at the item.
    "iphone_ja": ("iphone", "ja", [
        ("@card", 0, CARD, 1, ()),
        ("iPhone/Japannese/online_shopping_price_comparing.mov", 28.0, 31.0, 1.0, ("同じiPhone、3つのショップ", "最安値が先頭に")),
        ("iPhone/Japannese/online_shopping_price_comparing.mov", 3.0, 15.0, 2.0, ("どの店からでも共有", "価格ごと保存")),
        ("iPhone/Japannese/highlights.mp4", 4.0, 9.0, 1.25, ("ページの上で", "カラーでハイライト")),
        ("iPhone/Japannese/highlights.mp4", 28.0, 35.0, 1.75, ("あとで開けば", "ハイライトがそのまま")),
        ("iPhone/Japannese/airline_ticket.mp4", 15.0, 22.0, 1.4, ("航空券を保存", "出発前にお知らせ")),
        ("iPhone/Japannese/Add_Article.mp4", 12.0, 17.0, 1.25, ("論文も記事も", "読みたい時に")),
        ("@end", 0, CARD, 1, ()),
    ]),
    "iphone_duo_en": ("duo", "en", [
        ("@card", 0, CARD, 1, ()),
        ("iPhone_Duo/English/inner_price_compare.png", 0.0, 3.0, 1.0, ("Same watch.", "Four shops.", "Cheapest first.")),
        ("iPhone_Duo/English/online_shopping_add_and_compare_price.mp4", 27.0, 35.0, 1.6, ("Share from", "any shop.", "Price saved.")),
        ("iPhone_Duo/English/highlight.mp4", 10.0, 16.0, 1.4, ("Highlight", "in color,", "on the page.")),
        ("iPhone_Duo/English/highlight.mp4", 42.5, 53.0, 2.2, ("Open it later:", "every highlight", "is there.")),
        ("iPhone_Duo/English/airline_ticket.mp4", 16.5, 22.5, 1.2, ("Save your flight.", "Get reminded", "in time.")),
        ("@end", 0, CARD, 1, ()),
    ]),
    "iphone_duo_zh-Hans": ("duo", "zh-Hans", [
        ("@card", 0, CARD, 1, ()),
        ("iPhone_Duo/Chinese/add_product_and_compare_price.mp4", 18.0, 21.5, 1.0, ("同款商品", "多家比价", "最低价在前")),
        ("iPhone_Duo/Chinese/add_product_and_compare_price.mp4", 4.0, 12.5, 1.7, ("任意网店", "一键保存", "价格自动记下")),
        ("iPhone_Duo/Chinese/highlight.mp4", 12.0, 17.5, 1.3, ("彩色高亮", "直接标在", "网页上")),
        ("iPhone_Duo/Chinese/highlight.mp4", 42.5, 57.5, 3.0, ("以后打开", "高亮都在", "原处")),
        ("iPhone_Duo/Chinese/airline_ticket.mp4", 15.7, 21.2, 1.2, ("保存机票", "起飞前", "准时提醒")),
        ("@end", 0, CARD, 1, ()),
    ]),
    "ipad_en": ("ipad", "en", [
        ("@card", 0, CARD, 1, ()),
        ("ipad/English/price_compare.png", 0.0, 3.0, 1.0, ("Same iPad. Three shops.", "Cheapest first.")),
        ("ipad/English/online_shopping_product_add_price_compare.mov", 4.0, 11.0, 1.6, ("Share from any shop.", "Saved with its price.")),
        ("ipad/English/highlight_on_webpage.png", 0.0, 3.0, 1.0, ("Highlight in color,", "right on the page.")),
        ("ipad/English/Highlight.png", 0.0, 2.6, 1.0, ("Every highlight,", "together in one place.")),
        ("ipad/English/add_ticket.mov", 17.8, 25.6, 1.5, ("Save your flight.", "Get reminded in time.")),
        ("@end", 0, CARD, 1, ()),
    ]),
    # No Chinese recordings for iPad: the English ones, under Chinese captions, with the
    # Chinese interface's stills.
    "ipad_zh-Hans": ("ipad", "zh-Hans", [
        ("@card", 0, CARD, 1, ()),
        ("ipad/Chinese/price_compare.png", 0.0, 3.0, 1.0, ("同款商品，多家比价", "最低价在前")),
        ("ipad/English/online_shopping_product_add_price_compare.mov", 4.0, 11.0, 1.6, ("任意网店一键保存", "价格自动记下")),
        ("ipad/Chinese/highlight_on_webpage.png", 0.0, 3.0, 1.0, ("彩色高亮", "直接标在网页上")),
        ("ipad/Chinese/highlight.png", 0.0, 2.6, 1.0, ("所有高亮", "集中在一处")),
        ("ipad/English/add_ticket.mov", 17.8, 25.6, 1.5, ("保存机票", "起飞前准时提醒")),
        ("@end", 0, CARD, 1, ()),
    ]),
    "mac_en": ("mac", "en", [
        ("@card", 0, CARD, 1, ()),
        ("Mac/add_online_shopping_products_and_compare_price.mov", 51.0, 54.5, 1.0, ("Same Mac mini. Three shops. Cheapest first.",)),
        ("Mac/add_online_shopping_products_and_compare_price.mov", 18.0, 27.0, 1.8, ("Share from any shop. Saved with its price.",)),
        ("Mac/add_highlight_and_open_highlight.mov", 3.0, 7.4, 1.1, ("Highlight in color, right on the page.",), (900, 650, 1950, 1220)),
        ("Mac/add_highlight_and_open_highlight.mov", 26.8, 38.0, 2.3, ("Open it later: every highlight is there.",)),
        ("Mac/add_ticket.mov", 7.0, 15.0, 1.6, ("Save your flight. Get reminded in time.",)),
        ("@end", 0, CARD, 1, ()),
    ]),
    "mac_zh-Hans": ("mac", "zh-Hans", [
        ("@card", 0, CARD, 1, ()),
        ("Mac/produces_add_and_price_compare_Chinese.mov", 48.0, 51.5, 1.0, ("同款 Mac mini，多家比价，最低价在前",)),
        ("Mac/produces_add_and_price_compare_Chinese.mov", 24.0, 31.5, 1.5, ("京东、天猫一键保存，价格自动记下",)),
        ("Mac/add_highlight_and_open_highlight.mov", 3.0, 7.4, 1.1, ("彩色高亮，直接标在网页上",), (900, 650, 1950, 1220)),
        ("Mac/add_highlight_and_open_highlight.mov", 26.8, 38.0, 2.3, ("以后打开，高亮都在原处",)),
        ("Mac/add_ticket.mov", 7.0, 15.0, 1.6, ("保存机票，起飞前准时提醒",)),
        ("@end", 0, CARD, 1, ()),
    ]),
}


def run(args):
    subprocess.run(args, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)


def size_of(path):
    if path.lower().endswith(".png"):
        return Image.open(path).size
    probe = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height",
                            "-of", "csv=p=0:s=x", path], capture_output=True, text=True).stdout.strip()
    return tuple(int(v) for v in probe.split("x")[:2])


def fitted_crop(size, aspect, crop=None):
    """The part of the source shown: the given crop (else the whole frame, without a Mac's
    camera strip), at the footage's shape, around its centre, inside the frame."""
    w, h = size
    if crop:
        x, y, cw, ch = crop
    elif (w, h) == (3456, 2234):
        x, y, cw, ch = 0, c.MAC_TOP, w, h - c.MAC_TOP
    else:
        x, y, cw, ch = 0, 0, w, h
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


def caption_frame(lang, lines, path, at):
    """The background, caption and shadow, with a clear rounded window for the footage."""
    W, H, VX, VY, VW, VH = at.W, at.H, at.VX, at.VY, at.VW, at.VH
    canvas = c.background(W, H).convert("RGBA")
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((VX, VY + 14, VX + VW, VY + VH + 14), at.radius, fill=(120, 40, 20, 70))
    canvas.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(22)))
    draw = ImageDraw.Draw(canvas)
    if at.kind == "duo":
        # Beside the footage: the scene above, its payoff below it, in the left column.
        head = c.fitted(lang, "bold", 76, list(lines), VX - 80)
        x, y = VX // 2, (H - int(head.size * 1.2) * len(lines)) // 2
    elif at.kind == "mac":
        head = c.fitted(lang, "bold", 58, list(lines), W - 160)
        x, y = W // 2, 46
    else:
        head = c.fitted(lang, "bold", 64 if at.kind == "iphone" else 72, list(lines), W - 90)
        x, y = W // 2, 92 if at.kind == "iphone" else 64
    for i, line in enumerate(lines):
        draw.text((x, y), line, font=head, fill=c.INK if i == 0 else c.CORAL, anchor="ma")
        y += int(head.size * 1.2)
    hole = Image.new("L", (W, H), 255)
    ImageDraw.Draw(hole).rounded_rectangle((VX, VY, VX + VW - 1, VY + VH - 1), at.radius, fill=0)
    canvas.putalpha(Image.composite(canvas.getchannel("A"), Image.new("L", (W, H), 0), hole))
    canvas.save(path)


def icon(size):
    image = Image.open(ICON).convert("RGBA").resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), round(size * 0.225), fill=255)
    image.putalpha(mask)
    out = Image.new("RGBA", (size + 80, size + 80), (0, 0, 0, 0))
    shadow = Image.new("RGBA", out.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((40, 50, 40 + size, 50 + size), round(size * 0.225), fill=(120, 40, 20, 70))
    out.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(16)))
    out.alpha_composite(image, (40, 40))
    return out


def mac_window(lang, width):
    """The Mac app's Later list, as a window with its shadow."""
    shot = Image.open(os.path.join(c.ROOT, MAC_CARD_SCREEN[lang])).convert("RGB").crop((0, c.MAC_TOP, 3456, c.MAC_TOP + 1975))
    shot = shot.resize((width, round(shot.size[1] * width / shot.size[0])), Image.LANCZOS)
    pad = 40
    out = Image.new("RGBA", (shot.size[0] + 2 * pad, shot.size[1] + 2 * pad), (0, 0, 0, 0))
    shadow = Image.new("RGBA", out.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((pad, pad + 12, pad + shot.size[0], pad + shot.size[1] + 12), 18, fill=(110, 35, 15, 80))
    out.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(20)))
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, shot.size[0] - 1, shot.size[1] - 1), 18, fill=255)
    out.paste(shot, (pad, pad), mask)
    return out


def card(lang, at, path, closing=False):
    """The opening card (what it is, what it's for, what it does best, on its own screens)
    or the closing one (the name and its line)."""
    W, H = at.W, at.H
    canvas = c.background(W, H).convert("RGBA")
    draw = ImageDraw.Draw(canvas)
    landscape = W > H
    phones = []
    if not closing:
        shots = [creative.screen(s) for s in CARD_SCREENS[lang]]
    if landscape:
        # Words on the left; on the right the Mac's window, or three phones.
        column = W * 0.42
        cx = column / 2 + 30
        size = round(H * 0.2)
        mark = icon(size)
        name = c.font(lang, "bold", round(H * 0.11))
        lines = [CLOSING[lang]] if closing else list(PURPOSE[lang])
        text = c.fitted(lang, "bold", round(H * 0.07), lines, column - 60)
        feature = c.fitted(lang, "regular", round(H * 0.045), [FEATURES[lang]], column - 60)
        block = mark.size[1] + name.size * 1.3 + text.size * 1.25 * len(lines) + (0 if closing else feature.size * 2)
        if closing:
            cx = W / 2
        y = (H - block) / 2
        canvas.alpha_composite(mark, (round(cx - mark.size[0] / 2), round(y)))
        y += mark.size[1] + 10
        draw.text((cx, y), NAME[lang], font=name, fill=c.INK, anchor="ma")
        y += name.size * 1.3
        for i, line in enumerate(lines):
            draw.text((cx, y), line, font=text, fill=c.CORAL if closing or i else c.INK, anchor="ma")
            y += text.size * 1.25
        if not closing:
            draw.text((cx, y + feature.size * 0.6), FEATURES[lang], font=feature, fill=c.GREY, anchor="ma")
            right = W - column
            if at.kind == "mac":
                window = mac_window(lang, round(right - 60))
                canvas.alpha_composite(window, (round(column), round((H - window.size[1]) / 2)))
            else:
                # As tall as three side by side fit in the space beside the words.
                gap = 36
                aspect = creative.phone(shots[0], 1000).size[0] / 1000 - 0.2
                h = round(min(H * 0.86, (right - 80 - 2 * gap) / (3 * aspect)))
                phones = [creative.phone(s, h) for s in shots]
                pad = h // 10
                widths = [p.size[0] - 2 * pad for p in phones]
                x = column + (right - sum(widths) - 2 * gap) / 2
                for p, width in zip(phones, widths):
                    creative.place(canvas, p, x + width / 2, (H - h) / 2 - pad)
                    x += width + gap
    else:
        cx = W / 2
        size = round(W * 0.22)
        mark = icon(size)
        y = H * (0.30 if closing else 0.06)
        canvas.alpha_composite(mark, (round(cx - mark.size[0] / 2), round(y)))
        y += mark.size[1] + 6
        name = c.font(lang, "bold", round(W * 0.11))
        draw.text((cx, y), NAME[lang], font=name, fill=c.INK, anchor="ma")
        y += name.size * 1.35
        lines = [CLOSING[lang]] if closing else list(PURPOSE[lang])
        text = c.fitted(lang, "bold", round(W * 0.068), lines, W - 100)
        for i, line in enumerate(lines):
            draw.text((cx, y), line, font=text, fill=c.CORAL if closing or i else c.INK, anchor="ma")
            y += text.size * 1.25
        if not closing:
            feature = c.fitted(lang, "regular", round(W * 0.042), [FEATURES[lang]], W - 100)
            y += feature.size * 0.4
            draw.text((cx, y), FEATURES[lang], font=feature, fill=c.GREY, anchor="ma")
            y += feature.size * 2.2
            # Three phones fanned under the words, the comparison in front.
            h = round(min(H - y - 40, W * 0.9))
            pad = h // 10
            side = round(h * 0.8)
            left, middle, right = (creative.phone(s, height) for s, height in zip(shots, (side, h, side)))
            creative.place(canvas, left, cx - W * 0.24, y + h * 0.1 - side // 10, angle=6)
            creative.place(canvas, right, cx + W * 0.24, y + h * 0.1 - side // 10, angle=-6)
            creative.place(canvas, middle, cx, y - pad)
    canvas.convert("RGB").save(path)


def clip_of(name, i, cut, at, lang):
    source, start, end, speed, lines = cut[:5]
    crop = cut[5] if len(cut) > 5 else None
    out = os.path.join(WORK, f"{name}_{i}.mp4")
    encode = ["-an", "-c:v", "libx264", "-preset", "slow", "-crf", "14", "-r", "30", "-pix_fmt", "yuv420p", out]
    if source in ("@card", "@end"):
        png = os.path.join(WORK, f"{name}_{i}.png")
        card(lang, at, png, closing=source == "@end")
        # A slow push in, so the card isn't a frozen frame.
        frames = round((end - start) * 30)
        run(["ffmpeg", "-y", "-v", "error", "-loop", "1", "-framerate", "30", "-t", str(end - start), "-i", png,
             "-vf", f"scale={at.W * 2}:{at.H * 2},zoompan=z='1+0.035*on/{frames}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)'"
                    f":d=1:s={at.W}x{at.H}:fps=30,format=yuv420p", *encode])
        return out
    frame = os.path.join(WORK, f"{name}_{i}.png")
    caption_frame(lang, lines, frame, at)
    path = os.path.join(c.ROOT, source)
    cw, ch, cx, cy = fitted_crop(size_of(path), at.VW / at.VH, crop)
    if source.lower().endswith(".png"):
        # A still of the app's own screen, held.
        source_args = ["-loop", "1", "-framerate", "30", "-t", str(end - start), "-i", path]
    else:
        source_args = ["-ss", str(start), "-to", str(end), "-i", path]
    run(["ffmpeg", "-y", "-v", "error", *source_args, "-i", frame,
         "-filter_complex",
         f"[0:v]setpts=(PTS-STARTPTS)/{speed},fps=30,crop={cw}:{ch}:{cx}:{cy},scale={at.VW}:{at.VH}:flags=lanczos,setsar=1[v];"
         f"color=c=white:s={at.W}x{at.H}:r=30[bg];[bg][v]overlay={at.VX}:{at.VY}:shortest=1[b];"
         f"[b][1:v]overlay=0:0,format=yuv420p[out]",
         "-map", "[out]", *encode])
    return out


def build(name):
    os.makedirs(WORK, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    kind, lang, cuts = PREVIEWS[name]
    at = Layout(kind)
    clips = [clip_of(name, i, cut, at, lang) for i, cut in enumerate(cuts)]
    # Cross-fades between the cuts.
    lengths = [float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", p],
                                    capture_output=True, text=True).stdout) for p in clips]
    total = sum(lengths) - FADE * (len(clips) - 1)
    assert 15 <= total <= 30, f"{name}: {total:.1f}s, App Store Connect takes 15 to 30"
    inputs = sum((["-i", p] for p in clips), [])
    graph, label, offset = [], "[0:v]", 0.0
    for i in range(1, len(clips)):
        offset += lengths[i - 1] - FADE
        out = f"[x{i}]"
        graph.append(f"{label}[{i}:v]xfade=transition=fade:duration={FADE}:offset={offset:.3f}{out}")
        label = out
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
