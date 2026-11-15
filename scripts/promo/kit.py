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
# The promotional videos' building blocks: fonts, easing, animated captions, device
# frames (iPhone, iPad, MacBook), the screen recordings as frames (with a clean status
# bar), stickers, taps, notification banners and the warm background.
import io
import os
import subprocess
import numpy as np
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
ROOT = os.environ.get("SCREENSHOTS_DIR", os.path.expanduser("~/laterwise_screenshots"))
ICON = os.path.join(REPO, "App/Shared/Assets.xcassets/AppIcon.appiconset/AppIcon-iOS.png")
BADGES = os.environ.get("BADGES_DIR", os.path.join(HERE, "badges"))
INTER = os.environ.get("INTER_DIR", "/usr/share/fonts/opentype/inter/")
CJK = os.environ.get("CJK_DIR", "/usr/share/fonts/opentype/noto/")
CJK_INDEX = {"zh": 2, "ja": 0}
FPS = 60

CORAL = (232, 85, 63)
CORAL_DEEP = (205, 62, 44)
INK = (24, 24, 28)
GREY = (98, 98, 108)
CREAM_TOP = (255, 238, 230)
CREAM_BOTTOM = (255, 249, 245)


# Easing ------------------------------------------------------------------------------

def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else hi if v > hi else v


def ease_out_cubic(t):
    t = clamp(t)
    return 1 - (1 - t) ** 3


def ease_in_out_cubic(t):
    t = clamp(t)
    return 4 * t ** 3 if t < 0.5 else 1 - (-2 * t + 2) ** 3 / 2


def ease_out_back(t, s=1.6):
    t = clamp(t)
    return 1 + (s + 1) * (t - 1) ** 3 + s * (t - 1) ** 2


def ease_in_cubic(t):
    t = clamp(t)
    return t ** 3


def lerp(a, b, t):
    return a + (b - a) * t


# Fonts -------------------------------------------------------------------------------

@lru_cache(maxsize=256)
def font(lang, weight, size):
    size = max(8, int(size))
    if lang in CJK_INDEX:
        name = "NotoSansCJK-Bold.ttc" if weight in ("black", "bold", "semibold") else "NotoSansCJK-Regular.ttc"
        return ImageFont.truetype(CJK + name, size, index=CJK_INDEX[lang])
    name = {
        "black": "InterDisplay-Black.otf",
        "bold": "InterDisplay-Bold.otf",
        "semibold": "Inter-SemiBold.otf",
        "medium": "Inter-Medium.otf",
        "regular": "Inter-Regular.otf",
    }[weight]
    return ImageFont.truetype(INTER + name, size)


# Captions ----------------------------------------------------------------------------

