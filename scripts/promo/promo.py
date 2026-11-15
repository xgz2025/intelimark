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
# The promotional videos for TikTok, Douyin, YouTube Shorts and YouTube, in English,
# Simplified Chinese and Japanese. Three films per language:
#   hero    9:16, ~30 s: the problem (everything saved, nothing used) in the first three
#           seconds, then the four moments Laterwise brings a save back, then the CTA.
#   money   9:16, ~17 s: the price comparison alone, the most shareable story.
#   youtube 16:9 4K, ~40 s: the hero story on iPhone and Mac.
# Frames are drawn here (PIL) at 60 fps and piped to ffmpeg; `audio.py` writes the
# music and the sound effects from the cues each film records. Usage:
#   promo.py [film_lang ...]   e.g. promo.py hero_en money_zh   (default: all)
import hashlib
import json
import os
import subprocess
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from kit import (FPS, CORAL, INK, GREY, Caption, Clip, Footage, clamp, ease_in_cubic, ease_in_out_cubic, ease_out_back,
                 ease_out_cubic, lerp, paste_center)
import copy_text as T

OUT = os.environ.get("OUTPUT_DIR", os.path.join(kit.HERE, "out"))
WORK = os.path.join(OUT, "work")


# Timeline ----------------------------------------------------------------------------

class Film:
    def __init__(self, name, lang, w, h):
        self.name, self.lang, self.W, self.H = name, lang, w, h
        self.items = []    # (start, end, z, draw(canvas, t_local, duration))
        self.cues = []     # (time, kind, gain)
        self.marks = {}    # music sections: "drop", "outro", "end"
        self.vertical = h > w

    def add(self, start, end, draw, z=0):
        self.items.append((start, end, z, draw))

    def cue(self, t, kind, gain=1.0):
        self.cues.append((round(t, 3), kind, gain))

    def caption(self, start, end, text, cx, top, size, max_w, plate=None, cue=True, weight="black"):
        plate = self.vertical if plate is None else plate
        cap = Caption(self.lang, text, max_w, size, weight=weight)
        def draw(canvas, t, d):
            if plate:
                p = ease_out_cubic(t / 0.25) * (1 - clamp((t - (d - 0.2)) / 0.2))
                if p > 0.01:
                    pad_x, pad_y = cap.size * 0.55, cap.size * 0.38
                    w, h = cap.width + 2 * pad_x, cap.height + 2 * pad_y
                    layer = Image.new("RGBA", (int(w) + 80, int(h) + 80), (0, 0, 0, 0))
                    sh = Image.new("RGBA", layer.size, (0, 0, 0, 0))
                    ImageDraw.Draw(sh).rounded_rectangle((40, 50, 40 + w, 50 + h), cap.size * 0.45, fill=(120, 40, 20, 80))
                    layer.alpha_composite(sh.filter(ImageFilter.GaussianBlur(18)))
                    ImageDraw.Draw(layer).rounded_rectangle((40, 40, 40 + w, 40 + h), cap.size * 0.45, fill=(255, 255, 255, 245))
                    paste_center(canvas, layer, cx, top - pad_y + h / 2, alpha=p, scale=0.92 + 0.08 * ease_out_back(t / 0.3))
            cap.draw(canvas, cx, top, t, d)
        self.add(start, end, draw, z=50)
        if cue:
            self.cue(start, "pop", 0.8)
        return cap

    def duration(self):
        return max(end for _, end, _, _ in self.items)


# Devices on screen -------------------------------------------------------------------

