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
# App Store screenshots: a two-line headline and a subline above the app's own
# screenshot, at the sizes App Store Connect accepts (iPhone 6.9", iPad 13", Mac).
import os
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

# The screen captures (a clone of xgz2025/Laterwise_screenshots), the fonts (Inter;
# Noto Sans CJK, as Debian's fonts-noto-cjk installs it) and where the results go.
ROOT = os.environ.get("SCREENSHOTS_DIR", os.path.expanduser("~/Laterwise_screenshots"))
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.environ.get("OUTPUT_DIR", os.path.join(HERE, "out")), "screenshots")
INTER = os.environ.get("INTER_DIR", "/usr/share/fonts/opentype/inter/")
CJK = os.environ.get("CJK_DIR", "/usr/share/fonts/opentype/noto/")
CJK_INDEX = {"zh-Hans": 2, "ja": 0}

CORAL = (232, 85, 63)
INK = (28, 28, 32)
GREY = (104, 104, 112)


def font(lang, weight, size):
    if lang in CJK_INDEX:
        name = "NotoSansCJK-Bold.ttc" if weight == "bold" else "NotoSansCJK-Regular.ttc"
        return ImageFont.truetype(CJK + name, size, index=CJK_INDEX[lang])
    return ImageFont.truetype(INTER + ("InterDisplay-Bold.otf" if weight == "bold" else "Inter-Medium.otf"), size)


def fitted(lang, weight, size, lines, width):
    """The largest size up to `size` at which every line fits `width`."""
    while size > 20:
        f = font(lang, weight, size)
        if all(f.getlength(line) <= width for line in lines):
            return f
        size -= 2
    return font(lang, weight, size)


def background(w, h):
    top, bottom = (255, 236, 229), (255, 250, 247)
    grad = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / (h - 1)
        grad.putpixel((0, y), tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    return grad.resize((w, h))


def rounded(image, radius):
    mask = Image.new("L", image.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, image.size[0] - 1, image.size[1] - 1), radius, fill=255)
    return mask


def paste_shot(canvas, shot, box_w, top, radius, max_h=None, center_y=None):
    scale = box_w / shot.size[0]
    if max_h and shot.size[1] * scale > max_h:
        scale = max_h / shot.size[1]
    shot = shot.resize((round(shot.size[0] * scale), round(shot.size[1] * scale)), Image.LANCZOS)
    x = (canvas.size[0] - shot.size[0]) // 2
    y = top if center_y is None else center_y - shot.size[1] // 2
    shadow = Image.new("RGBA", (shot.size[0] + 160, shot.size[1] + 160), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((80, 90, 80 + shot.size[0], 90 + shot.size[1]), radius, fill=(120, 40, 20, 60))
    shadow = shadow.filter(ImageFilter.GaussianBlur(36))
    canvas.alpha_composite(shadow, (x - 80, y - 80))
    mask = rounded(shot, radius)
    canvas.paste(shot.convert("RGBA"), (x, y), mask)
    ImageDraw.Draw(canvas).rounded_rectangle((x, y, x + shot.size[0] - 1, y + shot.size[1] - 1), radius, outline=(0, 0, 0, 28), width=2)


def caption(canvas, lang, headline, subline, top, width, head_size, sub_size):
    draw = ImageDraw.Draw(canvas)
    lines = headline.split("\n")
    head = fitted(lang, "bold", head_size, lines, width)
    sub = fitted(lang, "regular", sub_size, [subline], width)
    cx = canvas.size[0] // 2
    y = top
    line_h = int(head.size * 1.18)
    for i, line in enumerate(lines):
        draw.text((cx, y), line, font=head, fill=INK if i == 0 else CORAL, anchor="ma")
        y += line_h
    y += int(sub.size * 0.55)
    draw.text((cx, y), subline, font=sub, fill=GREY, anchor="ma")


def make(device, lang, number, source, headline, subline, crop=None):
    shot = Image.open(os.path.join(ROOT, source)).convert("RGB")
    if crop:
        shot = shot.crop(crop)
    elif "iPhone_Duo/" in source and "/outside_" in source:
        # The outer display's controls strip down the right edge isn't the app's page.
        shot = shot.crop((0, 0, 1180, shot.size[1]))
    if device == "iphone":
        canvas = background(1290, 2796).convert("RGBA")
        caption(canvas, lang, headline, subline, 150, 1150, 108, 54)
        tall = shot.size[1] / shot.size[0] > 1.8
        if tall:
            paste_shot(canvas, shot, 1080, 560, 64)
        else:
            paste_shot(canvas, shot, 1170, 0, 48, max_h=2060, center_y=560 + 1118)
    elif device == "ipad":
        canvas = background(2048, 2732).convert("RGBA")
        caption(canvas, lang, headline, subline, 120, 1800, 112, 56)
        paste_shot(canvas, shot, 1680, 520, 40)
    else:
        canvas = background(2880, 1800).convert("RGBA")
        caption(canvas, lang, headline.replace("\n", " "), subline, 70, 2600, 92, 46)
        paste_shot(canvas, shot, 2400, 300, 24, max_h=1440)
    folder = os.path.join(OUT, device, lang)
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, f"{number:02d}.png")
    canvas.convert("RGB").save(path, optimize=True)
    return path