class Caption:
    """Words that pop in one by one, a keyword on a coral marker, then lift away.

    Markup: lines split by "\\n"; tokens by spaces (or "|" for Chinese and Japanese,
    which have no spaces); a token in *stars* is the keyword.
    """

    def __init__(self, lang, text, max_w, size, weight="black", color=INK, line_gap=1.12,
                 stagger=0.07, align="center"):
        self.lang, self.color, self.stagger, self.align = lang, color, stagger, align
        cjk = lang in CJK_INDEX
        lines = []
        for raw in text.split("\n"):
            parts = raw.split("|") if cjk else raw.split(" ")
            lines.append([(p.strip("*").replace("_", " "), p.startswith("*") and p.endswith("*") and len(p) > 2) for p in parts if p])
        # The largest size at which every line fits.
        while size > 16:
            f = font(lang, weight, size)
            space = 0 if cjk else f.getlength(" ")
            widths = [self._line_width(line, f, space) for line in lines]
            if max(widths) <= max_w:
                break
            size -= 2
        self.font, self.size = f, size
        self.space = space
        ascent, descent = f.getmetrics()
        # Room for a keyword's marker between lines; CJK glyphs stand taller.
        self.line_h = int(size * (line_gap + (0.26 if cjk else 0.08)))
        self.ascent, self.descent = ascent, descent
        self.tokens = []   # (image, x, y, index, keyword) relative to the block's top centre
        y = 0
        index = 0
        for line, width in zip(lines, widths):
            x = -width / 2 if align == "center" else 0
            for word, key in line:
                img = self._token(word, key)
                pad = self._pad(key)
                if key:
                    ix, slot = x, f.getlength(word) + 2 * pad
                else:
                    ix, slot = x - pad, f.getlength(word)
                self.tokens.append((img, ix, y - pad * 0.6, index, key))
                x += slot + space
                index += 1
            y += self.line_h
        self.height = y
        self.width = max(widths)

    def _pad(self, key):
        return self.font.size * 0.16 if key else self.font.size * 0.06

    @staticmethod
    def _line_width(line, f, space):
        return sum(f.getlength(w) + (2 * f.size * 0.16 if k else 0) for w, k in line) + space * (len(line) - 1)

    def _token(self, word, key):
        f = self.font
        pad = self._pad(key)
        w = int(f.getlength(word) + 2 * pad) + 2
        h = int(self.ascent + self.descent + 2 * pad * 0.6) + 2
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        if key:
            d.rounded_rectangle((0, h * 0.04, w - 1, h - 1 - h * 0.02), radius=int(self.size * 0.24), fill=CORAL + (255,))
            d.text((w / 2, pad * 0.6 + self.ascent), word, font=f, fill=(255, 255, 255, 255), anchor="ms")
        else:
            d.text((pad, pad * 0.6 + self.ascent), word, font=f, fill=self.color + (255,), anchor="ls")
        return img

    def draw(self, canvas, cx, top, t, duration, exit=True):
        """`t` seconds since the caption started; it lifts away in its last 0.2 s."""
        out = clamp((t - (duration - 0.2)) / 0.2) if exit else 0.0
        lift = ease_in_cubic(out) * self.size * 0.5
        for img, x, y, index, key in self.tokens:
            p = clamp((t - index * self.stagger) / 0.32)
            if p <= 0:
                continue
            scale = 0.55 + 0.45 * ease_out_back(p, 2.2)
            alpha = clamp(p * 2.2) * (1 - out)
            if alpha <= 0.01:
                continue
            tile = img
            if abs(scale - 1) > 0.005:
                tile = img.resize((max(1, int(img.width * scale)), max(1, int(img.height * scale))), Image.BILINEAR)
            if alpha < 0.999:
                a = tile.getchannel("A").point(lambda v, a=alpha: int(v * a))
                tile = tile.copy()
                tile.putalpha(a)
            px = cx + x + img.width / 2 - tile.width / 2
            py = top + y + img.height / 2 - tile.height / 2 - lift + (1 - ease_out_cubic(p)) * self.size * 0.25
            canvas.paste(tile, (int(px), int(py)), tile)


def text_image(lang, text, size, weight="bold", color=INK):
    f = font(lang, weight, size)
    ascent, descent = f.getmetrics()
    w = int(f.getlength(text)) + 4
    img = Image.new("RGBA", (w, ascent + descent + 4), (0, 0, 0, 0))
    ImageDraw.Draw(img).text((2, 2 + ascent), text, font=f, fill=color + (255,), anchor="ls")
    return img


def faded(img, alpha):
    if alpha >= 0.999:
        return img
    out = img.copy()
    out.putalpha(img.getchannel("A").point(lambda v: int(v * alpha)))
    return out


def scaled(img, k):
    if abs(k - 1) < 0.004:
        return img
    return img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.BILINEAR)


def paste_center(canvas, img, cx, cy, alpha=1.0, scale=1.0):
    if alpha <= 0.01 or scale <= 0.01:
        return
    tile = faded(scaled(img, scale), alpha)
    canvas.paste(tile, (round(cx - tile.width / 2), round(cy - tile.height / 2)), tile)


# Background --------------------------------------------------------------------------

