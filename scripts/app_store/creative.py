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
# The iOS product page's creative assets (iOS 27): the header (21:9, 3840x1646) and
# the search results image (3:2, 3840x2560), in each language. One clear idea each,
# the focal point centred (the App Store crops and overlays the edges), a short
# phrase, no prices, URLs or other platforms' marks; opaque PNG.
import os
import sys
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compose as c

OUT = os.path.join(os.path.dirname(c.OUT), "creative")

PHRASE = {
    "en": "From saved to done.",
    "zh-Hans": "从保存到完成",
    "ja": "保存から完了まで",
    "de": "Vom Speichern zum Erledigen",
    "fr": "De l’enregistré au fait",
    "es": "De guardado a hecho",
}
# The search results image states what the app is for, at a glance.
PURPOSE = {
    "en": ("Save it now.", "It comes back when it matters."),
    "zh-Hans": ("现在存下", "需要时自动提醒你"),
    "ja": ("いま保存して", "ちょうどいい時にお知らせ"),
    "de": ("Jetzt sichern.", "Zurück, wenn es zählt."),
    "fr": ("Enregistrez maintenant.", "Retrouvez-le au bon moment."),
    "es": ("Guárdalo ahora.", "Vuelve cuando importa."),
}
# The three moments: a trip, a comparison (in front) and a highlight, as the screenshots.
SCREENS = {
    "en": ["iPhone/Airline_ticket.PNG", "iPhone/Price_Compare.PNG", "iPhone/Highlight.PNG"],
    "zh-Hans": ["iPhone/Chinese/airline_ticket.PNG", "iPhone/Chinese/Price_Compare_Chinese.PNG",
                "iPhone/Chinese/highlight.PNG"],
    "ja": ["iPhone/Japannese/airline_ticket.PNG", "iPhone/Japannese/price_compare.PNG", "iPhone/Japannese/highlight.PNG"],
}


def screen(source):
    shot = Image.open(os.path.join(c.ROOT, source)).convert("RGB")
    if "iPhone_Duo/" in source and "/outside_" in source:
        # The outer display is wider than an iPhone: its page, at an iPhone's shape,
        # the rest in the app's own background.
        shot = shot.crop((0, 0, 1180, shot.size[1]))
        tall = Image.new("RGB", (1180, round(1180 * 2622 / 1206)), (242, 242, 247))
        tall.paste(shot, (0, 0))
        shot = tall
    return shot


def phone(shot, height):
    """The screen in a thin dark bezel, as a phone, with its shadow; RGBA."""
    bezel = max(10, height // 70)
    inner_h = height - 2 * bezel
    inner_w = round(shot.size[0] * inner_h / shot.size[1])
    shot = shot.resize((inner_w, inner_h), Image.LANCZOS)
    w, h = inner_w + 2 * bezel, height
    radius = round(w * 0.13)
    pad = height // 10
    out = Image.new("RGBA", (w + 2 * pad, h + 2 * pad), (0, 0, 0, 0))
    shadow = Image.new("RGBA", out.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((pad, pad + h // 40, pad + w, pad + h + h // 40), radius, fill=(110, 35, 15, 90))
    out.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(h // 35)))
    body = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(body).rounded_rectangle((0, 0, w - 1, h - 1), radius, fill=(24, 24, 28, 255))
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, inner_w - 1, inner_h - 1), radius - bezel, fill=255)
    body.paste(shot, (bezel, bezel), mask)
    out.alpha_composite(body, (pad, pad))
    return out


def place(canvas, image, center_x, top, angle=0):
    if angle:
        image = image.rotate(angle, resample=Image.BICUBIC, expand=True)
    canvas.alpha_composite(image, (round(center_x - image.size[0] / 2), round(top)))


def header(lang):
    """21:9: three phones fanned around the centre, the brand's phrase above them."""
    W, H = 3840, 1646
    canvas = c.background(W, H).convert("RGBA")
    shots = [screen(s) for s in SCREENS.get(lang, SCREENS["en"])]
    draw = ImageDraw.Draw(canvas)
    f = c.fitted(lang, "bold", 132, [PHRASE[lang]], 2400)
    draw.text((W // 2, 80), PHRASE[lang], font=f, fill=c.CORAL, anchor="ma")
    side_h, mid_h = 1380, 1520
    left, middle, right = phone(shots[0], side_h), phone(shots[1], mid_h), phone(shots[2], side_h)
    pad = mid_h // 10
    place(canvas, left, W / 2 - 700, 370 - side_h // 10, angle=7)
    place(canvas, right, W / 2 + 700, 370 - side_h // 10, angle=-7)
    place(canvas, middle, W / 2, 310 - pad)
    return canvas


def search(lang):
    """3:2: what it's for in two short lines, and the three moments side by side."""
    W, H = 3840, 2560
    canvas = c.background(W, H).convert("RGBA")
    shots = [screen(s) for s in SCREENS.get(lang, SCREENS["en"])]
    lines = PURPOSE[lang]
    head = c.fitted(lang, "bold", 168, list(lines), 3200)
    draw = ImageDraw.Draw(canvas)
    y = 120
    for i, line in enumerate(lines):
        draw.text((W // 2, y), line, font=head, fill=c.INK if i == 0 else c.CORAL, anchor="ma")
        y += int(head.size * 1.18)
    h = 1920
    pad = h // 10
    phones = [phone(s, h) for s in shots]
    gap = 140
    total = sum(p.size[0] - 2 * pad for p in phones) + gap * 2
    x = (W - total) / 2
    top = y + 70
    for p in phones:
        width = p.size[0] - 2 * pad
        place(canvas, p, x + width / 2, top - pad)
        x += width + gap
    return canvas


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for lang in sys.argv[1:] or list(PHRASE):
        for name, make in (("header", header), ("search", search)):
            path = os.path.join(OUT, f"{name}_{lang}.png")
            make(lang).convert("RGB").save(path, optimize=True)
            print(path)
