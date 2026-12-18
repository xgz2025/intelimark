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
# Short TikTok-native cuts (9:16, 10-12 s), made to hold the first three seconds: the
# phone's own screen, full-bleed, as a creator's screen recording; the hook line
# already on screen at the first frame, over the payoff itself; movement from the first
# frame; the app named only at the end, beside a question people answer in the
# comments; an ending that loops back to the start. Three hooks:
#   price      the same product, cheaper at another shop (money, a number)
#   shots      the screenshots saved "for later" and never seen again (relatable)
#   highlight  "stop screenshotting articles, do this instead" (a how-to)
# English and Japanese for TikTok; Simplified Chinese for Douyin and Xiaohongshu, which
# take a video showing other shops' pages as an ad for those shops: no price cut there,
# and no shop's page among its camera roll's screenshots.
# Usage: tiktok.py [--preview t,t,...] [kind_lang ...]   e.g. tiktok.py price_ja
#        (default: all; renders the film, its sound, and the sfx-only version)
import glob
import json
import os
import subprocess
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
import promo
from kit import FPS, CORAL, Clip, Footage, clamp, ease_in_cubic, ease_in_out_cubic, ease_out_back, ease_out_cubic, lerp
import copy_text as T

OUT = promo.OUT
WORK = promo.WORK
W, H = 1080, 1920
RED = (238, 52, 52)
EMOJI = os.environ.get("EMOJI_FONT", "/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf")
# TikTok's own overlays: the tabs or search bar along the top, the buttons down the
# right, the caption and sound along the bottom fifth. Words stay between them. And a
# 9:16 film fills a taller iPhone screen (19.5:9) by its height, so up to 9% of each
# side is cut off: the words keep clear of both edges (x from 0.095 to 0.795 of W).
TEXT_CX, TEXT_TOP, TEXT_W = W * 0.445, H * 0.14, W * 0.70
# TikTok, RedNote, Reels and Shorts fill a taller screen by cropping the video's sides (about
# 5% each side on TikTok, up to 8% on RedNote's full-screen player), and lay their own
# buttons and text over the right edge and the bottom. So a screen is drawn a little inset,
# over a blurred copy of itself: what the app shows stays whole when the sides are cut.
# Words keep to the middle (TEXT_W) and above SAFE_BOTTOM.
INSET = 0.86
SAFE_BOTTOM = H * 0.73


# Words -------------------------------------------------------------------------------

# Emoji presentation selectors: drawn by nothing here (the emoji itself is a picture), and
# some CJK fonts would draw them as a dotted circle.
_SELECTORS = "\ufe0e\ufe0f"


def _is_emoji(ch):
    o = ord(ch)
    return o >= 0x1F000 or 0x2600 <= o <= 0x27BF or o in (0x2B50, 0x2B55, 0x203C, 0x2049)


_emoji_cache = {}


def _emoji(ch, size):
    key = (ch, size)
    if key not in _emoji_cache:
        f = ImageFont.truetype(EMOJI, 109)
        img = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
        ImageDraw.Draw(img).text((10, 10), ch, font=f, embedded_color=True)
        img = img.crop(img.getbbox() or (0, 0, 1, 1))
        k = size / max(img.height, 1)
        _emoji_cache[key] = img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.LANCZOS)
    return _emoji_cache[key]


def plate_lines(lang, text, size, max_w):
    """TikTok's text style: each line on its own white plate, black words, the words in
    *stars* red. "\\n" breaks a line; "|" only marks where CJK may be split (dropped)."""
    cjk = lang in kit.CJK_INDEX
    while True:
        f = kit.font(lang, "black", size)
        ascent, descent = f.getmetrics()
        lines = []
        for raw in text.split("\n"):
            raw = raw.replace("|", "")
            runs, key, buf = [], False, ""
            for ch in raw:
                if ch == "*":
                    if buf:
                        runs.append((buf, key))
                    buf, key = "", not key
                else:
                    buf += ch
            if buf:
                runs.append((buf, key))
            lines.append(runs)

        def width(runs):
            w = 0
            for s, _ in runs:
                for ch in s:
                    if ch in _SELECTORS:
                        continue
                    w += size * 1.08 if _is_emoji(ch) else f.getlength(ch)
            return w
        widths = [width(r) for r in lines]
        if max(widths) + size * 0.9 <= max_w or size <= 30:
            break
        size -= 2
    pad_x, pad_y = size * 0.42, size * 0.22
    line_h = ascent + descent * 0.55
    images = []
    for runs, w in zip(lines, widths):
        pw, ph = int(w + 2 * pad_x), int(line_h + 2 * pad_y)
        img = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((0, 0, pw - 1, ph - 1), radius=size * 0.28, fill=(255, 255, 255, 250))
        x = pad_x
        base = pad_y + ascent * (0.98 if cjk else 1.0)
        for s, key in runs:
            for ch in s:
                if ch in _SELECTORS:
                    continue
                if _is_emoji(ch):
                    e = _emoji(ch, round(size * 0.98))
                    img.alpha_composite(e, (round(x + size * 0.05), round(base - ascent * 0.86)))
                    x += size * 1.08
                else:
                    d.text((x, base), ch, font=f, fill=(RED if key else (18, 18, 20)) + (255,), anchor="ls")
                    x += f.getlength(ch)
        images.append(img)
    return images, size