class Background:
    """The brand's warm cream, with soft coral and peach light drifting slowly."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        g = np.linspace(0, 1, h)[:, None]
        top, bottom = np.array(CREAM_TOP, float), np.array(CREAM_BOTTOM, float)
        base = (top * (1 - g) + bottom * g)[:, None, :].repeat(w, axis=1)
        self.base = Image.fromarray(base.astype(np.uint8), "RGB")
        r = int(min(w, h) * 0.55)
        self.blobs = []
        for color, alpha, cx, cy, ax, ay, speed, phase in (
            ((255, 170, 140), 120, 0.15, 0.18, 0.08, 0.05, 0.11, 0.0),
            ((255, 205, 170), 120, 0.88, 0.55, 0.07, 0.08, 0.08, 1.7),
            ((250, 140, 120), 70, 0.35, 0.92, 0.10, 0.04, 0.09, 3.1),
        ):
            size = r * 2
            img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
            ImageDraw.Draw(img).ellipse((size * 0.2, size * 0.2, size * 0.8, size * 0.8), fill=color + (alpha,))
            img = img.filter(ImageFilter.GaussianBlur(size * 0.12))
            self.blobs.append((img, cx, cy, ax, ay, speed, phase))

    def frame(self, t):
        canvas = self.base.copy()
        for img, cx, cy, ax, ay, speed, phase in self.blobs:
            x = (cx + ax * np.sin(t * speed * 2 * np.pi + phase)) * self.w - img.width / 2
            y = (cy + ay * np.cos(t * speed * 2 * np.pi * 0.8 + phase)) * self.h - img.height / 2
            canvas.paste(img, (int(x), int(y)), img)
        return canvas


# Devices -----------------------------------------------------------------------------

def _rounded_mask(size, radius, scale=1):
    w, h = size
    mask = Image.new("L", (w * scale, h * scale), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w * scale - 1, h * scale - 1), radius * scale, fill=255)
    return mask.resize((w, h), Image.LANCZOS) if scale > 1 else mask


def _metal(size, radius, dark=False):
    """A brushed titanium rim: light along the top-left edge, darker toward the bottom."""
    w, h = size
    yy, xx = np.mgrid[0:h, 0:w]
    t = (xx / w * 0.35 + yy / h * 0.65)
    if dark:
        c0, c1 = np.array([92, 92, 98.0]), np.array([38, 38, 42.0])
    else:
        c0, c1 = np.array([222, 218, 212.0]), np.array([150, 146, 140.0])
    rgb = c0 * (1 - t[..., None]) + c1 * t[..., None]
    img = Image.fromarray(rgb.astype(np.uint8), "RGB").convert("RGBA")
    img.putalpha(_rounded_mask(size, radius, 2))
    return img


class Device:
    """A device drawn around a screen of `screen` pixels: `under` (shadow and body,
    the screen cut out), `over` (camera, glass sheen), and where the screen sits."""

    def __init__(self, kind, screen_w, screen_h):
        self.kind = kind
        sw, sh = screen_w, screen_h
        if kind == "iphone":
            bezel = round(sw * 0.045)
            rim = max(2, round(sw * 0.012))
            radius = round(sw * 0.15)
        elif kind == "ipad":
            bezel = round(sw * 0.045)
            rim = max(2, round(sw * 0.006))
            radius = round(sw * 0.045)
        else:  # mac: a MacBook's display and base
            bezel = round(sw * 0.018)
            rim = max(2, round(sw * 0.003))
            radius = round(sw * 0.022)
        body_w, body_h = sw + 2 * (bezel + rim), sh + 2 * (bezel + rim)
        if kind == "mac":
            body_h = sh + bezel + rim + round(bezel * 1.9) + rim
        base_h = round(sw * 0.045) if kind == "mac" else 0
        base_extra = round(sw * 0.07) if kind == "mac" else 0
        pad = round(max(body_w, body_h) * 0.09)
        W = body_w + 2 * pad + 2 * base_extra
        H = body_h + base_h + 2 * pad
        self.size = (W, H)
        bx, by = pad + base_extra, pad
        under = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        # Shadow: a wide soft one and a tight contact one.
        shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        sd = ImageDraw.Draw(shadow)
        off = round(body_h * 0.03)
        sd.rounded_rectangle((bx + body_w * 0.04, by + off, bx + body_w * 0.96, by + body_h + base_h + off), radius,
                             fill=(120, 45, 25, 95))
        under.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(body_h * 0.035)))
        tight = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(tight).rounded_rectangle((bx, by + off * 0.3, bx + body_w, by + body_h + base_h + off * 0.3), radius,
                                                fill=(60, 20, 10, 70))
        under.alpha_composite(tight.filter(ImageFilter.GaussianBlur(max(2, body_h * 0.008))))
        if kind == "mac":
            # The base: a thin aluminium slab, wider than the display, with its lip.
            base_w = body_w + 2 * base_extra
            base = Image.new("RGBA", (base_w, base_h), (0, 0, 0, 0))
            arr = np.zeros((base_h, base_w, 4), np.uint8)
            g = np.linspace(0, 1, base_h)[:, None]
            col = np.array([214, 214, 218.0]) * (1 - g) + np.array([150, 150, 156.0]) * g
            arr[..., :3] = col[:, None, :].repeat(base_w, axis=1).astype(np.uint8)
            arr[..., 3] = 255
            base = Image.fromarray(arr, "RGBA")
            m = Image.new("L", (base_w * 2, base_h * 2), 0)
            ImageDraw.Draw(m).rounded_rectangle((0, -base_h * 2, base_w * 2 - 1, base_h * 2 - 1), base_h * 1.6, fill=255)
            base.putalpha(m.resize((base_w, base_h), Image.LANCZOS))
            lip = ImageDraw.Draw(base)
            lw = base_w * 0.14
            lip.rounded_rectangle((base_w / 2 - lw / 2, -base_h * 0.5, base_w / 2 + lw / 2, base_h * 0.38), base_h * 0.3,
                                  fill=(178, 178, 184, 255))
            under.alpha_composite(base, (pad, by + body_h))
        # Rim and the black glass around the screen.
        if kind == "mac":
            frame = _metal((body_w, body_h), radius, dark=True)
            mask = Image.new("L", (body_w * 2, body_h * 2), 0)
            ImageDraw.Draw(mask).rounded_rectangle((0, 0, body_w * 2 - 1, body_h * 2 + radius * 4), radius * 2, fill=255)
            frame.putalpha(mask.resize((body_w, body_h), Image.LANCZOS))
        else:
            frame = _metal((body_w, body_h), radius, dark=kind == "ipad")
        under.alpha_composite(frame, (bx, by))
        glass = Image.new("RGBA", (body_w - 2 * rim, body_h - 2 * rim), (10, 10, 12, 255))
        gm = Image.new("L", glass.size, 0)
        g_h = glass.size[1] + (radius * 2 if kind == "mac" else 0)
        gmd = Image.new("L", (glass.size[0] * 2, g_h * 2), 0)
        ImageDraw.Draw(gmd).rounded_rectangle((0, 0, glass.size[0] * 2 - 1, g_h * 2 - 1), max(1, radius - rim) * 2, fill=255)
        gm = gmd.resize((glass.size[0], g_h), Image.LANCZOS).crop((0, 0, glass.size[0], glass.size[1]))
        glass.putalpha(gm)
        under.alpha_composite(glass, (bx + rim, by + rim))
        if kind == "iphone":
            # Buttons on the rim's sides.
            d = ImageDraw.Draw(under)
            bw = max(3, round(rim * 1.6))
            for top, length in ((0.17, 0.045), (0.25, 0.075), (0.345, 0.075)):
                d.rounded_rectangle((bx - bw + 1, by + body_h * top, bx + 2, by + body_h * (top + length)), bw, fill=(170, 166, 160, 255))
            d.rounded_rectangle((bx + body_w - 2, by + body_h * 0.27, bx + body_w + bw - 1, by + body_h * 0.39), bw, fill=(170, 166, 160, 255))
        self.screen = (bx + rim + bezel, by + rim + bezel, sw, sh)
        screen_radius = {"iphone": max(1, radius - rim - bezel // 2), "ipad": max(1, radius - rim - bezel // 2), "mac": round(sw * 0.008)}[kind]
        self.screen_mask = _rounded_mask((sw, sh), screen_radius, 2)
        if kind == "mac":
            # Square bottom corners on a MacBook's display.
            m = self.screen_mask.copy()
            ImageDraw.Draw(m).rectangle((0, sh - screen_radius * 2, sw, sh), fill=255)
            self.screen_mask = m
        # Cut the screen out of `under`.
        cut = Image.new("L", (W, H), 0)
        cut.paste(self.screen_mask, self.screen[:2])
        a = np.array(under.getchannel("A"), np.int16) - np.array(cut, np.int16)
        under.putalpha(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "L"))
        self.under = under
        over = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        od = ImageDraw.Draw(over)
        sx, sy = self.screen[:2]
        if kind == "iphone":
            iw, ih = sw * 0.30, sw * 0.088
            od.rounded_rectangle((sx + sw / 2 - iw / 2, sy + sw * 0.03, sx + sw / 2 + iw / 2, sy + sw * 0.03 + ih), ih / 2, fill=(0, 0, 0, 255))
        elif kind == "mac":
            nw, nh = sw * 0.085, sh * 0.032
            od.rounded_rectangle((sx + sw / 2 - nw / 2, sy - 2, sx + sw / 2 + nw / 2, sy + nh), nh * 0.45, fill=(10, 10, 12, 255))
        # A faint sheen across the glass.
        sheen = Image.new("L", (sw, sh), 0)
        ImageDraw.Draw(sheen).polygon([(sw * 0.55, 0), (sw, 0), (sw, sh * 0.42), (sw * 0.15, sh)], fill=14)
        sheen = Image.fromarray((np.array(sheen) * (np.array(self.screen_mask) / 255)).astype(np.uint8), "L")
        white = Image.new("RGBA", (sw, sh), (255, 255, 255, 0))
        white.putalpha(sheen)
        over.alpha_composite(white, (sx, sy))
        self.over = over

    def compose(self, screen_rgb):
        img = self.under.copy()
        img.paste(screen_rgb, self.screen[:2], self.screen_mask)
        img.alpha_composite(self.over)
        return img


@lru_cache(maxsize=32)
def device(kind, sw, sh):
    return Device(kind, sw, sh)


# Status bar --------------------------------------------------------------------------

@lru_cache(maxsize=16)
def status_overlay(w, dark_text):
    """A clean iPhone status bar (9:41, full signal, Wi-Fi, full battery) for a screen
    `w` wide, as the recordings' own; RGBA, transparent except the marks."""
    k = 3
    s = w / 886
    W, H = w * k, round(130 * s) * k
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = (0, 0, 0, 255) if dark_text else (255, 255, 255, 255)
    f = ImageFont.truetype(INTER + "Inter-SemiBold.otf", round(36 * s * k))
    d.text((round(140 * s * k), round(73 * s * k)), "9:41", font=f, fill=c, anchor="mm")
    # Signal: four bars.
    x0, base = 658 * s * k, 86 * s * k
    for i in range(4):
        bh = (11 + i * 6) * s * k
        d.rounded_rectangle((x0 + i * 10 * s * k, base - bh, x0 + i * 10 * s * k + 7 * s * k, base), 2 * s * k, fill=c)
    # Wi-Fi: three arcs and a dot.
    cx, cy = 728 * s * k, 90 * s * k
    for r, wdt in ((30, 6.5), (20, 6.5)):
        rr = r * s * k
        d.arc((cx - rr, cy - rr, cx + rr, cy + rr), 225, 315, fill=c, width=round(wdt * s * k))
    rr = 7 * s * k
    d.pieslice((cx - rr * 1.4, cy - rr * 1.4 - 2 * s * k, cx + rr * 1.4, cy + rr * 1.4 - 2 * s * k), 225, 315, fill=c)
    # Battery, full.
    bx, by, bw, bh = 768 * s * k, 60 * s * k, 50 * s * k, 25 * s * k
    d.rounded_rectangle((bx, by, bx + bw, by + bh), 7 * s * k, outline=c[:3] + (110,), width=round(2.4 * s * k))
    d.rounded_rectangle((bx + 4 * s * k, by + 4 * s * k, bx + bw - 4 * s * k, by + bh - 4 * s * k), 4 * s * k, fill=c)
    d.rounded_rectangle((bx + bw + 3 * s * k, by + 8 * s * k, bx + bw + 7 * s * k, by + bh - 8 * s * k), 2 * s * k, fill=c[:3] + (110,))
    return img.resize((w, round(130 * s)), Image.LANCZOS)


