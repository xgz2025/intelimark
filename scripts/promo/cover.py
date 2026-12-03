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
# Covers for the promotional videos: a 1080x1920 cover for each vertical film (TikTok,
# Douyin and Shorts show it in the profile grid; its words sit in the centre third, clear
# of the grid's crop and the app's overlays) and a 1280x720 YouTube thumbnail per
# language. One short, bold line each, on the app's own screens.
import os
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit

OUT = os.path.join(os.environ.get("OUTPUT_DIR", os.path.join(kit.HERE, "out")))

LINES = {
    "hero": {"en": "Saved it…\n*and_forgot?*", "zh": "收藏了\n*就忘了？*", "ja": "保存して\n*忘れてない？*"},
    "money": {"en": "Same watch.\n*$26_cheaper.*", "zh": "同一台|iPhone\n*省¥300*", "ja": "同じiPhoneが\n*¥36,100安い*"},
    "youtube": {"en": "Your saves,\n*finally_useful.*", "zh": "收藏|不再\n*吃灰*", "ja": "保存したもの、\n*ちゃんと使える*"},
}
SCREENS = {
    "hero": {"en": "iPhone/Later_List.PNG", "zh": "iPhone/Chinese/highlight.PNG", "ja": "iPhone/Japannese/Later_List.PNG"},
    "money": {"en": "iPhone/Price_Compare.PNG", "zh": "iPhone/Chinese/online_shopping_price_comparing.mp4@65.5", "ja": "iPhone/Japannese/price_compare.PNG"},
}
MAC = {"en": "Mac/Later_list.png", "zh": "Mac/Later_list_Chinese.png", "ja": "Mac/Later_list.png"}
NAME = {"en": "Laterwise", "zh": "留一手", "ja": "あとで使う"}


def phone(src, width):
    path, _, at = src.partition("@")
    if at:
        img = kit.Footage(path, float(at), float(at), 1.0, kit.probe_size(os.path.join(kit.ROOT, path)), hold=True).last
    else:
        img = Image.open(os.path.join(kit.ROOT, src)).convert("RGB")
    h = round(img.height * width / img.width) // 2 * 2
    img = img.resize((width, h), Image.LANCZOS)
    img = kit.clean_status_bar(np.array(img))
    return kit.device("iphone", width, h).compose(img)


def vertical(kind, lang):
    W, H = 1080, 1920
    canvas = kit.Background(W, H).frame(1.0)
    dev = phone(SCREENS[kind][lang], 700)
    dev = dev.rotate(-6, resample=Image.BICUBIC, expand=True)
    canvas.paste(dev, (round(W * 0.5 - dev.width / 2 + 40), 620), dev)
    cap = kit.Caption(lang, LINES[kind][lang], W * 0.84, 150)
    kit.paste_center(canvas, plate(cap), W / 2, 560 - cap.size * 0.04)
    cap.draw(canvas, W / 2, 560 - cap.height / 2, 5.0, 99, exit=False)
    icon = kit.app_icon(150)
    name = kit.text_image(lang, NAME[lang], 64, "black")
    canvas.paste(icon, (round(W / 2 - icon.width / 2 - name.width / 2 - 10), 150 - icon.height // 2 + 40), icon)
    canvas.paste(name, (round(W / 2 - name.width / 2 + icon.width / 2 - 30), 150 + 40 - name.height // 2), name)
    return canvas


def plate(cap):
    from PIL import ImageDraw, ImageFilter
    pad_x, pad_y = cap.size * 0.5, cap.size * 0.36
    w, h = cap.width + 2 * pad_x, cap.height + 2 * pad_y
    layer = Image.new("RGBA", (int(w) + 80, int(h) + 80), (0, 0, 0, 0))
    sh = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle((40, 52, 40 + w, 52 + h), cap.size * 0.4, fill=(120, 40, 20, 90))
    layer.alpha_composite(sh.filter(ImageFilter.GaussianBlur(20)))
    ImageDraw.Draw(layer).rounded_rectangle((40, 40, 40 + w, 40 + h), cap.size * 0.4, fill=(255, 255, 255, 250))
    return layer


def thumbnail(lang):
    W, H = 2560, 1440   # drawn at twice 1280x720, then reduced
    canvas = kit.Background(W, H).frame(2.0)
    shot = Image.open(os.path.join(kit.ROOT, MAC[lang])).convert("RGB").crop((0, 66, 3456, 2234))
    sw = 1500
    sh = round(shot.height * sw / shot.width) // 2 * 2
    mac = kit.device("mac", sw, sh).compose(shot.resize((sw, sh), Image.LANCZOS))
    canvas.paste(mac, (W - mac.width + 430, round(H * 0.52 - mac.height / 2)), mac)
    ph = phone(SCREENS["money"][lang].replace("iPhone/Chinese/online_shopping_price_comparing.mp4@65.5", "iPhone/Chinese/Price_Compare_Chinese.PNG"), 430)
    canvas.paste(ph, (W - ph.width - 10, H - ph.height + 160), ph)
    cap = kit.Caption(lang, LINES["youtube"][lang], W * 0.40, 190, align="center")
    cx = W * 0.235
    cap.draw(canvas, cx, H * 0.5 - cap.height / 2 + 40, 5.0, 99, exit=False)
    icon = kit.app_icon(170)
    name = kit.text_image(lang, NAME[lang], 96, "black")
    y = H * 0.5 - cap.height / 2 - 200
    canvas.paste(icon, (round(cx - (icon.width + name.width) / 2 + 30), round(y - icon.height / 2)), icon)
    canvas.paste(name, (round(cx - (icon.width + name.width) / 2 + icon.width - 20), round(y - name.height / 2)), name)
    return canvas.resize((1280, 720), Image.LANCZOS)


if __name__ == "__main__":
    folders = {"en": "English", "zh": "Chinese", "ja": "Japanese"}
    for lang in ("en", "zh", "ja"):
        folder = os.path.join(OUT, folders[lang])
        os.makedirs(folder, exist_ok=True)
        for kind in ("hero", "money"):
            path = os.path.join(folder, f"Laterwise_{kind}_{lang}_cover.png")
            vertical(kind, lang).save(path, optimize=True)
            print(path)
        path = os.path.join(folder, f"Laterwise_youtube_{lang}_thumbnail.jpg")
        thumbnail(lang).save(path, quality=92)
        print(path)