def text_block(lang, text, size, max_w=TEXT_W):
    """The lines stacked, overlapping a little as TikTok's do, with a soft shadow."""
    lines, size = plate_lines(lang, text, size, max_w)
    gap = -round(size * 0.10)
    bw = max(i.width for i in lines)
    bh = sum(i.height for i in lines) + gap * (len(lines) - 1)
    pad = 30
    out = Image.new("RGBA", (bw + 2 * pad, bh + 2 * pad), (0, 0, 0, 0))
    y = pad
    for img in lines:
        out.alpha_composite(img, (pad + (bw - img.width) // 2, y))
        y += img.height + gap
    shadow = Image.new("RGBA", out.size, (0, 0, 0, 0))
    shadow.putalpha(out.getchannel("A").point(lambda v: int(v * 0.35)))
    shadow = shadow.filter(ImageFilter.GaussianBlur(10))
    final = Image.new("RGBA", out.size, (0, 0, 0, 0))
    final.alpha_composite(shadow, (0, 6))
    final.alpha_composite(out)
    return final


def caption(film, start, end, text, size=74, top=TEXT_TOP, cx=TEXT_CX, instant=False, cue=True, image=None):
    """A block of words from `start` to `end`. At the very first frame (`instant`) it's
    already there: nothing to wait for."""
    img = image or text_block(film.lang, text, size)

    def draw(canvas, t, d):
        p = 1.0 if instant else ease_out_back(t / 0.22, 2.2)
        a = 1.0 if instant else clamp(t / 0.08)
        kit.paste_center(canvas, img, cx, top + img.height / 2, alpha=a, scale=0.85 + 0.15 * p)
    film.add(start, end, draw, z=60)
    if cue and not instant:
        film.cue(start, "pop", 0.7)
    return img


# The screen, full-bleed -----------------------------------------------------------------

_masks = {}


def _inset_mask(w, h):
    """Rounded corners for the inset screen, as a phone's own."""
    if (w, h) not in _masks:
        m = Image.new("L", (w * 2, h * 2), 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, w * 2 - 1, h * 2 - 1), radius=w * 2 * 0.06, fill=255)
        _masks[(w, h)] = m.resize((w, h), Image.LANCZOS)
    return _masks[(w, h)]


class Screen:
    """A recording filling the frame, as a screen recording does: (t, fx, fy, zoom)
    keyframes over it (zoom 1 fits its width), a quick punch-in at each cut. Boxes and
    stickers in the screen's fractions; banners slide down over it."""

    def __init__(self, film, start, clips, cams=((0, 0.5, 0.5, 1.0),), boxes=(), stickers=(), banners=(), punch=True,
                 cut_cue=True):
        self.film, self.start, self.clips = film, start, clips
        self.cams = sorted(cams)
        src_w, src_h = kit.probe_size(os.path.join(kit.ROOT, clips[0].source))
        self.aspect = src_h / src_w
        zmax = max(z for *_, z in self.cams) * (1.07 if punch else 1.0)
        rw = round(W * zmax) // 2 * 2
        self.read = (rw, round(rw * self.aspect) // 2 * 2)
        self.boxes, self.stickers, self.banners, self.punch = boxes, stickers, banners, punch
        self.length = sum(c.length for c in clips)
        self.end = start + self.length
        self.offsets, off = [], 0.0
        for c in clips:
            self.offsets.append(off)
            for ts, x, y in c.taps:
                film.cue(start + off + (ts - c.start) / c.speed, "tap", 0.9)
            off += c.length
        if cut_cue and start > 0:
            film.cue(start - 0.06, "whoosh", 0.7)
        for b in banners:
            film.cue(start + b[0], "ding", 1.0)
        for s in stickers:
            film.cue(start + s[0], "coin", 1.0)
        self._footage = {}
        self._stickers = {}
        film.add(start, self.end, self.draw, z=10)

    def footage(self, i):
        if i not in self._footage:
            c = self.clips[i]
            self._footage[i] = Footage(c.source, c.start, c.end, c.speed, self.read, status_bar=c.status_bar, hold=c.still)
        return self._footage[i]

    def cam(self, t):
        cams = self.cams
        if t <= cams[0][0]:
            return cams[0][1:]
        for a, b in zip(cams, cams[1:]):
            if t <= b[0]:
                p = ease_in_out_cubic((t - a[0]) / max(1e-6, b[0] - a[0]))
                return tuple(lerp(x, y, p) for x, y in zip(a[1:], b[1:]))
        return cams[-1][1:]

    def draw(self, canvas, t, d):
        i = max(j for j, o in enumerate(self.offsets) if o <= t + 1e-9)
        local = t - self.offsets[i]
        clip = self.clips[i]
        frame = self.footage(i).frame(int(local * FPS))
        if i > 0 and (i - 1) in self._footage and local > 0.1:
            self._footage.pop(i - 1).close()
        src_t = clip.start + local * clip.speed
        rw, rh = frame.size
        for t0, t1, bx0, by0, bx1, by1 in clip.blur:
            if t0 <= src_t <= t1:
                box = (round(bx0 * rw), round(by0 * rh), round(bx1 * rw), round(by1 * rh))
                frame = frame.copy()
                frame.paste(frame.crop(box).filter(ImageFilter.GaussianBlur(rw * 0.03)), box[:2])
        fx, fy, zoom = self.cam(t)
        if self.punch:
            zoom *= 1 + 0.07 * (1 - ease_out_cubic(local / 0.22))
        f = W * zoom / rw                      # read pixels to canvas pixels
        vw, vh = W / f, H / f
        cx = min(max(fx * rw, vw / 2), rw - vw / 2)
        cy = min(max(fy * rh, vh / 2), rh - vh / 2)
        x0, y0 = cx - vw / 2, cy - vh / 2
        view = frame.crop((round(x0), round(y0), round(x0 + vw), round(y0 + vh))).resize((W, H), Image.BILINEAR)
        if INSET >= 1:
            canvas.paste(view, (0, 0))
            to_canvas = lambda nx, ny: ((nx * rw - x0) * f, (ny * rh - y0) * f)
        else:
            iw, ih = round(W * INSET), round(H * INSET)
            ox, oy = (W - iw) // 2, (H - ih) // 2
            back = view.resize((W // 12, H // 12), Image.BILINEAR).filter(ImageFilter.GaussianBlur(3))
            back = Image.blend(back.resize((W, H), Image.BILINEAR), Image.new("RGB", (W, H), (0, 0, 0)), 0.35)
            canvas.paste(back, (0, 0))
            canvas.paste(view.resize((iw, ih), Image.LANCZOS), (ox, oy), _inset_mask(iw, ih))
            to_canvas = lambda nx, ny: (ox + (nx * rw - x0) * f * INSET, oy + (ny * rh - y0) * f * INSET)
        for ts, x, y in clip.taps:
            p = (local - (ts - clip.start) / clip.speed) / 0.5
            if 0 < p < 1:
                layer = canvas.convert("RGBA")
                kit.draw_ripple(layer, *to_canvas(x, y), p, W * 0.07)
                canvas.paste(layer.convert("RGB"))
        for t_in, nx0, ny0, nx1, ny1 in self.boxes:
            if t >= t_in:
                p = ease_out_cubic((t - t_in) / 0.3)
                xa, ya = to_canvas(nx0, ny0)
                xb, yb = to_canvas(nx1, ny1)
                grow = 1 + 0.08 * (1 - p)
                mx, my, hw, hh = (xa + xb) / 2, (ya + yb) / 2, (xb - xa) / 2 * grow, (yb - ya) / 2 * grow
                layer = Image.new("RGBA", (round(hw * 2) + 40, round(hh * 2) + 40), (0, 0, 0, 0))
                ImageDraw.Draw(layer).rounded_rectangle((20, 20, 20 + hw * 2, 20 + hh * 2), min(hh, 34),
                                                        outline=RED + (int(255 * p),), width=10)
                canvas.paste(layer, (round(mx - layer.width / 2), round(my - layer.height / 2)), layer)
        for t_in, text, nx, ny, size in self.stickers:
            if t >= t_in:
                if text not in self._stickers:
                    self._stickers[text] = kit.sticker(self.film.lang, text, size, color=RED)
                p = (t - t_in) / 0.35
                x, y = to_canvas(nx, ny)
                bob = np.sin((t - t_in) * 3.4) * size * 0.05
                kit.paste_center(canvas, self._stickers[text], x, y + bob, alpha=clamp(p * 3), scale=0.3 + 0.7 * ease_out_back(p, 2.8))
        for t_in, t_out, title, body, when in self.banners:
            if t_in <= t <= t_out:
                key = (title, body)
                if key not in self._stickers:
                    self._stickers[key] = kit.banner(self.film.lang, round(W * 0.84), title, body, when)
                img = self._stickers[key]
                p_in = ease_out_back((t - t_in) / 0.4, 1.3)
                p_out = ease_in_cubic((t - (t_out - 0.25)) / 0.25)
                y = lerp(-img.height, H * 0.335, p_in) - p_out * (H * 0.335 + img.height)
                canvas.paste(img, (round(TEXT_CX - img.width / 2), round(y)), img)


# Screenshots piling up ------------------------------------------------------------------

def grid_tiles(lang, n=140):
    """Square thumbnails of saved screens, as the Photos grid shows them: frames from the
    recordings and the screenshots, the language's own first."""
    os.makedirs(os.path.join(WORK, "tiles"), exist_ok=True)
    own = {"en": "iPhone/*.", "ja": "iPhone/Japannese/*.", "zh": "iPhone/Chinese/*."}[lang]
    sources = []
    for pattern in (own, "iPhone/*.", "iPhone_Duo/*/*.", "iPhone/Chinese/*."):
        for ext in ("mov", "mp4", "MP4", "PNG", "png", "JPG"):
            sources += sorted(glob.glob(os.path.join(kit.ROOT, pattern + ext)))
    if lang in NO_SHOPS:
        sources = [p for p in sources if not any(w in os.path.basename(p).lower() for w in SHOP_WORDS)]
    seen, tiles = set(), []
    for path in sources:
        if path in seen:
            continue
        seen.add(path)
        if path.lower().endswith((".png", ".jpg")):
            tiles.append((path, None))
        else:
            dur = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                                       capture_output=True, text=True).stdout or 0)
            first = 3.0 if lang in NO_SHOPS else 1.0
            for k in range(int((dur - first) // 2.5) + 1):
                tiles.append((path, first + k * 2.5))
    rng = np.random.default_rng(11)
    rng.shuffle(tiles)
    out = []
    for path, at in tiles[:n]:
        name = os.path.join(WORK, "tiles", f"{abs(hash((os.path.basename(path), at))) % 10**10}.png")
        if not os.path.exists(name):
            if at is None:
                img = Image.open(path).convert("RGB")
            else:
                raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{at:.2f}", "-i", path, "-frames:v", "1", "-vf", "scale=400:-1",
                                      "-f", "image2pipe", "-vcodec", "png", "-"], capture_output=True).stdout
                if not raw:
                    continue
                import io
                img = Image.open(io.BytesIO(raw)).convert("RGB")
            w, h = img.size
            side = min(w, h)
            top = round(h * 0.18) if h > w else 0
            img.crop(((w - side) // 2, top, (w - side) // 2 + side, top + side)).resize((268, 268), Image.LANCZOS).save(name)
        out.append(Image.open(name).convert("RGB"))
    return out


def camera_roll(film, start, end, stop_at, count_text):
    """The Photos grid racing past, a blur of screenshots, braking to a stop."""
    tiles = grid_tiles(film.lang)
    cols, gap = 4, 4
    side = (W - gap * (cols - 1)) // cols
    rows = (len(tiles) + cols - 1) // cols
    strip = Image.new("RGB", (W, rows * (side + gap)), (255, 255, 255))
    for k, tile in enumerate(tiles):
        strip.paste(tile.resize((side, side)), ((k % cols) * (side + gap), (k // cols) * (side + gap)))
    speed = 2600.0                 # px a second: fast, but tiles still read as screenshots
    pill = text_block(film.lang, count_text, 46)

    ramp, brake = 0.35, 0.45
    run = stop_at - start

    def vel(t):
        # Sharp and readable at the first frame, racing within a third of a second,
        # braking to the stop.
        if t < ramp:
            return speed * (0.25 + 0.75 * t / ramp)
        if t < run - brake:
            return speed
        return speed * (1 - clamp((t - (run - brake)) / brake))

    table = np.cumsum([vel(k / FPS) / FPS for k in range(int((run + 2) * FPS))])
    travel_max = strip.height - H - 1

    def pos(t):
        return min(float(table[min(int(t * FPS), len(table) - 1)]), travel_max)

    def draw(canvas, t, d):
        y = pos(t)
        v = vel(t)
        frame = strip.crop((0, round(y), W, round(y) + H))
        if v > 900:
            # A little motion blur along the scroll: three copies, a third of a frame's
            # travel apart.
            step = v / FPS / 3
            acc = np.zeros((H, W, 3), np.float32)
            for k in range(3):
                yy = min(round(y + k * step), strip.height - H)
                acc += np.asarray(strip.crop((0, yy, W, yy + H)), np.float32)
            frame = Image.fromarray((acc / 3).astype(np.uint8))
        if t > stop_at - start:
            dim = clamp((t - (stop_at - start)) / 0.25) * 0.35
            frame = Image.blend(frame, Image.new("RGB", frame.size, (0, 0, 0)), dim)
        canvas.paste(frame, (0, 0))
        kit.paste_center(canvas, pill, TEXT_CX, H * 0.70, alpha=1.0)
    film.add(start, end, draw, z=10)
    for k in range(int((stop_at - start) / 0.12)):
        film.cue(start + k * 0.12, "flick", 0.35)


# The ending: the question, and the app's name -------------------------------------------

def ending(film, start, end, question, name_line):
    q = text_block(film.lang, question, 92)
    icon = kit.app_icon(140, shadow=False)
    # The icon and the name together keep within the words' width.
    name = text_block(film.lang, name_line, 60, max_w=TEXT_W - icon.width - 10)

    def draw(canvas, t, d):
        # The screen steps back a little, so the question is the thing to read.
        dim = Image.new("RGB", canvas.size, (0, 0, 0))
        canvas.paste(Image.blend(canvas, dim, 0.32 * clamp(t / 0.2)))
        p = ease_out_back(t / 0.3, 1.8)
        kit.paste_center(canvas, q, TEXT_CX, TEXT_TOP + q.height / 2, alpha=clamp(t / 0.08), scale=0.85 + 0.15 * p)
        r = ease_out_back((t - 0.25) / 0.35, 2.0)
        if t > 0.25:
            y = TEXT_TOP + q.height + 40 + name.height / 2
            total = icon.width + 10 + name.width
            x = TEXT_CX - total / 2
            kit.paste_center(canvas, icon, x + icon.width / 2, y, scale=0.6 + 0.4 * r)
            kit.paste_center(canvas, name, x + icon.width + 10 + name.width / 2, y, scale=0.6 + 0.4 * r)
    film.add(start, end, draw, z=60)
    film.cue(start, "hit", 0.9)
    film.cue(start + 0.25, "pop", 0.8)


# Footage -----------------------------------------------------------------------------

_JA = "iPhone/Japannese/"
_ZH = "iPhone/Chinese/"
# Douyin and Xiaohongshu read another shop's page in a video as an ad for that shop.
NO_SHOPS = {"zh"}
SHOP_WORDS = ("shop", "price", "taobao", "product", "scan", "result")
_SHOP_EN = "iPhone/online_shopping_price_comparing.mov"
_SHOP_JA = _JA + "online_shopping_price_comparing.mov"
_SHEET_JA = (0.0, 0.53, 1.0, 0.70)

SRC = {
    "en": {
        "compare": Clip(_SHOP_EN, 48.6, 48.6, 1.0, still=True),
        "box": (0.06, 0.468, 0.94, 0.572),
        "sticker": ("-$26", 0.36, 0.595, 84),
        "compare_cam": (0.5, 0.60),
        "share": Clip(_SHOP_EN, 29.5, 34.4, 1.6, taps=[(32.3, 0.826, 0.405), (33.6, 0.43, 0.355), (34.1, 0.92, 0.10)],
                      blur=[(29.6, 32.7, 0.0, 0.18, 1.0, 0.33)]),
        "group": Clip(_SHOP_EN, 38.0, 47.6, 2.6),
        "hl_add": Clip("iPhone/highlight.mov", 3.6, 8.6, 1.5),
        "hl_add_cam": (0.5, 0.40, 1.08),
        "hl_more": Clip("iPhone/highlight.mov", 12.6, 16.6, 1.8),
        "hl_more_cam": (0.5, 0.58, 1.06),
        "hl_open": Clip("iPhone/highlight.mov", 32.6, 39.4, 2.0),
        "hl_end": Clip("iPhone/highlight.mov", 39.5, 39.5, 1.0, still=True),
        "trip": Clip("iPhone/airline_ticket.mp4", 7.0, 12.0, 1.6),
        "read": Clip("iPhone/Add_Article.mov", 9.0, 12.6, 1.05, taps=[(9.9, 0.20, 0.377), (11.9, 0.33, 0.618)]),
        "later": Clip("iPhone/Later_List.PNG", 0, 0, 1.0, still=True),
    },
    "ja": {
        "compare": Clip(_SHOP_JA, 29.0, 29.0, 1.0, still=True),
        "box": (0.06, 0.454, 0.94, 0.554),
        "sticker": ("-¥36,100", 0.38, 0.577, 76),
        "compare_cam": (0.5, 0.55),
        "share": Clip(_SHOP_JA, 7.6, 12.4, 1.6, taps=[(9.85, 0.83, 0.746), (11.0, 0.44, 0.378), (12.1, 0.92, 0.10)],
                      blur=[(8.6, 10.05) + _SHEET_JA]),
        "group": Clip(_SHOP_JA, 24.3, 29.6, 1.7),
        "hl_add": Clip(_JA + "highlights.mp4", 4.6, 8.6, 1.4),
        "hl_add_cam": (0.5, 0.40, 1.08),
        "hl_more": Clip(_JA + "highlights.mp4", 12.4, 16.0, 1.8),
        "hl_more_cam": (0.5, 0.50, 1.06),
        "hl_open": Clip(_JA + "highlights.mp4", 33.0, 38.4, 2.0),
        "hl_end": Clip(_JA + "highlights.mp4", 38.4, 38.4, 1.0, still=True),
        "trip": Clip(_JA + "airline_ticket.mp4", 16.3, 21.5, 1.6),
        "read": Clip(_JA + "Add_Article.mp4", 7.6, 11.2, 1.05, taps=[(8.0, 0.19, 0.354), (9.25, 0.75, 0.595)]),
        "later": Clip(_JA + "Later_List.PNG", 0, 0, 1.0, still=True),
    },
    "zh": {
        "hl_add": Clip(_ZH + "highlight.mov", 6.5, 10.1, 1.2),
        "hl_add_cam": (0.5, 0.60, 1.08),
        "hl_more": Clip(_ZH + "highlight.mov", 14.6, 19.2, 1.8),
        "hl_more_cam": (0.5, 0.62, 1.06),
        "hl_open": Clip(_ZH + "highlight.mov", 38.0, 43.6, 2.0),
        "hl_end": Clip(_ZH + "highlight.mov", 43.6, 43.6, 1.0, still=True),
        "trip": Clip(_ZH + "airline_ticket.MP4", 13.9, 18.2, 1.4),
        "read": Clip(_ZH + "Add_Article.MP4", 5.8, 10.2, 1.25, taps=[(6.6, 0.19, 0.354), (8.8, 0.72, 0.598)]),
        # The Later list with the paper and the flight on top (and no shop's item).
        "later": Clip(_ZH + "Add_Article.MP4", 14.3, 14.3, 1.0, still=True),
    },
}

COPY = {
    "en": {
        "price_hook": "I almost paid\n*$26 more* for the\nexact same watch 😭",
        "price_share": "Just hit *Share* on any shop",
        "price_group": "It lines up every shop\n*cheapest first* 🤯",
        "price_q": "Which shop\nwould you have\nbought from? 👇",
        "shots_hook": "me screenshotting stuff\nto look at *\"later\"*",
        "shots_count": "2,847 screenshots",
        "shots_never": "*never* looked at them again 💀",
        "shots_back": "now they come back\n*right when I need them*",
        "shots_read": "even reminds me to\n*read that paper* 📚",
        "shots_q": "how many\nscreenshots do\nyou have? 👇",
        "hl_hook": "Stop screenshotting\narticles.\n*Do this instead* 👇",
        "hl_more": "*Highlight* right on the page",
        "hl_open": "open it later:\n*every highlight\nis still there*",
        "hl_q": "screenshot or\nbookmark? which\none are you? 👇",
        "name": "Laterwise · free on iPhone",
    },
    "ja": {
        "price_hook": "同じiPhoneなのに\n*¥36,100*も高く\n買うところだった😭",
        "price_share": "ショップで*共有*を押すだけ",
        "price_group": "全ショップを\n*最安値順*に並べてくれる🤯",
        "price_q": "どこで買う派？👇",
        "shots_hook": "「あとで見る」つもりで\n撮りためた*スクショ*",
        "shots_count": "スクショ 2,847枚",
        "shots_never": "*一度も*見返してない💀",
        "shots_back": "今は*必要な時に*\n向こうから戻ってくる",
        "shots_read": "読みたい論文も\n*朝にリマインド*📚",
        "shots_q": "スクショ何枚ある？👇",
        "hl_hook": "記事のスクショ、\n*もうやめて*\nこれ使って👇",
        "hl_more": "ページに*直接ハイライト*",
        "hl_open": "あとで開いても\n*ハイライトがそのまま*",
        "hl_q": "スクショ派？\nブックマーク派？👇",
        "name": "あとで使う（無料）",
    },
    "zh": {
        "shots_hook": "说好“以后再看”\n存下的*截图*",
        "shots_count": "截图 2,847 张",
        "shots_never": "*一次*都没再看过💀",
        "shots_back": "现在它们会\n*在需要时*自己回来",
        "shots_read": "想读的论文\n*明早提醒我读*📚",
        "shots_q": "你相册里\n有多少张截图？👇",
        "hl_hook": "别再截图\n保存文章了\n*试试这个*👇",
        "hl_more": "直接在网页上*划重点*",
        "hl_open": "下次打开\n*重点都还在原处*",
        "hl_q": "你是截图党\n还是收藏党？👇",
        "name": "留一手（免费）",
    },
}


# Films -------------------------------------------------------------------------------

def _film(kind, lang):
    f = promo.Film(f"tiktok-{kind}_{lang}", lang, W, H)
    f.marks["drop"] = 0.0          # the beat's on from the first frame
    f.cue(0.0, "impact", 0.8)
    return f


def _hold(clip, seconds):
    return Clip(clip.source, clip.start, clip.start + seconds, 1.0, still=True)


def price(lang):
    if lang in NO_SHOPS:
        raise SystemExit(f"price_{lang}: shops' pages can't be shown on {lang}'s platforms")
    f, s, c = _film("price", lang), SRC[lang], COPY[lang]
    fx, fy = s["compare_cam"]
    t = 0.0
    # The comparison itself at the first frame, the cheapest shop circled, the saving.
    sh = Screen(f, t, [_hold(s["compare"], 2.0)], cams=[(0, fx, fy, 1.10), (2.0, fx, fy, 1.04)],
                boxes=[(0.18,) + s["box"]], stickers=[(0.55,) + s["sticker"]], punch=False)
    caption(f, 0.0, sh.end, c["price_hook"], 96, instant=True)
    t = sh.end
    sh = Screen(f, t, [s["share"]], cams=[(0, 0.5, 0.5, 1.0)])
    caption(f, t, sh.end, c["price_share"], 84)
    t = sh.end
    sh = Screen(f, t, [s["group"]], cams=[(0, 0.5, 0.5, 1.0), (s["group"].length, fx, fy, 1.04)],
                boxes=[(s["group"].length - 0.45,) + s["box"]])
    caption(f, t, sh.end, c["price_group"], 84)
    t = sh.end
    sh = Screen(f, t, [_hold(s["compare"], 2.3)], cams=[(0, fx, fy, 1.04), (2.3, fx, fy, 1.10)],
                boxes=[(0.0,) + s["box"]], cut_cue=False)
    ending(f, t, sh.end, c["price_q"], c["name"])
    f.marks["outro"] = t
    f.marks["end"] = sh.end
    return f


def shots(lang):
    f, s, c = _film("shots", lang), SRC[lang], COPY[lang]
    stop = 1.75
    camera_roll(f, 0.0, 2.65, stop, c["shots_count"])
    caption(f, 0.0, stop, c["shots_hook"], 96, instant=True)
    caption(f, stop, 2.65, c["shots_never"], 92)
    f.cue(stop, "impact", 0.9)
    t = 2.65
    trip = s["trip"]
    banner = T.COPY[lang]["banner_trip"]
    sh = Screen(f, t, [trip], cams=[(0, 0.5, 0.5, 1.0), (trip.length, 0.5, 0.5, 1.06)],
                banners=[(0.45, trip.length - 0.05) + banner])
    caption(f, t, sh.end, c["shots_back"], 84)
    t = sh.end
    read = s["read"]
    sh = Screen(f, t, [read], cams=[(0, 0.5, 0.5, 1.0), (read.length, 0.5, 0.5, 1.06)],
                banners=[(read.length - 1.4, read.length) + T.COPY[lang]["banner_read"]])
    caption(f, t, sh.end, c["shots_read"], 84)
    t = sh.end
    sh = Screen(f, t, [_hold(s["later"], 2.2)], cams=[(0, 0.5, 0.5, 1.0), (2.2, 0.5, 0.5, 1.08)])
    ending(f, t, sh.end, c["shots_q"], c["name"])
    f.marks["outro"] = t
    f.marks["end"] = sh.end
    return f


def highlight(lang):
    f, s, c = _film("highlight", lang), SRC[lang], COPY[lang]
    a = s["hl_add"]
    fx, fy, z = s["hl_add_cam"]
    sh = Screen(f, 0.0, [a], cams=[(0, fx, fy, z), (a.length, fx, fy, z * 0.97)], punch=False)
    caption(f, 0.0, sh.end, c["hl_hook"], 96, instant=True)
    t = sh.end
    b = s["hl_more"]
    fx, fy, z = s["hl_more_cam"]
    sh = Screen(f, t, [b], cams=[(0, fx, fy, z), (b.length, fx, fy, z * 0.97)])
    caption(f, t, sh.end, c["hl_more"], 84)
    t = sh.end
    o = s["hl_open"]
    sh = Screen(f, t, [o], cams=[(0, 0.5, 0.5, 1.0), (o.length, 0.5, 0.52, 1.04)])
    caption(f, t, sh.end, c["hl_open"], 84)
    t = sh.end
    sh = Screen(f, t, [_hold(s["hl_end"], 2.2)], cams=[(0, 0.5, 0.52, 1.04), (2.2, 0.5, 0.52, 1.08)], cut_cue=False)
    ending(f, t, sh.end, c["hl_q"], c["name"])
    f.marks["outro"] = t
    f.marks["end"] = sh.end
    return f


FILMS = {"price": price, "shots": shots, "highlight": highlight}


def finish(kind, lang):
    """The film, its music and effects (-14 LUFS), and the effects alone (to post with a
    sound picked in TikTok's editor)."""
    film = FILMS[kind](lang)
    video = promo.render(film, OUT)
    name = film.name
    cues = os.path.join(WORK, f"{name}_cues.json")
    prefix = os.path.join(WORK, name)
    subprocess.run([sys.executable, os.path.join(kit.HERE, "audio.py"), cues, prefix], check=True)
    platform = "douyin" if lang == "zh" else "tiktok"
    folder = os.path.join(OUT, {"en": "TikTok/English", "ja": "TikTok/Japanese", "zh": "Douyin"}[lang])
    os.makedirs(folder, exist_ok=True)
    for suffix, wav, target in (("", prefix + "_mix.wav", -14), ("_sfx-only", prefix + "_sfx.wav", -16)):
        out = os.path.join(folder, f"Laterwise_{platform}_{kind}_{lang}{suffix}.mp4")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", video, "-i", wav, "-map", "0:v", "-map", "1:a", "-c:v", "copy",
                        "-af", promo.loudness(wav, target), "-c:a", "aac", "-b:a", "320k", "-ar", "48000", "-ac", "2",
                        "-shortest", "-movflags", "+faststart", out], check=True)
        print(out, flush=True)


if __name__ == "__main__":
    args = sys.argv[1:]
    preview = None
    if args and args[0] == "--preview":
        preview = [float(v) for v in args[1].split(",")]
        args = args[2:]
    names = args or [f"{k}_{l}" for k in FILMS for l in ("en", "ja", "zh") if not (k == "price" and l in NO_SHOPS)]
    os.makedirs(WORK, exist_ok=True)
    for name in names:
        kind, lang = name.split("_")
        if preview is not None:
            out = os.path.join(OUT, "preview")
            os.makedirs(out, exist_ok=True)
            promo.render(FILMS[kind](lang), out, preview)
        else:
            finish(kind, lang)