def clean_status_bar(frame):
    """Replaces the recording's time, bell, battery and recording dot with a clean
    status bar: each mark's box is filled row by row from the colours either side of
    it, then the clean marks are drawn in the same ink."""
    h, w, _ = frame.shape
    s = w / 886
    out = frame.copy()
    boxes = [(48, 34, 230, 112), (636, 38, 842, 108), (236, 24, 640, 120)]
    lum_samples = []
    for x0, y0, x1, y1 in boxes:
        x0, y0, x1, y1 = int(x0 * s), int(y0 * s), int(x1 * s), int(y1 * s)
        left = out[y0:y1, max(0, x0 - 6):x0].astype(np.float32).mean(axis=1)
        right = out[y0:y1, x1:min(w, x1 + 6)].astype(np.float32).mean(axis=1)
        t = np.linspace(0, 1, x1 - x0)[None, :, None]
        out[y0:y1, x0:x1] = (left[:, None, :] * (1 - t) + right[:, None, :] * t).astype(np.uint8)
        lum_samples.append(np.concatenate([left, right]).mean(axis=0))
    bg = np.mean(lum_samples, axis=0)
    lum = 0.2126 * bg[0] + 0.7152 * bg[1] + 0.0722 * bg[2]
    overlay = status_overlay(w, lum > 140)
    img = Image.fromarray(out, "RGB")
    img.paste(overlay, (0, 0), overlay)
    return img