MAC_CROP = (0, 66, 3456, 66 + 2160)

# What each screenshot says, by language, in the set's order.
COPY = {
    "price": {
        "en": ("Save it from any shop.\nSee the lowest price.", "Get told when a price drops."),
        "zh-Hans": ("任意店铺一键保存\n最低价一眼看清", "降价了就提醒你"),
        "ja": ("どの店からでも保存\n最安値がひと目でわかる", "値下がりしたらお知らせ"),
        "de": ("Aus jedem Shop sichern.\nDen besten Preis sehen.", "Mit Hinweis, wenn ein Preis fällt."),
        "fr": ("Enregistrez partout.\nVoyez le meilleur prix.", "Une alerte dès qu’un prix baisse."),
        "es": ("Desde cualquier tienda.\nVe el mejor precio.", "Guárdalo y te avisa cuando baja."),
    },
    "ticket": {
        "en": ("Save your flight.\nGet reminded in time.", "Flights, trains and shows, with their dates."),
        "zh-Hans": ("保存机票\n起飞前准时提醒", "航班、火车、演出，自动带上日期"),
        "ja": ("航空券を保存\n出発前にお知らせ", "フライト・列車・公演も日付つきで"),
        "de": ("Ticket sichern.\nVor dem Abflug erinnert.", "Flüge, Züge und Konzerte mit Datum."),
        "fr": ("Enregistrez votre billet.\nUn rappel avant le vol.", "Vols, trains et spectacles, avec leurs dates."),
        "es": ("Guarda tu billete.\nTe avisa antes de volar.", "Vuelos, trenes y espectáculos con su fecha."),
    },
    "highlight": {
        "en": ("Highlight it now.\nJump right back later.", "Opens the page at your highlight."),
        "zh-Hans": ("现在划线\n以后一键回到原处", "打开网页，直接跳到你的高亮"),
        "ja": ("今ハイライトして\nあとでその場所へ", "ページのハイライト位置で開きます"),
        "de": ("Jetzt markieren.\nSpäter direkt zurück.", "Öffnet die Seite an deiner Markierung."),
        "fr": ("Surlignez maintenant.\nRevenez-y plus tard.", "La page s’ouvre à votre surlignage."),
        "es": ("Resáltalo ahora.\nVuelve justo ahí después.", "Abre la página en tu resaltado."),
    },
    "article": {
        "en": ("Save any paper.\nRead it when it suits.", "Title, authors and abstract, even from a PDF."),
        "zh-Hans": ("论文和文章\n先存下，有空再读", "标题、作者、摘要，PDF 也能识别"),
        "ja": ("論文も記事も\n読みたい時に", "PDF からもタイトル・著者・概要を"),
        "de": ("Papers sichern.\nLesen, wann es passt.", "Titel, Autoren, Abstract, auch aus PDFs."),
        "fr": ("Articles et publications,\nà lire quand vous voulez.", "Titre, auteurs, résumé, même d’un PDF."),
        "es": ("Artículos y papers,\npara leer cuando quieras.", "Título, autores y resumen, incluso de un PDF."),
    },
    "pdf": {
        "en": ("Save any PDF.\nRead or cite it later.", "Why you kept it, and when to read it."),
        "zh-Hans": ("保存 PDF\n随时阅读、引用", "记下保存的用意，到时提醒你读"),
        "ja": ("PDF を保存\nあとで読む・引用する", "保存した理由と、読む時のお知らせつき"),
        "de": ("PDFs sichern.\nSpäter lesen und zitieren.", "Mit Grund und Leseerinnerung."),
        "fr": ("Enregistrez vos PDF.\nLisez-les, citez-les.", "Avec leur raison d’être et un rappel."),
        "es": ("Guarda tus PDF.\nLéelos o cítalos luego.", "Con su motivo y un recordatorio."),
    },
    "later": {
        "en": ("Everything you saved,\nin one calm list.", "Share from Safari or any app."),
        "zh-Hans": ("所有保存\n都在一个清单里", "从 Safari 或任意 App 分享即可"),
        "ja": ("保存したものを\nひとつのリストに", "Safari やどのアプリからでも共有"),
        "de": ("Alles Gesicherte\nin einer ruhigen Liste.", "Teilen aus Safari oder jeder App."),
        "fr": ("Tout ce que vous gardez,\ndans une seule liste.", "Partagez depuis Safari ou toute app."),
        "es": ("Todo lo que guardas,\nen una sola lista.", "Comparte desde Safari o cualquier app."),
    },
}
MAC_LATER = {
    "en": ("Everything you saved,\nin one calm list.", "Share from Safari, any app, or press ⌥⌘S."),
    "zh-Hans": ("所有保存\n都在一个清单里", "从 Safari、任意 App 或快捷键保存"),
}