class Shot:
    """A device holding one or more clips, the camera moving over it.

    cams: (t, fx, fy, zoom) keyframes; the screen point (fx, fy) is held at the
    layout's anchor, at `zoom` times the layout's size. Overlays: banners on the screen,
    stickers and cards beside it, outlined rows, taps.
    """

    def __init__(self, film, kind, start, clips, cams=((0, 0.5, 0.5, 1.0),), anchor=None, screen_w=None,
                 enter="up", exit="down", banners=(), stickers=(), boxes=(), cards=(), max_zoom=None, whoosh=True):
        self.film, self.kind, self.start = film, kind, start
        self.clips = clips
        self.cams = sorted(cams)
        L = layout(film, kind)
        self.anchor = anchor or L["anchor"]
        base_w = screen_w or L["screen_w"]
        src_w, src_h = kit.probe_size(os.path.join(kit.ROOT, clips[0].source))
        aspect = src_h / src_w
        zmax = max_zoom or max(z for _, _, _, z in self.cams)
        # Read at the largest size shown, no larger than the recording itself.
        read_w = min(round(base_w * zmax), src_w)
        self.read = (read_w // 2 * 2, round(read_w * aspect) // 2 * 2)
        self.k_base = base_w / self.read[0]
        self.device = kit.device(kind, *self.read)
        self.length = sum(c.length for c in clips)
        self.end = start + self.length
        self.enter, self.exit = enter, exit
        self.banners, self.stickers, self.boxes, self.cards = banners, stickers, boxes, cards
        self._footage = {}
        self._sticker_imgs = {}
        offset = 0.0
        self.offsets = []
        for c in clips:
            self.offsets.append(offset)
            for ts, x, y in c.taps:
                film.cue(start + offset + (ts - c.start) / c.speed, "tap", 0.9)
            offset += c.length
        if whoosh and enter != "none":
            film.cue(start - 0.12, "whoosh", 0.9)
        for b in banners:
            film.cue(start + b[0], "ding", 1.0)
        for s in stickers:
            film.cue(start + s[0], s[5] if len(s) > 5 else "coin", 1.0)
        for c in cards:
            film.cue(start + c[0], "pop", 1.0)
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

    def screen_at(self, t):
        """The screen's frame at shot time `t`, cross-fading 0.2 s between clips."""
        i = max(j for j, o in enumerate(self.offsets) if o <= t + 1e-9)
        local = t - self.offsets[i]
        frame = self.footage(i).frame(int(local * FPS))
        if i > 0 and local < 0.2:
            prev = self.footage(i - 1).frame(int(self.clips[i - 1].length * FPS) - 1)
            frame = Image.blend(prev, frame, ease_in_out_cubic(local / 0.2))
        if i > 0 and local > 0.3 and (i - 1) in self._footage:
            self._footage.pop(i - 1).close()
        return frame, i, local

    def draw(self, canvas, t, d):
        W, H = self.film.W, self.film.H
        screen, ci, local = self.screen_at(t)
        clip = self.clips[ci]
        src_t = clip.start + local * clip.speed
        for t0, t1, bx0, by0, bx1, by1 in clip.blur:
            if t0 <= src_t <= t1:
                sw, sh = screen.size
                box = (round(bx0 * sw), round(by0 * sh), round(bx1 * sw), round(by1 * sh))
                screen = screen.copy()
                screen.paste(screen.crop(box).filter(ImageFilter.GaussianBlur(sw * 0.03)), box[:2])
        overlays = [b for b in self.banners if b[0] <= t <= b[1]]
        taps = [(ts, x, y) for ts, x, y in clip.taps if 0 <= local - (ts - clip.start) / clip.speed < 0.5]
        if overlays or taps:
            screen = screen.convert("RGBA")
            sw, sh = screen.size
            for t_in, t_out, title, body, when in overlays:
                img = self._banner(title, body, when)
                p_in = ease_out_back((t - t_in) / 0.45, 1.2)
                p_out = ease_in_cubic((t - (t_out - 0.3)) / 0.3)
                y = lerp(-img.height, sh * 0.055, p_in) - p_out * (img.height + sh * 0.06)
                screen.alpha_composite(img, (round((sw - img.width) / 2), round(y)))
            for ts, x, y in taps:
                p = (local - (ts - clip.start) / clip.speed) / 0.5
                kit.draw_ripple(screen, x * sw, y * sh, p, sw * 0.075)
            screen = screen.convert("RGB")
        dev = self.device.compose(screen)
        fx, fy, zoom = self.cam(t)
        k = zoom * self.k_base
        sx, sy, SW, SH = self.device.screen
        ax, ay = self.anchor
        # Enter from below with a little overshoot; leave downward.
        dy = 0.0
        if self.enter == "up":
            dy += (1 - ease_out_cubic(t / 0.5)) * H * 0.75
        elif self.enter == "pop":
            k *= 0.9 + 0.1 * ease_out_back(t / 0.35)
        if self.exit == "down":
            dy += ease_in_cubic((t - (d - 0.32)) / 0.32) * H * 0.8
        img = kit.scaled(dev, k)
        x0 = ax - (sx + fx * SW) * k
        y0 = ay - (sy + fy * SH) * k + dy
        canvas.paste(img, (round(x0), round(y0)), img)
        to_canvas = lambda nx, ny: (x0 + (sx + nx * SW) * k, y0 + (sy + ny * SH) * k)
        for t_in, nx0, ny0, nx1, ny1 in self.boxes:
            if t >= t_in:
                p = ease_out_cubic((t - t_in) / 0.35)
                x_a, y_a = to_canvas(nx0, ny0)
                x_b, y_b = to_canvas(nx1, ny1)
                cx, cy = (x_a + x_b) / 2, (y_a + y_b) / 2
                hw, hh = (x_b - x_a) / 2 * (0.9 + 0.1 * p), (y_b - y_a) / 2 * (0.9 + 0.1 * p)
                layer = Image.new("RGBA", (round(hw * 2) + 40, round(hh * 2) + 40), (0, 0, 0, 0))
                ImageDraw.Draw(layer).rounded_rectangle((20, 20, 20 + hw * 2, 20 + hh * 2), min(hh, 28 * k / self.k_base),
                                                        outline=CORAL + (int(255 * p),), width=max(4, round(W * 0.0055)))
                canvas.paste(layer, (round(cx - layer.width / 2), round(cy - layer.height / 2)), layer)
        for s in self.stickers:
            t_in, text, nx, ny, size = s[:5]
            if t >= t_in:
                img = self._sticker(text, size)
                p = (t - t_in) / 0.4
                bob = np.sin((t - t_in) * 3.2) * size * 0.05
                x, y = to_canvas(nx, ny)
                paste_center(canvas, img, x, y + bob, alpha=clamp(p * 3), scale=0.3 + 0.7 * ease_out_back(p, 2.6))
        for t_in, image, nx, ny, width in self.cards:
            if t >= t_in:
                p = (t - t_in) / 0.45
                x, y = to_canvas(nx, ny)
                paste_center(canvas, image, x, y, alpha=clamp(p * 3), scale=0.6 + 0.4 * ease_out_back(p, 1.8))

    def _banner(self, title, body, when):
        key = (title, body, when)
        if key not in self._sticker_imgs:
            self._sticker_imgs[key] = kit.banner(self.film.lang, round(self.read[0] * 0.93), title, body, when)
        return self._sticker_imgs[key]

    def _sticker(self, text, size):
        key = (text, size)
        if key not in self._sticker_imgs:
            self._sticker_imgs[key] = kit.sticker(self.film.lang, text, size)
        return self._sticker_imgs[key]


def layout(film, kind):
    W, H = film.W, film.H
    if film.vertical:
        # TikTok, Douyin and Shorts cover the top bar, the right-hand buttons and the
        # bottom fifth: the focal point stays left of centre and above the fifth.
        return {"iphone": {"anchor": (W * 0.468, H * 0.585), "screen_w": W * 0.575},
                "ipad": {"anchor": (W * 0.468, H * 0.56), "screen_w": W * 0.80},
                "mac": {"anchor": (W * 0.468, H * 0.55), "screen_w": W * 0.86}}[kind]
    return {"iphone": {"anchor": (W * 0.715, H * 0.5), "screen_w": W * 0.205},
            "ipad": {"anchor": (W * 0.70, H * 0.5), "screen_w": W * 0.30},
            "mac": {"anchor": (W * 0.5, H * 0.575), "screen_w": W * 0.60}}[kind]


# Scenes -------------------------------------------------------------------------------

def hook(film, start, cards_src, line1, line2, suck_at):
    """Everything people save, piling up on screen while the two lines land; then it
    all pours into Laterwise's icon. Returns the time the icon lands."""
    W, H = film.W, film.H
    rng = np.random.default_rng(7)
    unit = min(W, H)
    cards = []
    n = len(cards_src)
    for i, src in enumerate(cards_src):
        img = load_card(src)
        width = round(unit * (0.30 if film.vertical else 0.22) * rng.uniform(0.85, 1.15))
        c = kit.card(img, width)
        angle = rng.uniform(-16, 16)
        rot = c.rotate(angle, resample=Image.BICUBIC, expand=True)
        # Land spread over the frame, filling it; fly in from outside.
        gx, gy = (i % 3 + rng.uniform(0.1, 0.9)) / 3, (i // 3 % 4 + rng.uniform(0.1, 0.9)) / 4
        if not film.vertical:
            gx, gy = (i % 5 + rng.uniform(0.1, 0.9)) / 5, (i // 5 % 2 + rng.uniform(0.15, 0.85)) / 2
        land = (gx * W, gy * H)
        side = rng.integers(4)
        far = [(-0.3 * W, land[1]), (1.3 * W, land[1]), (land[0], -0.3 * H), (land[0], 1.3 * H)][side]
        # Three already landed at the first frame, so it never opens on an empty screen.
        t_in = start - 0.5 + i * (suck_at - start - 0.6) / n
        cards.append((rot, land, far, t_in, rng.uniform(-1, 1)))
        if t_in > start:
            film.cue(t_in, "flick", 0.5)
    icon = kit.app_icon(round(unit * 0.26))
    land_t = suck_at + 0.5
    center = (W / 2, H * 0.47)

    def draw(canvas, t, d):
        T_ = start + t
        for rot, land, far, t_in, drift in cards:
            if T_ < t_in:
                continue
            p = ease_out_cubic((T_ - t_in) / 0.45)
            x, y = lerp(far[0], land[0], p), lerp(far[1], land[1], p)
            x += drift * (T_ - t_in) * unit * 0.01
            scale = 1.0
            if T_ > suck_at:
                q = ease_in_cubic((T_ - suck_at) / 0.5)
                x, y = lerp(x, center[0], q), lerp(y, center[1], q)
                scale = 1 - 0.92 * q
            paste_center(canvas, rot, x, y, scale=scale)
        if T_ >= land_t - 0.02:
            p = (T_ - land_t) / 0.5
            ring = Image.new("RGBA", (round(unit * 0.9),) * 2, (0, 0, 0, 0))
            q = clamp(p * 1.4)
            if q < 1:
                r = ring.width / 2 * (0.3 + 0.7 * ease_out_cubic(q))
                ImageDraw.Draw(ring).ellipse((ring.width / 2 - r, ring.width / 2 - r, ring.width / 2 + r, ring.width / 2 + r),
                                             outline=CORAL + (int(200 * (1 - q)),), width=round(unit * 0.012))
                paste_center(canvas, ring, *center)
            paste_center(canvas, icon, *center, scale=0.2 + 0.8 * ease_out_back(p, 2.0))
    film.add(start, land_t + 0.05, draw, z=5)
    # The two lines, on a white plate over the pile.
    size = round(unit * (0.105 if film.vertical else 0.075))
    cy = H * (0.30 if film.vertical else 0.36)
    cx = W * (0.468 if film.vertical else 0.5)
    max_w = W * (0.80 if film.vertical else 0.7)
    mid = start + (suck_at - start) * 0.45
    film.caption(start - 0.25, mid, line1, cx, cy, size, max_w, plate=True)
    film.caption(mid, suck_at + 0.15, line2, cx, cy, size, max_w, plate=True)
    film.cue(suck_at - 0.05, "suck", 1.0)
    film.cue(land_t, "impact", 1.0)
    return land_t


def reveal(film, start, end, name, tagline):
    """The icon settles, the name and the line under it."""
    W, H = film.W, film.H
    unit = min(W, H)
    icon = kit.app_icon(round(unit * 0.26))
    name_img = kit.text_image(film.lang, name, round(unit * (0.13 if film.vertical else 0.10)), "black")
    center = (W / 2, H * 0.47)

    def draw(canvas, t, d):
        out = ease_in_cubic((t - (d - 0.3)) / 0.3)
        p = ease_out_cubic(t / 0.5)
        iy = lerp(center[1], center[1] - unit * 0.17, p) - out * H * 0.1
        paste_center(canvas, icon, center[0], iy, alpha=1 - out)
        q = ease_out_back((t - 0.12) / 0.45, 1.4)
        if t > 0.12:
            paste_center(canvas, name_img, center[0], iy + icon.height * 0.42 + name_img.height * 0.55,
                         alpha=clamp((t - 0.12) * 4) * (1 - out), scale=0.7 + 0.3 * q)
    film.add(start, end, draw, z=20)
    size = round(unit * (0.072 if film.vertical else 0.052))
    film.caption(start + 0.45, end, tagline, W / 2, center[1] + unit * 0.19, size, W * 0.82, weight="bold")


def devices(film, start, end, shots, line1, line2):
    """iPhone, iPad and Mac together, sliding in one after another."""
    W, H = film.W, film.H
    unit = min(W, H)
    mac_src, ipad_src, iphone_src = shots
    def still(src, w, crop_top=0):
        img = Image.open(os.path.join(kit.ROOT, src)).convert("RGB")
        if crop_top:
            img = img.crop((0, crop_top, img.width, img.height))
        h = round(img.height * w / img.width)
        return img.resize((w, h), Image.LANCZOS)
    if film.vertical:
        mac_w, ipad_w, phone_w = round(W * 0.78), round(W * 0.34), round(W * 0.20)
        mac_c, ipad_c, phone_c = (W * 0.47, H * 0.50), (W * 0.27, H * 0.66), (W * 0.70, H * 0.66)
    else:
        mac_w, ipad_w, phone_w = round(W * 0.46), round(W * 0.20), round(W * 0.115)
        mac_c, ipad_c, phone_c = (W * 0.50, H * 0.53), (W * 0.24, H * 0.62), (W * 0.77, H * 0.62)
    mac_s = still(mac_src, mac_w, crop_top=66)
    mac = kit.device("mac", mac_s.width // 2 * 2, mac_s.height // 2 * 2).compose(mac_s.resize((mac_s.width // 2 * 2, mac_s.height // 2 * 2)))
    ipad_s = still(ipad_src, ipad_w)
    ipad = kit.device("ipad", ipad_s.width // 2 * 2, ipad_s.height // 2 * 2).compose(ipad_s.resize((ipad_s.width // 2 * 2, ipad_s.height // 2 * 2)))
    ph_s = kit.clean_status_bar(np.array(still(iphone_src, phone_w * 2))).resize((phone_w // 2 * 2, round(phone_w * 2.174) // 2 * 2), Image.LANCZOS)
    phone = kit.device("iphone", *ph_s.size).compose(ph_s)
    items = [(mac, mac_c, 0.0), (ipad, ipad_c, 0.18), (phone, phone_c, 0.32)]
    for _, _, delay in items:
        film.cue(start + delay, "whoosh", 0.6)

    def draw(canvas, t, d):
        out = ease_in_cubic((t - (d - 0.3)) / 0.3)
        for img, (cx, cy), delay in items:
            p = ease_out_back((t - delay) / 0.55, 1.3)
            if t < delay:
                continue
            paste_center(canvas, img, cx, cy + (1 - p) * H * 0.35 + out * H * 0.9, scale=0.85 + 0.15 * p)
    film.add(start, end, draw, z=10)
    size = round(unit * (0.085 if film.vertical else 0.06))
    top = H * (0.115 if film.vertical else 0.07)
    cx = W * (0.468 if film.vertical else 0.5)
    film.caption(start + 0.1, end, line1 + "\n" + line2, cx, top, size, W * 0.82)


def cta(film, start, end, name, tagline, free):
    """The icon, the name, the line, the App Store badge: the last thing on screen."""
    W, H = film.W, film.H
    unit = min(W, H)
    icon = kit.app_icon(round(unit * 0.25))
    name_img = kit.text_image(film.lang, name, round(unit * 0.12), "black")
    tag_img = kit.text_image(film.lang, tagline, round(unit * 0.062), "bold", CORAL)
    badge = kit.badge(film.lang, round(unit * (0.13 if film.vertical else 0.11)))
    free_img = kit.text_image(film.lang, free, round(unit * 0.045), "semibold", GREY)
    plat = kit.text_image(film.lang, "iPhone · iPad · Mac", round(unit * 0.045), "semibold", GREY)
    cx = W * (0.468 if film.vertical else 0.5)
    top = H * (0.20 if film.vertical else 0.13)
    film.cue(start, "hit", 1.0)
    film.cue(start + 0.75, "pop", 0.8)

    def draw(canvas, t, d):
        y = top
        parts = [(icon, 0.0, 0.0), (name_img, 0.12, unit * 0.01), (tag_img, 0.24, unit * 0.025),
                 (badge, 0.42, unit * 0.075), (free_img, 0.55, unit * 0.04), (plat, 0.62, unit * 0.01)]
        for img, delay, gap in parts:
            y += gap
            p = (t - delay) / 0.45
            if p > 0:
                scale = 0.6 + 0.4 * ease_out_back(p, 2.0)
                if img is badge and t > 1.2:
                    scale *= 1 + 0.035 * np.sin((t - 1.2) * 5.5)
                paste_center(canvas, img, cx, y + img.height / 2 + (1 - ease_out_cubic(p)) * unit * 0.05,
                             alpha=clamp(p * 3), scale=scale)
            y += img.height
    film.add(start, end, draw, z=30)
    film.marks["outro"] = start


def load_card(src):
    """A saved thing for the opening pile: a screenshot, or a recording's frame
    ("recording.mov@12.5"), cropped to a screenshot's shape."""
    path, _, at = src.partition("@")
    full = os.path.join(kit.ROOT, path)
    if at:
        out = os.path.join(WORK, "card_" + hashlib.sha1(src.encode()).hexdigest()[:12] + ".png")
        if not os.path.exists(out):
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", at, "-i", full, "-frames:v", "1", out], check=True)
        img = Image.open(out).convert("RGB")
    else:
        img = Image.open(full).convert("RGB")
    w, h = img.size
    if w > h:          # a Mac's or a Duo's screen: its middle, as a phone's
        img = img.crop((round(w * 0.3), 0, round(w * 0.3 + h * 0.62), h))
    else:
        img = img.crop((0, round(h * 0.06), w, round(h * 0.06) + min(h, round(w * 1.55))))
    return img


def price_card(film, width):
    """The Auto Price Watch rows of a product's page (from the iPhone Duo's recording),
    as a floating card."""
    src = "iPhone_Duo/English/online_shopping_add_and_compare_price.mp4@19.5"
    path, _, at = src.partition("@")
    out = os.path.join(WORK, "price_watch.png")
    if not os.path.exists(out):
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", at, "-i", os.path.join(kit.ROOT, path), "-frames:v", "1", out], check=True)
    img = Image.open(out).convert("RGB")
    w, h = img.size
    img = img.crop((round(w * 0.366), round(h * 0.402), round(w * 0.933), round(h * 0.700)))
    return kit.card(img, width, radius_ratio=0.04)


# Films --------------------------------------------------------------------------------

def vertical_text(film):
    W, H = film.W, film.H
    return dict(cx=W * 0.468, top=H * 0.105, size=round(W * 0.092), max_w=W * 0.80)


def hero(lang):
    f = Film(f"hero_{lang}", lang, 1080, 1920)
    c = T.COPY[lang]
    src = T.FOOTAGE[lang]
    v = vertical_text(f)
    land = hook(f, 0.0, src["cards"], c["hook1"], c["hook2"], 2.95)
    f.marks["drop"] = land
    reveal(f, land, land + 1.55, c["name"], c["tagline"])
    t = land + 1.55
    # 1. Shops.
    a, b = src["shop_save"], src["shop_compare"]
    s = Shot(f, "iphone", t, [a, b],
             cams=[(0, 0.5, 0.5, 1.0), (a.length, 0.5, 0.48, 1.06), (a.length + 0.4, 0.5, 0.56, 1.16), (a.length + b.length, 0.5, 0.57, 1.2)],
             stickers=[(a.length + 0.6,) + src["sticker"]], boxes=[(a.length + 0.45,) + src["lowest_box"]])
    f.caption(t + 0.1, t + a.length, c["shop_save"], **v)
    f.caption(t + a.length, s.end, c["shop_compare"], **v)
    t = s.end
    # 2. Highlights.
    a, b = src["hl_add"], src["hl_open"]
    s = Shot(f, "iphone", t, [a, b], cams=[(0, 0.5, 0.42, 1.0), (0.5, 0.5, src["hl_focus"], 1.32), (a.length, 0.5, src["hl_focus"], 1.34),
                                         (a.length + 0.3, 0.5, 0.5, 1.05), (a.length + b.length, 0.5, 0.5, 1.08)])
    f.caption(t + 0.1, t + a.length, c["hl_add"], **v)
    f.caption(t + a.length, s.end, c["hl_open"], **v)
    t = s.end
    # 3. Trips.
    a, b = src["trip_add"], src["trip_detail"]
    s = Shot(f, "iphone", t, [a, b], cams=[(0, 0.5, 0.45, 1.0), (a.length, 0.5, 0.45, 1.06), (a.length + 0.3, 0.5, 0.42, 1.12), (a.length + b.length, 0.5, 0.42, 1.15)],
             banners=[(a.length + 0.9, a.length + b.length - 0.05) + c["banner_trip"]])
    f.caption(t + 0.1, t + a.length, c["trip_add"], **v)
    f.caption(t + a.length, s.end, c["trip_remind"], **v)
    t = s.end
    # 4. Reading.
    a = src["read"]
    s = Shot(f, "iphone", t, [a], cams=[(0, 0.5, 0.45, 1.05), (a.length, 0.5, 0.45, 1.18)],
             banners=[(a.length - 1.5, a.length + 0.2) + c["banner_read"]])
    f.caption(t + 0.1, s.end, c["read"], **v)
    t = s.end
    devices(f, t, t + 2.4, src["trio"], c["devices1"], c["devices2"])
    t += 2.4
    cta(f, t, t + 3.0, c["name"], c["cta_tag"], c["cta_free"])
    f.marks["end"] = t + 3.0
    return f


def money(lang):
    f = Film(f"money_{lang}", lang, 1080, 1920)
    c = T.COPY[lang]
    src = T.FOOTAGE[lang]
    v = vertical_text(f)
    # The hook: the comparison itself, already on screen at the first frame.
    still = src["compare_still"]
    hook_len = 2.9
    s = Shot(f, "iphone", 0.0, [Clip(still.source, still.start, still.start + hook_len, 1.0, still=True)],
             cams=[(0, 0.5, 0.56, 1.42), (hook_len, 0.5, 0.54, 1.30)], enter="none", whoosh=False,
             stickers=[(1.25,) + src["sticker"]], boxes=[(1.15,) + src["lowest_box"]])
    f.caption(-0.3, 1.25, c["m_hook1"], **v)
    f.caption(1.25, hook_len, c["m_hook2"], **v)
    f.marks["drop"] = 1.25
    f.cue(0.0, "impact", 0.7)
    t = hook_len
    a = src["m_shop"]
    s = Shot(f, "iphone", t, [a], cams=[(0, 0.5, 0.5, 1.0), (a.length, 0.5, 0.46, 1.1)])
    f.caption(t + 0.1, s.end, c["m_share"], **v)
    t = s.end
    a = src["group"]
    s = Shot(f, "iphone", t, [a], cams=[(0, 0.5, 0.5, 1.0), (a.length * 0.6, 0.5, 0.5, 1.02), (a.length, 0.5, 0.52, 1.22)],
             boxes=[(a.length - 0.55,) + src["lowest_box"]])
    f.caption(t + 0.1, t + a.length * 0.55, c["m_group"], **v)
    f.caption(t + a.length * 0.55, s.end, c["m_cheap"], **v)
    t = s.end
    a = src["watch"]
    if lang in ("zh", "ja"):
        # Their own recordings: no card from the English one's dollar prices.
        s = Shot(f, "iphone", t, [a], cams=[(0, 0.5, 0.42, 1.05), (a.length, 0.5, 0.40, 1.2)])
    else:
        card = price_card(f, round(f.W * 0.70))
        s = Shot(f, "iphone", t, [a], cams=[(0, 0.5, 0.52, 1.1), (a.length, 0.5, 0.5, 1.0)], cards=[(0.35, card, 0.5, 0.62, 0)])
    f.caption(t + 0.1, s.end, c["m_watch"], **v)
    t = s.end
    cta(f, t, t + 3.2, c["name"], c["cta_tag"], c["cta_free"])
    f.marks["end"] = t + 3.2
    return f


def youtube(lang):
    f = Film(f"youtube_{lang}", lang, 3840, 2160)
    c = T.COPY[lang]
    src = T.FOOTAGE[lang]
    W, H = f.W, f.H
    side = dict(cx=W * 0.30, top=H * 0.40, size=round(H * 0.075), max_w=W * 0.40)
    top = dict(cx=W * 0.5, top=H * 0.06, size=round(H * 0.068), max_w=W * 0.86, plate=True)
    land = hook(f, 0.0, src["cards"], c["hook1"], c["hook2"], 3.2)
    f.marks["drop"] = land
    reveal(f, land, land + 1.7, c["name"], c["tagline"])
    t = land + 1.7
    # Mac: shops, then the comparison.
    a, b = src["mac_shop"], src["mac_compare"]
    s = Shot(f, "mac", t, [a, b], cams=[(0, 0.5, 0.5, 1.0), (a.length, 0.5, 0.5, 1.0), (a.length + 0.4, *src["mac_compare_focus"]),
                                      (a.length + b.length, *src["mac_compare_focus"])])
    f.caption(t + 0.1, t + a.length, c["shop_save"], **top)
    f.caption(t + a.length, s.end, c["mac_compare"], **top)
    t = s.end
    # Mac: highlights.
    a, b = src["mac_hl_add"], src["mac_hl_open"]
    s = Shot(f, "mac", t, [a, b], cams=[(0, 0.5, 0.5, 1.0), (0.4, *src["mac_hl_focus"]), (a.length, *src["mac_hl_focus"]),
                                      (a.length + 0.3, 0.5, 0.5, 1.0), (a.length + b.length, 0.5, 0.5, 1.0)])
    f.caption(t + 0.1, t + a.length, c["hl_add"], **top)
    f.caption(t + a.length, s.end, c["hl_open"], **top)
    t = s.end
    # iPhone: trips, with the reminder.
    a, b = src["trip_add"], src["trip_detail"]
    s = Shot(f, "iphone", t, [a, b], cams=[(0, 0.5, 0.5, 1.0), (a.length + b.length, 0.5, 0.5, 1.04)],
             banners=[(a.length + 0.9, a.length + b.length - 0.05) + c["banner_trip"]])
    f.caption(t + 0.1, t + a.length, c["trip_add"], **side)
    f.caption(t + a.length, s.end, c["trip_remind"], **side)
    t = s.end
    a = src["read"]
    s = Shot(f, "iphone", t, [a], cams=[(0, 0.5, 0.5, 1.0), (a.length, 0.5, 0.5, 1.04)],
             banners=[(a.length - 1.5, a.length + 0.2) + c["banner_read"]])
    f.caption(t + 0.1, s.end, c["read"], **side)
    t = s.end
    devices(f, t, t + 3.0, src["trio"], c["devices1"], c["devices2"])
    t += 3.0
    cta(f, t, t + 3.6, c["name"], c["cta_tag"], c["cta_free"])
    f.marks["end"] = t + 3.6
    return f


FILMS = {"hero": hero, "money": money, "youtube": youtube}


# Rendering ----------------------------------------------------------------------------

def write_cues(film):
    total = film.marks.get("end", film.duration())
    cues = {"duration": total, "marks": film.marks, "cues": sorted(c for c in film.cues if 0 <= c[0] < total)}
    path = os.path.join(WORK, f"{film.name}_cues.json")
    with open(path, "w") as fh:
        json.dump(cues, fh, indent=1)
    return path


def render(film, out_dir, preview=None):
    """Draws every frame and encodes it; writes the cues for the audio beside it.
    `preview` (seconds) renders single PNG frames instead, for a look."""
    os.makedirs(out_dir, exist_ok=True)
    W, H = film.W, film.H
    bg = kit.Background(W, H)
    total = film.marks.get("end", film.duration())
    n = round(total * FPS)
    items = sorted(film.items, key=lambda it: it[2])
    if preview is not None:
        for at in preview:
            canvas = bg.frame(at)
            for start, end, z, draw in items:
                if start <= at < end:
                    draw(canvas, at - start, end - start)
            path = os.path.join(out_dir, f"{film.name}_{at:05.2f}.png")
            canvas.save(path)
            print(path)
        return
    video = os.path.join(WORK, f"{film.name}_video.mp4")
    os.makedirs(WORK, exist_ok=True)
    if film.vertical:
        enc = ["-c:v", "libx264", "-preset", "slow", "-crf", "15", "-maxrate", "40M", "-bufsize", "80M", "-profile:v", "high",
               "-level", "4.2"]
    else:
        enc = ["-c:v", "libx264", "-preset", "medium", "-crf", "16", "-maxrate", "68M", "-bufsize", "136M", "-profile:v",
               "high", "-level", "5.2"]
    proc = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                             "-r", str(FPS), "-i", "-", *enc, "-pix_fmt", "yuv420p", "-g", str(FPS), "-bf", "2",
                             "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
                             "-movflags", "+faststart", video], stdin=subprocess.PIPE)
    for i in range(n):
        at = i / FPS
        canvas = bg.frame(at)
        for start, end, z, draw in items:
            if start <= at < end:
                draw(canvas, at - start, end - start)
        proc.stdin.write(canvas.tobytes())
        if i % (FPS * 5) == 0:
            print(f"{film.name}: {at:.0f}/{total:.0f}s", flush=True)
    proc.stdin.close()
    proc.wait()
    write_cues(film)
    return video


def build(name, preview=None, cues_only=False):
    kind, lang = name.split("_")
    os.makedirs(WORK, exist_ok=True)
    film = FILMS[kind](lang)
    if cues_only:
        return write_cues(film)
    return render(film, OUT if preview is None else os.path.join(OUT, "preview"), preview)


def loudness(wav, target):
    """Two-pass EBU R128 normalisation filter for `wav` at `target` LUFS."""
    out = subprocess.run(["ffmpeg", "-hide_banner", "-i", wav, "-af", f"loudnorm=I={target}:TP=-1.0:LRA=11:print_format=json",
                          "-f", "null", "-"], capture_output=True, text=True).stderr
    m = json.loads(out[out.rindex("{"):out.rindex("}") + 1])
    return (f"loudnorm=I={target}:TP=-1.0:LRA=11:measured_I={m['input_i']}:measured_TP={m['input_tp']}:"
            f"measured_LRA={m['input_lra']}:measured_thresh={m['input_thresh']}:offset={m['target_offset']}:linear=true")


def finish(name):
    """Renders the film, writes its sound, and muxes the deliverables: the film with
    music and effects (-14 LUFS, as TikTok, Douyin and YouTube play), and the same with
    effects only, for posts that add a trending sound in the app."""
    kind, lang = name.split("_")
    os.makedirs(WORK, exist_ok=True)
    film = FILMS[kind](lang)
    video = render(film, OUT)
    cues = os.path.join(WORK, f"{name}_cues.json")
    prefix = os.path.join(WORK, name)
    subprocess.run([sys.executable, os.path.join(kit.HERE, "audio.py"), cues, prefix], check=True)
    folder = os.path.join(OUT, {"en": "English", "zh": "Chinese", "ja": "Japanese"}[lang])
    os.makedirs(folder, exist_ok=True)
    for suffix, wav, target in (("", prefix + "_mix.wav", -14), ("_sfx-only", prefix + "_sfx.wav", -16)):
        out = os.path.join(folder, f"Laterwise_{kind}_{lang}{suffix}.mp4")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", video, "-i", wav, "-map", "0:v", "-map", "1:a", "-c:v", "copy",
                        "-af", loudness(wav, target), "-c:a", "aac", "-b:a", "320k", "-ar", "48000", "-ac", "2",
                        "-shortest", "-movflags", "+faststart", out], check=True)
        print(out, flush=True)


if __name__ == "__main__":
    args = sys.argv[1:]
    preview = None
    cues_only = bool(args) and args[0] == "--cues"
    if cues_only:
        args = args[1:]
    if args and args[0] == "--preview":
        preview = [float(v) for v in args[1].split(",")]
        args = args[2:]
    final = bool(args) and args[0] == "--final"
    if final:
        args = args[1:]
    names = args or [f"{k}_{l}" for k in FILMS for l in ("en", "zh", "ja")]
    for name in names:
        if final:
            finish(name)
        else:
            print(build(name, preview, cues_only))