# Footage -----------------------------------------------------------------------------

def probe_size(path):
    if path.lower().endswith((".png", ".jpg")):
        return Image.open(path).size
    out = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height",
                          "-of", "csv=p=0:s=x", path], capture_output=True, text=True).stdout.strip()
    return tuple(int(v) for v in out.split("x")[:2])


class Footage:
    """A cut of a recording (or a still) as frames at `size`, `FPS` a second, sped up
    by `speed`; past its end it holds the last frame."""

    def __init__(self, source, start, end, speed, size, crop=None, status_bar=False, hold=False):
        self.path = os.path.join(ROOT, source)
        self.size = size
        self.status_bar = status_bar
        image = source.lower().endswith((".png", ".jpg"))
        self.still = image or hold
        self.frames = round((end - start) / speed * FPS)
        w, h = size
        src_w, src_h = probe_size(self.path)
        if crop is None:
            crop = (0, 0, src_w, src_h)
        self.crop = crop
        if self.still:
            if image:
                img = Image.open(self.path).convert("RGB")
            else:
                raw = subprocess.run(["ffmpeg", "-v", "error", "-ss", f"{start:.3f}", "-i", self.path, "-frames:v", "1",
                                      "-f", "image2pipe", "-vcodec", "png", "-"], capture_output=True, check=True).stdout

                img = Image.open(io.BytesIO(raw)).convert("RGB")
            img = img.crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3]))
            img = img.resize(size, Image.LANCZOS)
            if status_bar:
                img = clean_status_bar(np.array(img))
            self.last = img
            self.proc = None
            return
        x, y, cw, ch = crop
        vf = (f"crop={cw}:{ch}:{x}:{y},setpts=(PTS-STARTPTS)/{speed},fps={FPS},"
              f"scale={w}:{h}:flags=lanczos,format=rgb24")
        self.proc = subprocess.Popen(
            ["ffmpeg", "-v", "error", "-ss", f"{start:.3f}", "-t", f"{end - start + 0.5:.3f}", "-i", self.path,
             "-vf", vf, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, bufsize=w * h * 3 * 4)
        self.index = -1
        self.last = None

    def frame(self, i):
        if self.still:
            return self.last
        n = self.size[0] * self.size[1] * 3
        while self.index < i and self.proc is not None:
            buf = self.proc.stdout.read(n)
            if len(buf) < n:
                self.close()
                break
            self.index += 1
            if self.index == i or self.last is None:
                arr = np.frombuffer(buf, np.uint8).reshape(self.size[1], self.size[0], 3)
                self.last = clean_status_bar(arr) if self.status_bar else Image.fromarray(arr, "RGB")
            elif self.index < i:
                continue
        return self.last

    def close(self):
        if self.proc is not None:
            self.proc.stdout.close()
            self.proc.wait()
            self.proc = None


class Clip:
    def __init__(self, source, start, end, speed=1.0, status_bar=None, taps=(), still=False, blur=()):
        self.source, self.start, self.end, self.speed = source, start, end, speed
        self.still = still or source.lower().endswith((".png", ".jpg"))
        # The iPhone's own recordings and screenshots carry its status bar.
        self.status_bar = status_bar if status_bar is not None else source.startswith("iPhone/")
        self.taps = taps     # (source time, x, y), x and y as fractions of the screen
        # People's names and photos (a share sheet's suggested contacts) stay private:
        # (from, to, x0, y0, x1, y1), in source time and fractions of the screen.
        self.blur = blur

    @property
    def length(self):
        return (self.end - self.start) / self.speed



# Pieces drawn over the screen ----------------------------------------------------------

def app_icon(size, shadow=True):
    image = Image.open(ICON).convert("RGBA").resize((size, size), Image.LANCZOS)
    image.putalpha(_rounded_mask((size, size), round(size * 0.225), 2))
    if not shadow:
        return image
    pad = round(size * 0.25)
    out = Image.new("RGBA", (size + 2 * pad, size + 2 * pad), (0, 0, 0, 0))
    sh = Image.new("RGBA", out.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((pad, pad + size * 0.06, pad + size, pad + size * 1.06), round(size * 0.225),
                                         fill=(150, 50, 30, 110))
    out.alpha_composite(sh.filter(ImageFilter.GaussianBlur(size * 0.08)))
    out.alpha_composite(image, (pad, pad))
    return out


def banner(lang, width, title, body, when):
    """An iOS notification banner from Laterwise, `width` wide."""
    k = 2
    W = width * k
    pad = round(W * 0.035)
    icon = round(W * 0.105)
    tf = font(lang, "semibold", round(W * 0.040))
    bf = font(lang, "regular", round(W * 0.037))
    nf = font(lang, "regular", round(W * 0.032))
    text_w = W - icon - 3 * pad
    # The body wraps to two lines at most.
    words = list(body) if lang in CJK_INDEX else body.split(" ")
    lines, line = [], ""
    for wd in words:
        trial = (line + ("" if lang in CJK_INDEX or not line else " ") + wd)
        if bf.getlength(trial) > text_w and line:
            lines.append(line)
            line = wd
        else:
            line = trial
    lines.append(line)
    lines = lines[:2]
    th = tf.size * 1.3 + bf.size * 1.28 * len(lines)
    H = round(max(icon, th) + 2 * pad)
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((0, 0, W - 1, H - 1), round(H * 0.32 if H < W * 0.25 else W * 0.07), fill=(250, 248, 247, 238))
    ic = app_icon(icon, shadow=False)
    img.alpha_composite(ic, (pad, (H - icon) // 2))
    x = pad * 2 + icon
    y = pad + (H - 2 * pad - th) / 2
    d.text((x, y + tf.size), title, font=tf, fill=(20, 20, 22, 255), anchor="ls")
    d.text((W - pad, y + tf.size), when, font=nf, fill=(120, 120, 126, 255), anchor="rs")
    y += tf.size * 1.3
    for ln in lines:
        d.text((x, y + bf.size), ln, font=bf, fill=(30, 30, 34, 255), anchor="ls")
        y += bf.size * 1.28
    img = img.resize((width, round(H / k)), Image.LANCZOS)
    shadow = Image.new("RGBA", (img.width + 60, img.height + 60), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((30, 36, 30 + img.width, 36 + img.height), round(img.height * 0.3), fill=(0, 0, 0, 60))
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))
    shadow.alpha_composite(img, (30, 30))
    return shadow


def sticker(lang, text, size, color=CORAL, fg=(255, 255, 255), angle=-6):
    f = font(lang, "black", size)
    ascent, descent = f.getmetrics()
    padx, pady = size * 0.42, size * 0.24
    w = int(f.getlength(text) + 2 * padx)
    h = int(ascent + descent * 0.4 + 2 * pady)
    img = Image.new("RGBA", (w + 40, h + 40), (0, 0, 0, 0))
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((20, 26, 20 + w, 26 + h), h * 0.32, fill=(120, 30, 15, 90))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(8)))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((20, 20, 20 + w, 20 + h), h * 0.32, fill=color + (255,), outline=(255, 255, 255, 255), width=max(3, size // 14))
    d.text((20 + w / 2, 20 + pady + ascent), text, font=f, fill=fg + (255,), anchor="ms")
    return img.rotate(angle, resample=Image.BICUBIC, expand=True) if angle else img


def draw_ripple(img, x, y, p, radius):
    """A tap: a ring that grows and fades, over a soft dot; `p` 0..1."""
    if p <= 0 or p >= 1:
        return
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    r = radius * (0.35 + 0.9 * ease_out_cubic(p))
    a = int(200 * (1 - p))
    d.ellipse((x - r, y - r, x + r, y + r), outline=(255, 255, 255, a), width=max(3, int(radius * 0.14)))
    d.ellipse((x - r * 0.94, y - r * 0.94, x + r * 0.94, y + r * 0.94), outline=CORAL + (int(a * 0.9),), width=max(2, int(radius * 0.08)))
    rd = radius * 0.42 * (1 - 0.4 * p)
    d.ellipse((x - rd, y - rd, x + rd, y + rd), fill=(255, 255, 255, int(150 * (1 - p))))
    img.alpha_composite(layer)


def badge(lang, height):
    """The official "Download on the App Store" badge, in the language's version where
    one is provided in BADGES (badge_<lang>.png), else the English one."""
    for name in (f"badge_{lang}.png", "badge_en.png"):
        path = os.path.join(BADGES, name)
        if os.path.exists(path):
            img = Image.open(path).convert("RGBA")
            return img.resize((round(img.width * height / img.height), height), Image.LANCZOS)
    raise FileNotFoundError(f"No App Store badge in {BADGES}")


def card(image, width, radius_ratio=0.06, border=True):
    """A saved thing as a card: rounded, white-edged, with its shadow."""
    img = image.convert("RGB")
    img = img.resize((width, round(img.height * width / img.width)), Image.LANCZOS)
    w, h = img.size
    pad = round(w * 0.12)
    out = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
    sh = Image.new("RGBA", out.size, (0, 0, 0, 0))
    r = round(w * radius_ratio)
    ImageDraw.Draw(sh).rounded_rectangle((pad, pad + w * 0.03, pad + w, pad + h + w * 0.03), r, fill=(110, 40, 20, 90))
    out.alpha_composite(sh.filter(ImageFilter.GaussianBlur(w * 0.04)))
    if border:
        bw = max(3, round(w * 0.018))
        ImageDraw.Draw(out).rounded_rectangle((pad - bw, pad - bw, pad + w + bw, pad + h + bw), r + bw, fill=(255, 255, 255, 255))
    out.paste(img, (pad, pad), _rounded_mask((w, h), r, 2))
    return out