# The set for each device: the scene, then the screenshot per UI language ("en" for
# the English UI, which the other Latin-script languages use until theirs is shot).
SETS = {
    "iphone": [
        ("price", {"en": "iPhone/Price_Compare.PNG", "zh-Hans": "iPhone/Chinese/Price_Compare_Chinese.PNG"}),
        ("ticket", {"en": "iPhone/Airline_ticket.PNG", "zh-Hans": "iPhone_Duo/Chinese/outside_ticket.png"}),
        ("highlight", {"en": "iPhone/Highlight.PNG", "zh-Hans": "iPhone_Duo/Chinese/outside_highlight.png"}),
        ("article", {"en": "iPhone/Article.PNG"}),
        ("later", {"en": "iPhone/Later_List.PNG", "zh-Hans": "iPhone_Duo/Chinese/outside_later_list.png"}),
    ],
    "ipad": [
        ("price", {"en": "ipad/English/price_compare.png", "zh-Hans": "ipad/Chinese/price_compare.png"}),
        ("ticket", {"en": "ipad/English/airline_ticket.png", "zh-Hans": "ipad/Chinese/airline_ticket.png"}),
        ("highlight", {"en": "ipad/English/Highlight.png", "zh-Hans": "ipad/Chinese/highlight.png"}),
        ("article", {"zh-Hans": "ipad/Chinese/article.png"}),
        ("later", {"en": "ipad/English/Later_list.png"}),
    ],
    # The Chinese set has no Chinese-interface highlight or PDF yet: theirs, in the
    # English interface, under Chinese captions.
    "mac": [
        ("price", {"en": "Mac/Price_compare.png", "zh-Hans": "Mac/price_compare_Chinese.png"}),
        ("ticket", {"en": "Mac/Airline_ticket.png"}),
        ("highlight", {"en": "Mac/Highlight.png", "zh-Hans": "Mac/Highlight.png"}),
        ("pdf", {"en": "Mac/Article.png", "zh-Hans": "Mac/Article.png"}),
        ("later", {"en": "Mac/Later_list.png", "zh-Hans": "Mac/Later_list_Chinese.png"}),
    ],
}

if __name__ == "__main__":
    only = sys.argv[1:]
    made = []
    for device, scenes in SETS.items():
        for lang in ("en", "zh-Hans", "ja", "de", "fr", "es"):
            number = 0
            for scene, sources in scenes:
                # Chinese captions go on the Chinese UI only; the others on the English UI.
                source = sources.get("zh-Hans") if lang == "zh-Hans" else sources.get("en")
                if not source:
                    continue
                if only and f"{device}/{lang}" not in only:
                    continue
                number += 1
                text = (MAC_LATER.get(lang) if device == "mac" and scene == "later" else None) or COPY[scene][lang]
                crop = MAC_CROP if device == "mac" else None
                made.append(make(device, lang, number, source, text[0], text[1], crop))
    print("\n".join(made))
