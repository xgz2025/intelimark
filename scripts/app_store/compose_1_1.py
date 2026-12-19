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
# App Store screenshots for 1.1.0, in seven languages, as planned in
# Docs/app_store_pages_1.1.0.md: iPhone 6.9" (1290x2796), the default product page's ten
# and each custom product page's set; iPad 13" (2064x2752) and Mac (2880x1800), the
# default page's. Each is a two-line headline (the second line coral),
# a subline, and the app's own screens from the screenshots repo's v1_1_0 folders.
#
#   SCREENSHOTS_DIR  a clone of xgz2025/Laterwise_screenshots
#   CJK_DIR          Noto Sans SC/TC/JP (Regular and Bold .otf)
#   OUTPUT_DIR       where the images go (default: scripts/app_store/out)
#
# python3 scripts/app_store/compose_1_1.py [lang ...]
import os
import re
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.environ.get("SCREENSHOTS_DIR", os.path.expanduser("~/Laterwise_screenshots"))
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.environ.get("OUTPUT_DIR", os.path.join(HERE, "out")), "v1_1_0")
INTER = os.environ.get("INTER_DIR", "/usr/share/fonts/opentype/inter/")
CJK = os.environ.get("CJK_DIR", "/usr/share/fonts/opentype/noto/")
CJK_FILE = {"zh-Hans": "SC", "zh-Hant": "TC", "ja": "JP"}
LANGS = ("en", "zh-Hans", "zh-Hant", "ja", "de", "fr", "es")

W, H = 1290, 2796
CORAL = (232, 85, 63)
INK = (28, 28, 32)
GREY = (104, 104, 112)
TOP, BOTTOM = (255, 236, 229), (255, 250, 247)


def font(lang, bold, size):
    if lang in CJK_FILE:
        return ImageFont.truetype(os.path.join(CJK, f"NotoSans{CJK_FILE[lang]}-{'Bold' if bold else 'Regular'}.otf"), size)
    return ImageFont.truetype(INTER + ("InterDisplay-Bold.otf" if bold else "Inter-Medium.otf"), size)


def fitted(lang, bold, size, lines, width):
    while size > 24:
        f = font(lang, bold, size)
        if all(f.getlength(line) <= width for line in lines):
            return f
        size -= 2
    return font(lang, bold, size)


def canvas():
    grad = Image.new("RGB", (1, H))
    for y in range(H):
        t = y / (H - 1)
        grad.putpixel((0, y), tuple(int(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3)))
    return grad.resize((W, H)).convert("RGBA")


def caption(img, lang, headline, subline):
    """The headline's lines (the last in coral) and the subline, centred at the top.
    Returns where the caption ends."""
    draw = ImageDraw.Draw(img)
    lines = headline.split("\n")
    head = fitted(lang, True, 112, lines, 1170)
    sub = fitted(lang, False, 54, [subline], 1170)
    y = 140
    step = int(head.size * 1.2)
    for i, line in enumerate(lines):
        last = i == len(lines) - 1 and len(lines) > 1
        draw.text((W // 2, y), line, font=head, fill=CORAL if last else INK, anchor="ma")
        y += step
    y += int(sub.size * 0.5)
    draw.text((W // 2, y), subline, font=sub, fill=GREY, anchor="ma")
    return y + int(sub.size * 1.6)


def capture(path):
    """A capture by its path, or by (path, crop box)."""
    box = None
    if isinstance(path, tuple):
        path, box = path
    shot = Image.open(os.path.join(ROOT, path)).convert("RGB")
    return shot.crop(box) if box else shot


def screen(path, width, radius=None):
    """A capture scaled to `width`, with rounded corners, a hairline and a soft shadow."""
    return framed(capture(path), width, radius)


def framed(shot, width, radius=None):
    """An image scaled to `width`, with rounded corners, a hairline and a soft shadow."""
    scale = width / shot.size[0]
    shot = shot.resize((width, round(shot.size[1] * scale)), Image.LANCZOS)
    r = radius if radius is not None else max(24, width // 17)
    pad = 90
    out = Image.new("RGBA", (shot.size[0] + 2 * pad, shot.size[1] + 2 * pad), (0, 0, 0, 0))
    shadow = Image.new("RGBA", out.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((pad, pad + 16, pad + shot.size[0], pad + 16 + shot.size[1]), r, fill=(120, 40, 20, 70))
    out.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(34)))
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, shot.size[0] - 1, shot.size[1] - 1), r, fill=255)
    out.paste(shot, (pad, pad), mask)
    ImageDraw.Draw(out).rounded_rectangle((pad, pad, pad + shot.size[0] - 1, pad + shot.size[1] - 1), r, outline=(0, 0, 0, 30), width=2)
    return out, pad


def place(img, item, x, y, angle=0):
    tile, pad = item
    if angle:
        tile = tile.rotate(angle, resample=Image.BICUBIC, expand=True)
    paste_clipped(img, tile, int(x - tile.size[0] / 2), int(y - pad))


def paste_clipped(img, tile, x, y):
    """Pastes `tile` at (x, y), cut to the canvas: screens run off its bottom edge."""
    left, top = max(0, -x), max(0, -y)
    right, bottom = min(tile.size[0], img.size[0] - x), min(tile.size[1], img.size[1] - y)
    img.alpha_composite(tile.crop((left, top, right, bottom)), (x + left, y + top))


def watching_without_first_row(path):
    """The Watching widget without its first product, whose price ($39.00, up since) would
    sit beside the back-in-stock notification's $31.20 and read as a mismatch."""
    widget = Image.open(os.path.join(ROOT, path)).convert("RGB")
    w, h = widget.size
    cut, keep = round(h * 0.245), round(h * 0.453)
    out = Image.new("RGB", (w, h - (keep - cut)))
    out.paste(widget.crop((0, 0, w, cut)), (0, 0))
    out.paste(widget.crop((0, keep, w, h)), (0, cut))
    return out


def alerts_panel(drop, stock):
    """The lower lock screen of the price-drop capture, its notification card, and the
    back-in-stock card from its own capture stacked above it, as Notification Center does."""
    lock = Image.open(os.path.join(ROOT, drop)).convert("RGB")
    # The card's foot: the first row under it that's back to the black wallpaper (a two-line
    # card is taller).
    foot = next(y for y in range(2200, 2400) if max(lock.getpixel((600, y))) < 8)
    top = 2040 - 225 - 18 - 70
    lock = lock.crop((24, top, 1182, foot + 40))
    card = Image.open(os.path.join(ROOT, stock)).convert("RGB").crop((24, 1876, 1182, 2101))
    lock.paste(card, (0, 70))
    return lock


def lay_out(img, kind, sources, top):
    """The screens under the caption: one, two side by side, three fanned, a widget on
    a Home Screen-like panel, or a Mac window with an iPhone in front."""
    if kind == "single":
        place(img, screen(sources[0], 1040), W / 2, top + 20)
    elif kind == "pair":
        # Overlapping, the second in front and lower, so both run off the bottom.
        place(img, screen(sources[0], 720), W / 2 - 250, top + 40)
        place(img, screen(sources[1], 720), W / 2 + 250, top + 520)
    elif kind == "trio":
        place(img, screen(sources[0], 620), W / 2 - 390, top + 300, 5)
        place(img, screen(sources[2], 620), W / 2 + 390, top + 300, -5)
        place(img, screen(sources[1], 700), W / 2, top + 40)
    elif kind == "notes":
        # The price-drop and back-in-stock notifications, large enough to read, on the lock
        # screen they came from; then a book scan or the Watching widget below them.
        panel = alerts_panel(sources[0], sources[1])
        item = framed(panel, 1180, 64)
        if len(sources) > 2 and "widget" in os.path.basename(sources[2]):
            # Both short: the pair is centred in the space under the caption.
            widget = framed(watching_without_first_row(sources[2]), 1180, 64)
            h1, h2 = (x[0].size[1] - 2 * x[1] for x in (item, widget))
            first = top + max(40, (H - 120 - top - h1 - h2 - 110) / 2)
            place(img, item, W / 2, first)
            place(img, widget, W / 2, first + h1 + 110)
            return
        place(img, item, W / 2, top + 40)
        below = top + 40 + item[0].size[1] - 2 * item[1] + 70
        if len(sources) > 2:
            place(img, screen(sources[2], 860), W / 2, below)
    elif kind == "stack":
        # Laterwise's notifications on a lock screen, running off the bottom edge.
        place(img, framed(sources[0], 1180, 70), W / 2, top + 40)
    elif kind == "widget":
        # A Home Screen-like panel from under the caption to past the bottom edge.
        ph = H - top
        panel = Image.new("RGBA", (1170, ph), (0, 0, 0, 0))
        grad = Image.new("RGB", (1, ph))
        for y in range(ph):
            t = y / (ph - 1)
            grad.putpixel((0, y), (int(24 + 60 * t), int(34 + 40 * t), int(64 + 50 * t)))
        bg = grad.resize((1170, ph))
        mask = Image.new("L", bg.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, 1169, ph + 100), 70, fill=255)
        panel.paste(bg, (0, 0), mask)
        img.alpha_composite(panel, ((W - 1170) // 2, top + 60))
        widget = Image.open(os.path.join(ROOT, sources[0])).convert("RGB")
        scale = 1060 / widget.size[0]
        widget = widget.resize((1060, round(widget.size[1] * scale)), Image.LANCZOS)
        wm = Image.new("L", widget.size, 0)
        ImageDraw.Draw(wm).rounded_rectangle((0, 0, widget.size[0] - 1, widget.size[1] - 1), 56, fill=255)
        y = top + 60 + (H - top - 60 - widget.size[1]) // 2 - 160
        shadow = Image.new("RGBA", (widget.size[0] + 160, widget.size[1] + 160), (0, 0, 0, 0))
        ImageDraw.Draw(shadow).rounded_rectangle((80, 96, 80 + widget.size[0], 96 + widget.size[1]), 56, fill=(0, 0, 0, 110))
        img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(30)), ((W - 1060) // 2 - 80, y - 80))
        img.paste(widget, ((W - 1060) // 2, y), wm)
    elif kind == "devices":
        mac = Image.open(os.path.join(ROOT, sources[0])).convert("RGB")
        mac = mac.crop((0, 66, mac.size[0], mac.size[1]))
        width = 1180
        mac = mac.resize((width, round(mac.size[1] * width / mac.size[0])), Image.LANCZOS)
        frame = Image.new("RGBA", (width + 40, mac.size[1] + 40), (30, 30, 34, 255))
        fm = Image.new("L", frame.size, 0)
        ImageDraw.Draw(fm).rounded_rectangle((0, 0, frame.size[0] - 1, frame.size[1] - 1), 36, fill=255)
        frame.paste(mac, (20, 20))
        shadow = Image.new("RGBA", (frame.size[0] + 160, frame.size[1] + 160), (0, 0, 0, 0))
        ImageDraw.Draw(shadow).rounded_rectangle((80, 96, 80 + frame.size[0], 96 + frame.size[1]), 36, fill=(120, 40, 20, 70))
        img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(34)), ((W - frame.size[0]) // 2 - 80, top + 40 - 80))
        img.paste(frame, ((W - frame.size[0]) // 2, top + 40), fm)
        # The iPhone in front, low enough that its cut-off bottom is off the canvas.
        phone = screen(sources[1], 680)
        place(img, phone, W / 2 + 230, max(top + frame.size[1] - 180, H + 40 - (phone[0].size[1] - 2 * phone[1])))


# The first shot (1.1.1): what sets Laterwise apart at a glance, as a lock screen of its
# own notifications, each in the app's words for that language (Localizable.xcstrings):
# a reading reminder, a price drop, a restock (both Pro), a flight and the weekly review.
PAPER = "Why Does Deep Learning Generalize? Coherent Fitting"
MONITOR = 'Samsung - 27" Odyssey OLED G6 Gaming Monitor'
MIST = "Cheirosa 62 Bum Bum Hair & Body Mist"
NOTICES = {
    "en": [("Read it", PAPER, "now"),
           (f"Price drop: {MONITOR}", "Now $149.99, was $449.99.", "2m ago"),
           (f"Back in stock: {MIST}", "Available again, now $31.20.", "1h ago"),
           ("Munich", "UA 8870 JFK → MUC · leaves Tuesday, Nov 17, 5:30 PM", "9:00 AM"),
           ("Your weekly review is ready", "15 saves to sort: do, keep or toss.", "Sun")],
    "zh-Hans": [("阅读", PAPER, "现在"),
                (f"降价：{MONITOR}", "现价 US$149.99，原价 US$449.99。", "2分钟前"),
                (f"已补货：{MIST}", "现已可购买，现价 US$31.20。", "1小时前"),
                ("慕尼黑", "UA 8870 JFK → MUC · 11月17日 星期二 17:30出发", "9:00"),
                ("你的每周回顾已就绪", "15 项保存待整理：去做、保留或丢弃。", "周日")],
    "zh-Hant": [("閱讀", PAPER, "現在"),
                (f"降價：{MONITOR}", "現價 US$149.99，原價 US$449.99。", "2分鐘前"),
                (f"已補貨：{MIST}", "現已可購買，現價 US$31.20。", "1小時前"),
                ("慕尼黑", "UA 8870 JFK → MUC · 11月17日 星期二 17:30出發", "9:00"),
                ("你的每週回顧已就緒", "15 項儲存待整理：去做、保留或丟棄。", "週日")],
    "ja": [("読む", PAPER, "今"),
           (f"値下がり：{MONITOR}", "現在$149.99、以前は$449.99。", "2分前"),
           (f"再入荷：{MIST}", "再び購入できます。現在 $31.20。", "1時間前"),
           ("ミュンヘン", "UA 8870 JFK → MUC · 11月17日（火）17:30発", "9:00"),
           ("週次レビューの準備ができました", "整理する項目が15件：やる、残す、捨てる。", "日曜日")],
    "de": [("Lesen", PAPER, "jetzt"),
           (f"Preissenkung: {MONITOR}", "Jetzt 149,99 $, vorher 449,99 $.", "vor 2 Min."),
           (f"Wieder verfügbar: {MIST}", "Wieder erhältlich, jetzt 31,20 $.", "vor 1 Std."),
           ("München", "UA 8870 JFK → MUC · ab Dienstag, 17. Nov., 17:30", "09:00"),
           ("Dein Wochenrückblick ist bereit", "15 Einträge zum Sortieren: erledigen, behalten oder wegwerfen.", "So.")],
    "fr": [("Le lire", PAPER, "maintenant"),
           (f"Baisse de prix : {MONITOR}", "Maintenant 149,99 $US, auparavant 449,99 $US.", "il y a 2 min"),
           (f"De nouveau en stock : {MIST}", "De nouveau disponible, maintenant à 31,20 $US.", "il y a 1 h"),
           ("Munich", "UA 8870 JFK → MUC · part mardi 17 nov. à 17:30", "09:00"),
           ("Votre revue hebdomadaire est prête", "15 éléments à trier : faire, garder ou jeter.", "dim.")],
    "es": [("Leerlo", PAPER, "ahora"),
           (f"Bajada de precio: {MONITOR}", "Ahora 149,99 US$, antes 449,99 US$.", "hace 2 min"),
           (f"De nuevo disponible: {MIST}", "Disponible de nuevo, ahora a 31,20 US$.", "hace 1 h"),
           ("Múnich", "UA 8870 JFK → MUC · sale martes, 17 nov, 17:30", "9:00"),
           ("Tu Revisión semanal está lista", "15 guardados por ordenar: hacer, conservar o descartar.", "dom")],
}


def card_font(lang, weight, size):
    """iOS-like notification type: Inter, or Noto for Chinese and Japanese."""
    if lang in CJK_FILE:
        name = {"semibold": "Medium", "regular": "Regular"}[weight]
        return ImageFont.truetype(os.path.join(CJK, f"NotoSans{CJK_FILE[lang]}-{name}.otf"), size)
    return ImageFont.truetype(INTER + {"semibold": "Inter-SemiBold.otf", "regular": "Inter-Regular.otf"}[weight], size)


def clipped(text, f, width):
    """`text` cut to `width` with an ellipsis, as a notification's title is."""
    if f.getlength(text) <= width:
        return text
    while text and f.getlength(text.rstrip() + "…") > width:
        text = text[:-1]
    return text.rstrip() + "…"


CLOSING, OPENING = set("。、，．：；！？）」』】)]}.,:;!?"), set("（「『【([{")


def wrapped(text, f, width, lines=2):
    """`text` in at most `lines` lines of `width`, the last cut with an ellipsis. Chinese and
    Japanese break between characters; other words, numbers and times stay whole."""
    tokens = []
    for token in re.findall(r"[\u2E80-\uFFFF]|[^\s\u2E80-\uFFFF]+|\s+", text):
        # Closing punctuation never starts a line, opening never ends one (kinsoku).
        if tokens and token[0] in CLOSING:
            tokens[-1] += token
        elif tokens and tokens[-1][-1] in OPENING and not token.isspace():
            tokens[-1] += token
        else:
            tokens.append(token)
    out, line = [], ""
    for n, token in enumerate(tokens):
        trial = line + token
        if f.getlength(trial.strip()) <= width or not line.strip():
            line = trial
            continue
        out.append(line.strip())
        if len(out) == lines - 1:
            return out + [clipped("".join(tokens[n:]).strip(), f, width)]
        line = token
    return out + [line.strip()]


def notification_stack(lang, width=1180):
    """A lock screen's top: the time, then Laterwise's notifications, newest first."""
    icon = Image.open(ICON).convert("RGBA").resize((120, 120), Image.LANCZOS)
    im = Image.new("L", icon.size, 0)
    ImageDraw.Draw(im).rounded_rectangle((0, 0, 119, 119), 28, fill=255)
    title_f, body_f, time_f = card_font(lang, "semibold", 60), card_font(lang, "regular", 56), card_font(lang, "regular", 44)
    cards = []
    inner = width - 60
    for title, body, when in NOTICES[lang]:
        text_x = 36 + 120 + 32
        tw = time_f.getlength(when)
        lines = wrapped(body, body_f, inner - text_x - 36)
        h = 46 + 76 + 70 * len(lines) + 44
        card = Image.new("RGBA", (inner, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(card)
        d.rounded_rectangle((0, 0, inner - 1, h - 1), 52, fill=(48, 46, 56, 236))
        card.paste(icon, (36, (h - 120) // 2), im)
        d.text((text_x, 46), clipped(title, title_f, inner - text_x - 36 - tw - 24), font=title_f, fill=(255, 255, 255), anchor="la")
        d.text((inner - 36, 52), when, font=time_f, fill=(172, 170, 182), anchor="ra")
        for i, line in enumerate(lines):
            d.text((text_x, 46 + 76 + 70 * i), line, font=body_f, fill=(236, 234, 242), anchor="la")
        cards.append(card)
    gap = 26
    clock_h = 300
    ph = max(2600, clock_h + sum(c.size[1] for c in cards) + gap * len(cards) + 400)
    panel = Image.new("RGB", (1, ph))
    for y in range(ph):
        t = y / (ph - 1)
        panel.putpixel((0, y), (int(18 + 46 * t), int(22 + 22 * t), int(46 + 48 * t)))
    panel = panel.resize((width, ph)).convert("RGBA")
    d = ImageDraw.Draw(panel)
    d.text((width // 2, 40), "9:41", font=ImageFont.truetype(INTER + "InterDisplay-Medium.otf", 210), fill=(240, 238, 248), anchor="ma")
    y = clock_h
    for card in cards:
        panel.alpha_composite(card, (30, y))
        y += card.size[1] + gap
    return panel


# The captures, by scene and language. A language without its own capture of a scene
# uses another's: Traditional Chinese the Simplified, then the English; every other
# language the English.
D = "iPhone/{}/v1_1_0/"
EN, ZH, TW, JA, DE, FR, ES = (D.format("English"), D.format("Chinese"), "iPhone/Traditional_Chinese/v_1_1_0/",
                              D.format("Japannese"), D.format("German"), D.format("French"), D.format("Spanish"))
SRC = {
    "reader": {"en": EN + "reader_offline_en_clean.PNG", "zh-Hans": ZH + "reader_offline_cn_clean.PNG",
               "zh-Hant": TW + "reader_tcn.PNG", "ja": JA + "reader_offline_jp_clean.PNG",
               "de": DE + "reader_offline_de_clean.PNG", "fr": FR + "reader_offline_fr_clean.PNG"},
    "safari": {"en": EN + "highlight_safari_en_clean.PNG", "zh-Hans": ZH + "add_highlight_in_safari_cn_clean.PNG",
               "zh-Hant": TW + "reader_highlight_tcn.PNG", "fr": FR + "highlight_in_safari_fr.PNG"},
    "math": {"en": EN + "reader_math_formulas_and_figure_en_clean.PNG", "zh-Hans": ZH + "add_highlight_in_reader_cn_clean.PNG",
             "fr": FR + "reader_math_formula_figure_fr.PNG"},
    "pdf": {"en": EN + "bookscan_pdf_en.PNG", "zh-Hans": ZH + "bookscan_pdf_cn.PNG", "zh-Hant": TW + "bookscan_pdf_tcn.PNG",
            "ja": JA + "bookscan_pdf_jp.PNG", "de": DE + "bookscan_pdf_de.PNG", "fr": FR + "bookscan_pdf_fr.PNG"},
    "markdown": {"en": EN + "booscan_markdown en.PNG", "zh-Hans": ZH + "bookscan_markdown_cn.PNG",
                 "zh-Hant": TW + "bookscan_markdown_tcn.PNG", "ja": JA + "booscan_markdown jp.PNG",
                 "de": DE + "bookscan_markdown_de.PNG", "fr": FR + "booscan_markdown fr.PNG"},
    "pagetext": {"en": EN + "bookscan_text_en.PNG", "zh-Hans": ZH + "bookscan_text_cn.PNG", "zh-Hant": TW + "bookscan_text_tcn.PNG",
                 "ja": JA + "bookscan_text_jp.PNG", "de": DE + "bookscan_text_de.PNG", "fr": FR + "bookscan_text_fr.PNG"},
    # Other languages: the English capture with the app's own localized notification text
    # (scripts/app_store/localize_price_drop.py).
    "drop": {"en": EN + "price_drop_$300_en_clean.PNG", "zh-Hans": ZH + "price_drop_zh-Hans.png",
             "zh-Hant": TW + "price_drop_zh-Hant.png", "ja": JA + "price_drop_ja.png", "de": DE + "price_drop_de.png",
             "fr": FR + "price_drop_fr.png", "es": ES + "price_drop_es.png"},
    "chart": {"en": EN + "price_chart_drop_$300_en_clean.PNG"},
    "stock": {"en": EN + "in_stock_notification_en.png", "zh-Hans": ZH + "in_stock_notification_zh-Hans.png",
              "zh-Hant": TW + "in_stock_notification_zh-Hant.png", "ja": JA + "in_stock_notification_ja.png",
              "de": DE + "in_stock_notification_de.png", "fr": FR + "in_stock_notification_fr.png",
              "es": ES + "in_stock_notification_es.png"},
    "compare": {"en": EN + "price_comparing_en.PNG", "zh-Hans": "iPhone/Chinese/Price_Compare_Chinese.PNG",
                "ja": JA + "price_comparing_jp_clean.PNG", "de": DE + "price_comparing_de_clean.PNG",
                "fr": FR + "price_comparing_fr_clean.PNG"},
    "watch": {"en": EN + "price_watch_setting_en.PNG", "ja": JA + "price_watch_setting_jp_clean.PNG",
              "de": DE + "price_watch_de_clean.PNG", "fr": FR + "price_watch_enable_fr_clean.PNG"},
    "widget": {"en": EN + "price_watch_widget_en_watching.png", "zh-Hans": ZH + "price_watch_widget_watching_zh-Hans.png",
               "zh-Hant": TW + "price_watch_widget_watching_zh-Hant.png", "ja": JA + "price_watch_widget_watching_ja.png",
               "de": DE + "price_watch_widget_watching_de.png", "fr": FR + "price_watch_widget_watching_fr.png",
               "es": ES + "price_watch_widget_watching_es.png"},
    "review": {"en": EN + "week_review_en_clean.PNG"},
    # Cut above the last row, a personal book group's.
    "later": {"en": ("iPhone/Later_List.PNG", (0, 0, 1206, 2540)), "zh-Hant": TW + "later_list_tcn.PNG"},
    "mac": {"en": "Mac/v1_1_0/macOS_reader_offline_clean.png"},
}


def source(scene, lang):
    options = SRC[scene]
    for key in ((lang, "zh-Hans", "en") if lang == "zh-Hant" else (lang, "en")):
        if key in options:
            return options[key]
    raise KeyError(scene)


# Each image: its layout, its scenes, and its caption (headline lines, subline) by
# language. Pro features say so.
IMAGES = {
    "anything": ("stack", [], {
        "en": ("Save anything.\nBack when it matters.", "Articles, deals (Pro), trips, book pages. No account."),
        "zh-Hans": ("什么都能存\n该用的时候，它会提醒你", "文章、降价提醒（Pro）、行程、书页，无需账号"),
        "zh-Hant": ("什麼都能存\n該用的時候，它會提醒你", "文章、降價提醒（Pro）、行程、書頁，無需帳號"),
        "ja": ("なんでも保存。\n必要なときに知らせます。", "記事、値下がり通知（Pro）、旅行、本。アカウント不要"),
        "de": ("Alles speichern.\nZurück, wenn es zählt.", "Artikel, Preisalarme (Pro), Reisen, Bücher. Ohne Konto."),
        "fr": ("Gardez tout.\nIl revient au bon moment.", "Articles, alertes prix (Pro), voyages, livres. Sans compte."),
        "es": ("Guárdalo todo.\nVuelve cuando importa.", "Artículos, alertas de precio (Pro), viajes, libros. Sin cuenta."),
    }),
    "offline": ("single", ["reader"], {
        "en": ("No signal?\nStill reading.", "Saved articles open offline, ad-free."),
        "zh-Hans": ("没信号？\n照样读", "保存的文章离线打开，无广告"),
        "zh-Hant": ("沒訊號？\n照樣讀", "儲存的文章離線打開，無廣告"),
        "ja": ("電波がなくても、\n読める。", "保存した記事はオフラインで、広告なし"),
        "de": ("Kein Netz?\nTrotzdem lesen.", "Gesicherte Artikel offline, ohne Werbung."),
        "fr": ("Pas de réseau ?\nOn lit quand même.", "Vos articles hors ligne, sans pub."),
        "es": ("¿Sin cobertura?\nSigue leyendo.", "Tus artículos sin conexión, sin anuncios."),
    }),
    "highlight": ("single", ["safari"], {
        "en": ("Highlight once.\nFind it everywhere.", "In the Reader, and on the page in Safari (Pro)."),
        "zh-Hans": ("划一次重点\n处处都在", "阅读器里，也在 Safari 页面上（Pro）"),
        "zh-Hant": ("標記一次\n處處都在", "閱讀器裡，也在 Safari 頁面上（Pro）"),
        "ja": ("一度のハイライトを\nどこでも", "リーダーにも Safari のページにも（Pro）"),
        "de": ("Einmal markieren.\nÜberall finden.", "Im Reader und auf der Seite in Safari (Pro)."),
        "fr": ("Surlignez une fois,\nretrouvez partout.", "Dans le lecteur et dans Safari (Pro)."),
        "es": ("Resalta una vez.\nEncuéntralo siempre.", "En el lector y en la página en Safari (Pro)."),
    }),
    "also": ("notes", ["drop", "stock", "pdf"], {
        "en": ("Also: price drops,\nrestocks, book scans.", "Price and stock alerts with Pro."),
        "zh-Hans": ("还能：降价、补货\n书页扫描", "降价与补货提醒需 Pro"),
        "zh-Hant": ("還能：降價、補貨\n書頁掃描", "降價與補貨通知需 Pro"),
        "ja": ("さらに：値下がり・再入荷\n本のスキャン", "価格と在庫の通知は Pro"),
        "de": ("Dazu: Preise,\nVerfügbarkeit, Buchseiten.", "Preis- und Verfügbarkeitsalarm mit Pro."),
        "fr": ("Et aussi : prix,\nretours en stock, livres.", "Alertes prix et stock avec Pro."),
        "es": ("Y además: precios,\nreposiciones, libros.", "Alertas de precio y stock con Pro."),
    }),
    "papers": ("single", ["math"], {
        "en": ("Made for papers.\nFormulas included.", "Equations, figures and tables at any size."),
        "zh-Hans": ("论文也好读\n公式清清楚楚", "公式、编号公式与图表，任意字号"),
        "zh-Hant": ("論文也好讀\n公式清清楚楚", "公式、編號公式與圖表，任意字級"),
        "ja": ("論文も読みやすく\n数式もきれいに", "数式・番号付きの式・図をどのサイズでも"),
        "de": ("Gemacht für Papers.\nMit Formeln.", "Gleichungen und Abbildungen in jeder Größe."),
        "fr": ("Fait pour la science.\nFormules comprises.", "Équations et figures, à toute taille."),
        "es": ("Hecho para papers.\nCon fórmulas.", "Ecuaciones y figuras a cualquier tamaño."),
    }),
    "book": ("pair", ["pdf", "markdown"], {
        "en": ("Book pages →\nclean PDF or Markdown.", "Searchable text, ready for your notes."),
        "zh-Hans": ("书页变成\n干净的 PDF 或 Markdown", "文字可搜索，直接进笔记"),
        "zh-Hant": ("書頁變成\n乾淨的 PDF 或 Markdown", "文字可搜尋，直接進筆記"),
        "ja": ("本のページを\nPDF や Markdown に", "検索できるテキストをメモへ"),
        "de": ("Buchseiten als\nPDF oder Markdown.", "Durchsuchbarer Text für deine Notizen."),
        "fr": ("Pages de livre\nen PDF ou Markdown.", "Un texte cherchable pour vos notes."),
        "es": ("Páginas de libro\nen PDF o Markdown.", "Texto buscable para tus notas."),
    }),
    "cheaper": ("pair", ["chart", "stock"], {
        "en": ("Know when it's cheaper.\nOr back.", "Price drop and back-in-stock alerts (Pro)."),
        "zh-Hans": ("降价或补货\n第一时间知道", "降价与补货提醒（Pro）"),
        "zh-Hant": ("降價或補貨\n第一時間知道", "降價與補貨通知（Pro）"),
        "ja": ("値下がりも再入荷も\nすぐわかる", "値下がり・再入荷通知（Pro）"),
        "de": ("Günstiger?\nOder wieder da? Du weißt es.", "Preis- und Verfügbarkeitsalarm (Pro)."),
        "fr": ("Moins cher ?\nDe retour ? Vous le savez.", "Alertes prix et stock (Pro)."),
        "es": ("Sabrás cuándo baja.\nO cuándo vuelve.", "Alertas de precio y stock (Pro)."),
    }),
    "compare": ("single", ["compare"], {
        "en": ("Same product,\nevery shop.", "Cheapest first (Pro)."),
        "zh-Hans": ("同一商品\n各家比价", "最便宜的排在最前（Pro）"),
        "zh-Hant": ("同一商品\n各家比價", "最便宜的排最前（Pro）"),
        "ja": ("同じ商品を\nショップごとに比較", "いちばん安い順（Pro）"),
        "de": ("Ein Produkt,\nalle Shops.", "Günstigster zuerst (Pro)."),
        "fr": ("Un produit,\ntoutes les boutiques.", "Le moins cher en premier (Pro)."),
        "es": ("Un producto,\ntodas las tiendas.", "El más barato primero (Pro)."),
    }),
    "widget": ("widget", ["widget"], {
        "en": ("Today's prices\nat a glance.", "The Watching widget (Pro)."),
        "zh-Hans": ("今天的价格\n一眼看到", "“追踪中”小组件（Pro）"),
        "zh-Hant": ("今天的價格\n一眼看到", "「追蹤中」小工具（Pro）"),
        "ja": ("今日の価格が\nひと目で", "「チェック中」ウィジェット（Pro）"),
        "de": ("Heutige Preise\nauf einen Blick.", "Das Widget „Beobachtet“ (Pro)."),
        "fr": ("Les prix du jour\nd'un coup d'œil.", "Le widget Suivi (Pro)."),
        "es": ("Los precios de hoy\nde un vistazo.", "El widget En seguimiento (Pro)."),
    }),
    "comeback": ("single", ["review"], {
        "en": ("It comes back\nwhen it matters.", "Reminders and a Weekly Review."),
        "zh-Hans": ("该用的时候\n它会回来", "提醒与每周回顾"),
        "zh-Hant": ("該用的時候\n它會回來", "提醒與每週回顧"),
        "ja": ("必要なときに\n戻ってくる", "リマインダーと週次レビュー"),
        "de": ("Kommt wieder,\nwenn's zählt.", "Erinnerungen und Wochenrückblick."),
        "fr": ("Revient\nau bon moment.", "Rappels et revue hebdomadaire."),
        "es": ("Vuelve\ncuando importa.", "Recordatorios y revisión semanal."),
    }),
    "yours": ("devices", ["mac", "later"], {
        "en": ("Yours alone.\nOn iPhone, iPad and Mac.", "No account, no servers. Synced with iCloud."),
        "zh-Hans": ("只属于你\niPhone、iPad、Mac 通用", "无账号、无服务器，iCloud 同步"),
        "zh-Hant": ("只屬於你\niPhone、iPad、Mac 通用", "無帳號、無伺服器，iCloud 同步"),
        "ja": ("あなただけのもの\niPhone・iPad・Mac で", "アカウントもサーバーもなし。iCloud で同期"),
        "de": ("Nur deins.\nAuf iPhone, iPad und Mac.", "Kein Konto, keine Server. Sync über iCloud."),
        "fr": ("Rien qu'à vous.\nSur iPhone, iPad et Mac.", "Ni compte ni serveur. Synchro iCloud."),
        "es": ("Solo tuyo.\nEn iPhone, iPad y Mac.", "Sin cuenta ni servidores. Con iCloud."),
    }),
    "later": ("single", ["later"], {
        "en": ("Everything you saved,\nin one calm list.", "Share from Safari or any app."),
        "zh-Hans": ("所有保存\n都在一个清单里", "从 Safari 或任意 App 分享即可"),
        "zh-Hant": ("所有儲存\n都在一個清單裡", "從 Safari 或任何 App 分享即可"),
        "ja": ("保存したものを\nひとつのリストに", "Safari やどのアプリからでも共有"),
        "de": ("Alles Gesicherte\nin einer ruhigen Liste.", "Teilen aus Safari oder jeder App."),
        "fr": ("Tout ce que vous gardez,\ndans une seule liste.", "Partagez depuis Safari ou toute app."),
        "es": ("Todo lo que guardas,\nen una sola lista.", "Comparte desde Safari o cualquier app."),
    }),
    # The custom product pages' own openers.
    "alerts": ("notes", ["drop", "stock", "widget"], {
        "en": ("Cheaper or back in stock?\nYou'll know first.", "From any shop. Alerts with Pro."),
        "zh-Hans": ("降价还是补货？\n你第一个知道", "任意店铺都行，提醒需 Pro"),
        "zh-Hant": ("降價還是補貨？\n你第一個知道", "任何商店都行，通知需 Pro"),
        "ja": ("値下がりも再入荷も\nいち早くお知らせ", "どのショップでも。通知は Pro"),
        "de": ("Günstiger oder wieder da?\nDu erfährst es zuerst.", "Aus jedem Shop. Alarme mit Pro."),
        "fr": ("Moins cher ou de retour ?\nVous le saurez d'abord.", "Toutes boutiques. Alertes avec Pro."),
        "es": ("¿Más barato o de vuelta?\nSerás el primero.", "De cualquier tienda. Avisos con Pro."),
    }),
    "history": ("single", ["chart"], {
        "en": ("Every price change.\nBuy at the right time.", "Your own price history, checked daily (Pro)."),
        "zh-Hans": ("每次价格变化\n都看得见", "自己的价格历史，每天检查（Pro）"),
        "zh-Hant": ("每次價格變化\n都看得見", "自己的價格紀錄，每天檢查（Pro）"),
        "ja": ("価格の変化を記録\n買い時がわかる", "毎日チェックする価格履歴（Pro）"),
        "de": ("Jede Preisänderung.\nZur rechten Zeit kaufen.", "Dein Preisverlauf, täglich geprüft (Pro)."),
        "fr": ("Chaque prix suivi.\nAchetez au bon moment.", "Votre historique, vérifié chaque jour (Pro)."),
        "es": ("Cada cambio de precio.\nCompra en el momento justo.", "Tu historial, revisado a diario (Pro)."),
    }),
    "anyshop": ("single", ["watch"], {
        "en": ("Save it from any shop.\nWe watch the price.", "Daily or weekly checks (Pro)."),
        "zh-Hans": ("任意店铺一键保存\n价格交给我们盯", "每天或每周检查（Pro）"),
        "zh-Hant": ("任何商店一鍵儲存\n價格交給我們盯", "每天或每週檢查（Pro）"),
        "ja": ("どのショップからでも保存\n価格はおまかせ", "毎日または毎週チェック（Pro）"),
        "de": ("Aus jedem Shop sichern.\nWir prüfen den Preis.", "Täglich oder wöchentlich geprüft (Pro)."),
        "fr": ("Enregistrez partout.\nOn surveille le prix.", "Vérifié chaque jour ou semaine (Pro)."),
        "es": ("Desde cualquier tienda.\nVigilamos el precio.", "Revisión diaria o semanal (Pro)."),
    }),
    "dropalert": ("notes", ["drop", "stock", "widget"], {
        "en": ("Price dropped?\nYou'll know.", "Price and back-in-stock alerts (Pro)."),
        "zh-Hans": ("降价了？\n马上知道", "降价与补货提醒（Pro）"),
        "zh-Hant": ("降價了？\n馬上知道", "降價與補貨通知（Pro）"),
        "ja": ("値下がりしたら\nすぐにわかる", "値下がり・再入荷の通知（Pro）"),
        "de": ("Preis gefallen?\nDu erfährst es.", "Preis- und Verfügbarkeitsalarm (Pro)."),
        "fr": ("Le prix a baissé ?\nVous le saurez.", "Alertes prix et retour en stock (Pro)."),
        "es": ("¿Bajó el precio?\nTe enterarás.", "Avisos de precio y reposición (Pro)."),
    }),
    "scanpdf": ("single", ["pdf"], {
        "en": ("Scan a book page.\nGet a clean PDF.", "Straight lines, no shadows, real text."),
        "zh-Hans": ("扫描书页\n得到干净的 PDF", "版面整洁，没有阴影，文字可选"),
        "zh-Hant": ("掃描書頁\n得到乾淨的 PDF", "版面整潔，沒有陰影，文字可選"),
        "ja": ("本のページをスキャン\nきれいな PDF に", "影のない整った紙面、選べるテキスト"),
        "de": ("Buchseite scannen.\nSauberes PDF erhalten.", "Gerade Zeilen, keine Schatten, echter Text."),
        "fr": ("Scannez une page.\nObtenez un PDF net.", "Lignes droites, sans ombres, vrai texte."),
        "es": ("Escanea una página.\nObtén un PDF limpio.", "Líneas rectas, sin sombras, texto real."),
    }),
    "scanmd": ("single", ["markdown"], {
        "en": ("Or Markdown,\nready for your notes.", "Headings and page numbers kept."),
        "zh-Hans": ("也能导出 Markdown\n直接放进笔记", "保留标题和页码"),
        "zh-Hant": ("也能輸出 Markdown\n直接放進筆記", "保留標題和頁碼"),
        "ja": ("Markdown にも\nそのままメモへ", "見出しとページ番号つき"),
        "de": ("Oder Markdown,\nbereit für deine Notizen.", "Mit Überschriften und Seitenzahlen."),
        "fr": ("Ou en Markdown,\nprêt pour vos notes.", "Titres et numéros de page conservés."),
        "es": ("O en Markdown,\nlisto para tus notas.", "Con títulos y números de página."),
    }),
    "scantext": ("single", ["pagetext"], {
        "en": ("Every word\nsearchable.", "Find a line from any book you scanned."),
        "zh-Hans": ("每个字\n都能搜索", "扫过的书，一句话就能找到"),
        "zh-Hant": ("每個字\n都能搜尋", "掃過的書，一句話就能找到"),
        "ja": ("すべての文字を\n検索できる", "スキャンした本の一文をすぐ見つける"),
        "de": ("Jedes Wort\ndurchsuchbar.", "Finde jede Zeile aus gescannten Büchern."),
        "fr": ("Chaque mot\ncherchable.", "Retrouvez une ligne de vos livres scannés."),
        "es": ("Cada palabra,\nbuscable.", "Encuentra una frase de tus libros escaneados."),
    }),
}

# The pages, in upload order. The default page leads with reading; each custom page
# with what its searches ask for, then the rest of the app.
PAGES = {
    # The first shot shows what no single competitor covers: everything Laterwise brings
    # back, as its own notifications. With a preview (the offline Reader), a search result
    # shows the preview and shots 1-2, so the Reader shot comes third, not twice in a row.
    "default": ["anything", "highlight", "offline", "papers", "book", "cheaper", "compare", "widget", "yours"],
    "read_later": ["offline", "highlight", "papers", "book", "comeback", "cheaper", "yours"],
    "price_tracker": ["alerts", "history", "anyshop", "compare", "offline", "yours"],
    "compare_prices": ["compare", "anyshop", "dropalert", "widget", "offline", "yours"],
    "book_scan": ["scanpdf", "scanmd", "scantext", "offline", "highlight", "papers", "yours"],
}


ICON = os.path.join(HERE, "..", "..", "App", "Shared", "Assets.xcassets", "AppIcon.appiconset", "AppIcon-iOS.png")


def search_result(lang, firsts, width=W, shots=3):
    """How a search result shows the page: icon, name, subtitle, Get, and its first
    screenshots (three portrait, or one landscape), at the size a 6.9" iPhone draws
    them (in points x3), or at `width` for the iPhone Duo's displays."""
    import importlib.util
    spec = importlib.util.spec_from_file_location("meta", os.path.join(HERE, "meta.py"))
    meta = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(meta)
    name, subtitle = meta.L[lang]["name"], meta.L[lang]["subtitle"]
    firsts = firsts[:shots]
    shot_w = (width - 2 * 48 - (shots - 1) * 24) // shots
    shot_h = round(firsts[0].size[1] * shot_w / firsts[0].size[0])
    img = Image.new("RGB", (width, 300 + shot_h + 60), "white")
    right = width - 48
    draw = ImageDraw.Draw(img)
    icon = Image.open(ICON).convert("RGBA").resize((192, 192), Image.LANCZOS)
    mask = Image.new("L", icon.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 191, 191), 44, fill=255)
    img.paste(icon, (48, 60), mask)
    ImageDraw.Draw(img).rounded_rectangle((48, 60, 239, 251), 44, outline=(0, 0, 0, 40), width=2)
    title = fitted(lang, True, 52, [name], right - 228 - 276 - 24)
    sub = fitted(lang, False, 42, [subtitle], right - 228 - 276 - 24)
    draw.text((276, 96), name, font=title, fill=INK)
    draw.text((276, 170), subtitle, font=sub, fill=GREY)
    get = font("en", True, 44)
    draw.rounded_rectangle((right - 180, 120, right, 200), 40, fill=(238, 238, 242))
    draw.text((right - 90, 160), "Get" if lang == "en" else {"zh-Hans": "获取", "zh-Hant": "取得", "ja": "入手",
              "de": "Laden", "fr": "Obtenir", "es": "Obtener"}[lang], font=font(lang, True, 40) if lang in CJK_FILE else get,
              fill=(0, 122, 255), anchor="mm")
    x, gap = 48, 24
    for shot in firsts:
        small = shot.resize((shot_w, shot_h), Image.LANCZOS)
        m = Image.new("L", small.size, 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, shot_w - 1, shot_h - 1), 36, fill=255)
        img.paste(small, (x, 300), m)
        x += shot_w + gap
    return img


# The iOS product page's own art: the header (21:9, 3840x1646) and the search results
# image (3:2, 3840x2560), reading first, as the screenshots.
ART = {
    "en": ("Read later. Even offline.", "Highlights · Price alerts (Pro) · Book scans"),
    "zh-Hans": ("稍后阅读，离线也能读", "高亮 · 降价提醒（Pro）· 书页扫描"),
    "zh-Hant": ("稍後閱讀，離線也能讀", "重點標記 · 降價通知（Pro）· 書頁掃描"),
    "ja": ("あとで読む。オフラインでも。", "ハイライト・値下がり通知（Pro）・本のスキャン"),
    "de": ("Später lesen. Auch offline.", "Markieren · Preisalarm (Pro) · Buchseiten scannen"),
    "fr": ("Lire plus tard. Même hors ligne.", "Surlignage · Alertes prix (Pro) · Livres scannés"),
    "es": ("Leer después. Incluso sin conexión.", "Resaltados · Alertas de precio (Pro) · Libros"),
}


# Apple's creative-asset specs: the product page header is a 3840x1646 PNG and the search
# result art 3:2 (3840x2560 here), neither with transparency. Only a centred safe area is
# sure to show on every device, so the phrase and the screens sit inside it and the rest of
# the canvas carries only the background. Boxes are (x, y, width, height).
HEADER_SIZE, HEADER_SAFE = (3840, 1646), (1097, 493, 1646, 661)
SEARCH_SIZE, SEARCH_SAFE = (3840, 2560), (836, 765, 2168, 1030)
MARGIN = 24  # inside the safe area, so shadows and antialiasing stay in it too


def phrase_lines(lang):
    """The phrase in two lines, broken after its first sentence or comma."""
    phrase = ART[lang][0]
    for mark in (". ", "。", "，"):
        i = phrase.find(mark)
        if 0 < i < len(phrase) - len(mark):
            return [phrase[:i + len(mark)].strip(), phrase[i + len(mark):].strip()]
    return [phrase]


def feature_lines(lang):
    line = ART[lang][1]
    return [part.strip() for part in line.replace("・", "·").split("·") if part.strip()]


def backdrop(size, safe):
    """A warm gradient with soft coral glows across the middle band."""
    w, h = size
    x, y, sw, sh = safe
    img = gradient(w, h)
    wash = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(wash)
    d.ellipse((-w * 0.25, y - sh * 0.9, w * 0.55, y + sh * 1.9), fill=CORAL + (40,))
    d.ellipse((w * 0.5, y - sh * 0.6, w * 1.25, y + sh * 1.6), fill=(246, 150, 110, 46))
    img.alpha_composite(wash.filter(ImageFilter.GaussianBlur(sh * 0.45)))
    return img


def decor(img, creative, lang, items):
    """Phones outside the safe area, for atmosphere only: each (scene, centre x, centre y,
    height, angle, opacity). Nothing in them is needed to understand the art."""
    for scene, cx, cy, height, angle, alpha in items:
        shot = capture(source(scene, lang))
        if shot.size[0] > shot.size[1]:
            continue
        phone = creative.phone(shot, height)
        if alpha < 1:  # misted towards the background, not see-through
            a = phone.getchannel("A")
            mist = Image.new("RGBA", phone.size, TOP + (255,))
            phone = Image.blend(mist, phone, alpha)
            phone.putalpha(a)
        phone = phone.rotate(angle, resample=Image.BICUBIC, expand=True)
        img.alpha_composite(phone, (round(cx - phone.size[0] / 2), round(cy - phone.size[1] / 2)))


def text_block(img, lang, x, y, h, width, heads, extras=(), head_size=150, extra_size=66):
    """Headline lines (ink, then coral) and smaller grey lines, as a block centred in
    [y, y + h], within `width`."""
    draw = ImageDraw.Draw(img)
    head = fitted(lang, True, head_size, heads, width)
    extra = fitted(lang, False, extra_size, list(extras), width) if extras else None
    step = 1.28 if lang in CJK_FILE else 1.16
    lines = [(t, head, INK if i == 0 and len(heads) > 1 else CORAL, int(head.size * step)) for i, t in enumerate(heads)]
    if extras:
        lines[-1] = lines[-1][:3] + (int(head.size * step) + int(extra.size * 0.7),)
        lines += [(t, extra, GREY, int(extra.size * 1.45)) for t in extras]
    total = sum(gap for *_, gap in lines) - (lines[-1][3] - lines[-1][1].size)
    top = y + (h - total) / 2
    for text, f, colour, gap in lines:
        draw.text((x, top), text, font=f, fill=colour, anchor="la")
        top += gap
    assert top - gap + f.size <= y + h + 4, ("text runs out of the safe area", lang)


def art(lang, kind):
    """The header (3840x1646) and search art (3840x2560) for iPhone. The phrase and the
    Reader phone (with, in the search art, two more phones) are inside Apple's safe area;
    phones fading outwards fill the rest for atmosphere."""
    sys.path.insert(0, HERE)
    import creative
    shots = {scene: Image.open(os.path.join(ROOT, source(scene, lang))).convert("RGB") for scene in ("safari", "reader", "stock")}
    if kind == "header":
        img = backdrop(HEADER_SIZE, HEADER_SAFE)
        x, y, w, h = HEADER_SAFE
        cy = y + h / 2
        decor(img, creative, lang, [
            ("later", 230, cy + 30, 540, 0, 0.55), ("pdf", 650, cy - 10, 600, 0, 0.8),
            ("compare", 3610, cy + 30, 540, 0, 0.55), ("math", 3190, cy - 10, 600, 0, 0.8)])
        ph = h - 2 * MARGIN
        phone = creative.phone(shots["reader"], ph)
        pw = phone.size[0] - 2 * (ph // 10)
        creative.place(img, phone, x + w - MARGIN - pw / 2, y + MARGIN - ph // 10)
        text_block(img, lang, x + MARGIN, y + MARGIN, ph, w - pw - 3 * MARGIN - 50, phrase_lines(lang), head_size=200)
        return img.convert("RGB")
    img = backdrop(SEARCH_SIZE, SEARCH_SAFE)
    x, y, w, h = SEARCH_SAFE
    cy = y + h / 2
    decor(img, creative, lang, [
        ("later", 200, cy + 50, 840, 0, 0.55), ("pdf", 570, cy - 20, 920, 0, 0.8),
        ("compare", 3640, cy + 50, 840, 0, 0.55), ("math", 3270, cy - 20, 920, 0, 0.8)])
    mid_h, side_h, spread, area = 980, 860, 380, 1170
    centre = x + w - MARGIN - area / 2
    for scene, cx, ph in (("safari", centre - spread, side_h), ("stock", centre + spread, side_h), ("reader", centre, mid_h)):
        creative.place(img, creative.phone(shots[scene], ph), cx, y + (h - ph) / 2 - ph // 10)
    text_block(img, lang, x + MARGIN, y + MARGIN, h - 2 * MARGIN, w - area - 2 * MARGIN - 50, phrase_lines(lang),
               feature_lines(lang), head_size=170, extra_size=72)
    return img.convert("RGB")


def gradient(w, h):
    grad = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / (h - 1)
        grad.putpixel((0, y), tuple(int(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3)))
    return grad.resize((w, h)).convert("RGBA")


def duo_art(lang, kind):
    """The header and search art with iPhone Duo: the phrase beside the opened Reader on
    the inner display, inside Apple's safe area."""
    inner = device_source(DUO_INNER_SRC, "offline", lang)
    size, safe = (HEADER_SIZE, HEADER_SAFE) if kind == "header" else (SEARCH_SIZE, SEARCH_SAFE)
    img = backdrop(size, safe)
    x, y, w, h = safe
    sys.path.insert(0, HERE)
    import creative
    cy, big = y + h / 2, kind != "header"
    decor(img, creative, lang, [
        ("later", 200 if big else 230, cy + 30, 840 if big else 540, 0, 0.55),
        ("pdf", 570 if big else 650, cy - 10, 920 if big else 600, 0, 0.8),
        ("compare", 3640 if big else 3610, cy + 30, 840 if big else 540, 0, 0.55),
        ("math", 3270 if big else 3190, cy - 10, 920 if big else 600, 0, 0.8)])
    shot = Image.open(os.path.join(ROOT, inner if isinstance(inner, str) else inner[0]))
    ratio = shot.size[0] / shot.size[1]
    sh = 540 if kind == "header" else 800  # leaves the phrase room beside the wide screen
    sw = round(sh * ratio)
    place(img, screen(inner, sw, 40 if kind == "header" else 52), x + w - MARGIN - sw / 2, y + (h - sh) / 2)
    if kind == "header":
        text_block(img, lang, x + MARGIN, y + MARGIN, h - 2 * MARGIN, w - sw - 3 * MARGIN - 40, phrase_lines(lang), head_size=170)
    else:
        text_block(img, lang, x + MARGIN, y + MARGIN, h - 2 * MARGIN, w - sw - 3 * MARGIN - 40, phrase_lines(lang),
                   feature_lines(lang), head_size=150, extra_size=64)
    return img.convert("RGB")


# iPad 13" and Mac: the default page's set, from their own captures. A scene without a
# capture in the language uses the English one (Traditional Chinese the Simplified
# first); a scene with neither is left out of that language's set. Item views that show
# a paper's Author row, and Mac sidebars that show personal groups, aren't used: the
# Mac comparison is cut to its content pane.
IP = "ipad/{}/v1_1_0/"
IP_EN, IP_FR, IP_JA = IP.format("English"), IP.format("Franch"), IP.format("Japanese")
IP_DE = "ipad/German/"  # uploaded without a v1_1_0 folder; its Later list and item view show a paper's author
MAC = "Mac/v1_1_0/"
IPAD_SRC = {
    "offline": {"en": IP_EN + "Reader_Offline_En.png", "fr": IP_FR + "ipad_reader_fr.png", "ja": IP_JA + "Reader_Offline_JP.png",
                "de": IP_DE + "Read_offline_de.png"},
    # Safari's own page: under the status bar there's no app text, so it serves English too.
    "highlight": {"en": (IP_JA + "Safari_Highlight_JP.png", (0, 70, 2064, 2752)), "fr": IP_FR + "highlight_reader.png",
                  "ja": (IP_JA + "Safari_Highlight_JP.png", (0, 70, 2064, 2752))},
    "papers": {"ja": IP_JA + "Reader_New_highlight_jp.png", "de": IP_DE + "Reader_highlight_de.png"},
    "compare": {"en": IP_EN + "Price_Comparing_En.png", "fr": IP_FR + "Price_Comparing_Fr.png", "ja": IP_JA + "Price_Comparing_JP.png",
                "de": IP_DE + "Price_Comparing_De.png"},
    "anyshop": {"en": IP_EN + "Price_track_enable_en.png", "fr": IP_FR + "Price_Tracker_Fr.png", "ja": IP_JA + "Price_Tracker_JP.png",
                "de": IP_DE + "Price_Tracker_de.png"},
    "later": {"fr": IP_FR + "LaterList_Fr.png"},
    "scanpdf": {"en": IP_EN + "ipad_bookscan_pdf_en.png", "fr": IP_FR + "ipad_bookscan_pdf_2_fr.png",
                "de": IP_DE + "ipad_bookscan_pdf_de.png", "ja": IP_JA + "ipad_bookscan_pdf_jp.png"},
    # Markdown in Files runs the full width in small type: its top-left quarter, zoomed, reads.
    "scanmd": {lang: (path, (0, 0, 1032, 1376)) for lang, path in (
        ("en", IP_EN + "ipad_bookscan_markdown_en.png"), ("fr", IP_FR + "ipad_bookscan_markdown_fr.png"),
        ("de", IP_DE + "ipad_bookscan_markdown_de.png"), ("ja", IP_JA + "ipad_bookscan_markdown_jp.png"))},
    # The item's price chart, captured in English only.
    "history": {"en": IP_EN + "ipad_price_drop_en.png"},
}
IPAD_SRC["book"] = IPAD_SRC["scanpdf"]  # the Read later page's book shot: the clean PDF
IPAD_SRC["highlight"]["de"] = IPAD_SRC["highlight"]["en"]  # Safari's page, no app text
MAC_TOP = 66  # the menu bar


def mac(path, left=0):
    return (path, (left, MAC_TOP, 3456, 2234))


MAC_SRC = {
    "offline": {"en": mac(MAC + "macOS_reader_offline_clean.png"), "zh-Hans": mac(MAC + "Chinese/Reader_offline_cn.png"),
                "fr": mac(MAC + "French/reader_offline_fr.png"), "de": mac(MAC + "German/reader_offline.png"),
                "ja": mac(MAC + "Japanese/reader_offline_jp.png")},
    "highlight": {"en": mac(MAC + "macOS_Safari_set_highlight.png"), "zh-Hans": mac(MAC + "Chinese/Safari_highlight_cn.png"),
                  "fr": mac(MAC + "French/Highlight_in_Safari.png"), "de": mac(MAC + "German/highlight_in_safari_de.png"),
                  "ja": mac(MAC + "Japanese/highlight_in_safari_jp.png")},
    "papers": {"en": mac(MAC + "mac_reader_highligh.png"), "zh-Hans": mac(MAC + "Chinese/Reader_math_formula_figure_cn.png"),
               "fr": mac(MAC + "French/reader_math_formula_figure_fr.png"),
               "de": mac(MAC + "German/reader_math_formula_figure_de.png"),
               "ja": mac(MAC + "Japanese/reader_math_formular_figure_jp.png")},
    "compare": {"en": mac(MAC + "mac_price_comparing.png", 650), "fr": mac(MAC + "French/price_comparing_fr.png", 650),
                "de": mac(MAC + "German/price_comparing_de.png", 650), "ja": mac(MAC + "Japanese/price_comparing_jp.png", 650)},
    "history": {"en": mac(MAC + "mac_price_tracker.png"), "ja": mac(MAC + "Japanese/mac_price_tracker_jp.png")},
}
# iPhone Duo: the outer display (portrait, 1398x2034) and the inner one (2853x2007, shown
# landscape, as it was captured). Lists and item views that show a paper's author aren't
# used, nor Reader shots of arXiv's numbered lists (their numbers show twice until 1.1.1).
DUO = "iPhone_Duo/"
DUO_EN, DUO_CN, DUO_TCN = DUO + "English/", DUO + "Chinese/v1_1_0/", DUO + "Traditional_Chinese/v1_1_0/"
DUO_JA, DUO_DE, DUO_FR = DUO + "Japanese/v1_1_0/", DUO + "German/v1_1_0/", DUO + "French/v1_1_0/"
DUO_OUTER_SRC = {
    "offline": {"en": DUO_EN + "reader_outside_en.png", "zh-Hans": DUO_CN + "reader_out_cn.png",
                "zh-Hant": DUO_TCN + "reader_out_tcn.png", "ja": DUO_JA + "reader_out_jp.png",
                "de": DUO_DE + "Reader_out_de.png", "fr": DUO_FR + "Reader_out_fr.png"},
    "papers": {"en": DUO_EN + "reader_math_formula_figure_out_en.png", "zh-Hant": DUO_TCN + "reader_math_formula_figure_out_tcn.png",
               "ja": DUO_JA + "reader_math_formula_figure_out_jp.png", "de": DUO_DE + "reader_math_formula_figure_out_de.png",
               "fr": DUO_FR + "Reader_math_formula_figure_out_fr.png"},
    "compare": {"en": DUO_EN + "outside_price_comparing_en.png", "ja": DUO_JA + "price_comparing_out_jp.png",
                "de": DUO_DE + "Price_comparing_out_de.png", "fr": DUO_FR + "price_comparing_out_fr.png"},
    "later": {"en": DUO_EN + "Later_list_1_out_en.png", "de": DUO_DE + "Later_list_out_de.png"},
    # Only the German capture shows the price chart; no other language falls back to it.
    "history": {"de": DUO_DE + "Price_watch_out_de.png"},
    "scanpdf": {"en": DUO_EN + "bookscan_pdf_out_en.png", "fr": DUO_FR + "bookscan_pdf_out_fr.png",
                "de": DUO_DE + "bookscan_pdf_out.de.png", "ja": DUO_JA + "bookscan_pdf_out_jp.png"},
    "scanmd": {"en": DUO_EN + "bookscan_markdown_out_en.png", "fr": DUO_FR + "bookscan_markdown_out_fr.png",
               "de": DUO_DE + "bookscan_markdown_out.de.png", "ja": DUO_JA + "bookscan_markdown_out_jp.png"},
}
DUO_OUTER_SRC["book"] = DUO_OUTER_SRC["scanpdf"]
DUO_INNER_SRC = {
    "offline": {"en": DUO_EN + "reader_en.png", "zh-Hans": DUO_CN + "reader_cn.png", "zh-Hant": DUO_TCN + "reader_tcn.png",
                "ja": DUO_JA + "reader_jp.png", "de": DUO_DE + "Reader_de.png", "fr": DUO_FR + "Reader_fr.png"},
    "papers": {"en": DUO_EN + "reader_math_formular_figure_en.png", "zh-Hant": DUO_TCN + "reader_math_formula_figure_tcn.png",
               "ja": DUO_JA + "reader_math_formula_figure_jp.png", "de": DUO_DE + "reader_math_formula_figure_de.png",
               "fr": DUO_FR + "Reader_math_formula_figure_fr.png"},
    "compare": {"en": DUO_EN + "price_comparing_en.png", "ja": DUO_JA + "price_comparing_jp.png",
                "de": DUO_DE + "Price_comparing_de.png", "fr": DUO_FR + "price_comparing_fr.png"},
    # The German capture shows the price chart; the others show the daily or weekly checks.
    # A None stops the fallback to English, so no set shows both.
    "history": {"de": DUO_DE + "Price_watch_de.png"},
    "anyshop": {"en": DUO_EN + "price_watching_en.png", "ja": DUO_JA + "price_watch_jp.png",
                "fr": DUO_FR + "price_watch_fr.png", "de": None},
    "later": {"en": DUO_EN + "Later_list_1_en.png", "de": DUO_DE + "Later_list_de.png"},
    "scanpdf": {"en": DUO_EN + "bookscan_pdf_en.png", "fr": DUO_FR + "bookscan_pdf_fr.png",
                "de": DUO_DE + "bookscan_pdf_de.png", "ja": DUO_JA + "bookscan_pdf_jp.png"},
    "scanmd": {"en": DUO_EN + "bookscan_markdown_en.png", "fr": DUO_FR + "bookscan_markdown_fr.png",
               "de": DUO_DE + "bookscan_markdown_de.png", "ja": DUO_JA + "bookscan_markdown_jp.png"},
    # "Read it" reminders on the lock screen, captured in English only.
    "comeback": {"en": DUO_EN + "reader_notification_en.png"},
}
DUO_INNER_SRC["book"] = DUO_INNER_SRC["scanpdf"]
DEVICES = {
    # canvas, headline and subline sizes, caption width, screen width, corner radius
    "ipad": ((2064, 2752), 124, 62, 1860, 1720, 48, IPAD_SRC, ["offline", "highlight", "papers", "book", "compare", "anyshop", "later"]),
    "mac": ((2880, 1800), 96, 50, 2640, 2520, 26, MAC_SRC, ["offline", "highlight", "papers", "compare", "history"]),
    "iphone_duo_outer": ((1398, 2034), 86, 44, 1270, 1180, 40, DUO_OUTER_SRC, ["offline", "papers", "book", "compare", "history", "later"]),
    "iphone_duo_inner": ((2853, 2007), 100, 52, 2620, 2440, 34, DUO_INNER_SRC,
                         ["offline", "papers", "book", "compare", "history", "anyshop", "later"]),
}
# The custom pages' iPad and iPhone Duo sets, in the languages the custom pages are made
# in: the page's own story first, then the rest of the app. A scene with no capture in
# the language is left out, never borrowed from English (Safari's page, which has no app
# text, is listed for every language). The alerts shots (alerts, dropalert) are the
# enlarged notifications and Watching widget, from each language's iPhone captures.
DEVICE_PAGE_LANGS = ("en", "fr", "de", "ja")
DEVICE_PAGES = {
    "read_later": {
        "ipad": ["offline", "highlight", "papers", "book", "later", "compare"],
        "iphone_duo_outer": ["offline", "papers", "book", "later", "compare"],
        "iphone_duo_inner": ["offline", "papers", "book", "comeback", "later", "compare"],
    },
    "price_tracker": {
        "ipad": ["alerts", "history", "anyshop", "compare", "offline", "book"],
        "iphone_duo_outer": ["alerts", "history", "compare", "offline", "book"],
        "iphone_duo_inner": ["alerts", "history", "anyshop", "compare", "offline", "book"],
    },
    "compare_prices": {
        "ipad": ["compare", "anyshop", "dropalert", "offline", "book"],
        "iphone_duo_outer": ["compare", "dropalert", "offline", "book", "later"],
        "iphone_duo_inner": ["compare", "anyshop", "history", "dropalert", "offline", "book"],
    },
    "book_scan": {
        "ipad": ["scanpdf", "scanmd", "offline", "highlight", "papers"],
        "iphone_duo_outer": ["scanpdf", "scanmd", "offline", "papers", "later"],
        "iphone_duo_inner": ["scanpdf", "scanmd", "offline", "papers", "later"],
    },
}


# The iPhone sets at the required medium Dynamic Island size: the 6.9" set scaled
# (2622/2796) and trimmed by two points a side, which is only background.
MEDIUM = (1206, 2622)


def medium(img):
    w = round(img.size[0] * MEDIUM[1] / img.size[1])
    small = img.resize((w, MEDIUM[1]), Image.LANCZOS)
    left = (w - MEDIUM[0]) // 2
    return small.crop((left, 0, left + MEDIUM[0], MEDIUM[1]))


# The Mac's pitch is the Reader's own window.
MAC_OFFLINE = {
    "en": "The Reader in its own window, or full screen.",
    "zh-Hans": "阅读器独立成窗，也可全屏",
    "zh-Hant": "閱讀器獨立成窗，也可全螢幕",
    "ja": "リーダーは専用ウインドウでもフルスクリーンでも",
    "de": "Der Reader im eigenen Fenster oder im Vollbild.",
    "fr": "Le lecteur dans sa fenêtre, ou en plein écran.",
    "es": "El lector en su propia ventana o a pantalla completa.",
}


def device_source(table, scene, lang, strict=False):
    options = table.get(scene, {})
    keys = (lang, "zh-Hans", "en") if lang == "zh-Hant" else (lang, "en")
    for key in (keys[:-1] if strict else keys):
        if key in options:
            return options[key]
    return None


def device_notes(img, top, shot_w):
    """The price-drop and back-in-stock notifications and the Watching widget, from the
    language's iPhone captures, enlarged to read: stacked on a portrait display, side by
    side on a landscape one."""
    w, h = img.size
    panel = alerts_panel(source("drop", LANG[0]), source("stock", LANG[0]))
    widget = watching_without_first_row(source("widget", LANG[0]))
    if w > h:
        each = (shot_w - 120) // 2
        items = [framed(panel, each, 56), framed(widget, each, 56)]
        hs = [i[0].size[1] - 2 * i[1] for i in items]
        for k, (item, ih) in enumerate(zip(items, hs)):
            cx = w / 2 + (k - 0.5) * (each + 120)
            place(img, item, cx, top + (h - 60 - top - ih) / 2)
        return
    width = shot_w
    items = [framed(panel, width, 64), framed(widget, width, 64)]
    hs = [i[0].size[1] - 2 * i[1] for i in items]
    gap = round(h * 0.04)
    y = top + max(30, (h - 80 - top - sum(hs) - gap) / 2)
    for item, ih in zip(items, hs):
        place(img, item, w / 2, y)
        y += ih + gap


LANG = ["en"]


def render_device(device, name, lang, strict=False):
    """One iPad, Mac or iPhone Duo screenshot, or None when the language has no capture for
    it (with `strict`, a capture in the language itself)."""
    (w, h), head_size, sub_size, cap_w, shot_w, radius, table, _ = DEVICES[device]
    notes = IMAGES[name][0] == "notes"
    path = None if notes else device_source(table, name, lang, strict)
    if path is None and not notes:
        return None
    headline, subline = IMAGES[name][2][lang]
    if w > h:
        # Landscape (the Mac, the Duo's inner display): the headline on one line.
        headline = headline.replace("\n", " ")
        if device == "mac" and name == "offline":
            subline = MAC_OFFLINE[lang]
    grad = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / (h - 1)
        grad.putpixel((0, y), tuple(int(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3)))
    img = grad.resize((w, h)).convert("RGBA")
    draw = ImageDraw.Draw(img)
    lines = headline.split("\n")
    head = fitted(lang, True, head_size, lines, cap_w)
    sub = fitted(lang, False, sub_size, [subline], cap_w)
    y = int(h * 0.045)
    for i, line in enumerate(lines):
        draw.text((w // 2, y), line, font=head, fill=CORAL if i == len(lines) - 1 and len(lines) > 1 else INK, anchor="ma")
        y += int(head.size * 1.2)
    if len(lines) == 1:
        # One line (the Mac's): the headline ink, the subline coral, so it still reads as two.
        draw.text((w // 2, y + int(sub.size * 0.3)), subline, font=sub, fill=CORAL, anchor="ma")
    else:
        draw.text((w // 2, y + int(sub.size * 0.5)), subline, font=sub, fill=GREY, anchor="ma")
    top = y + int(sub.size * 2.1)
    if notes:
        LANG[0] = lang
        device_notes(img, top, shot_w)
    else:
        place(img, screen(path, shot_w, radius), w / 2, top)
    return img.convert("RGB")


def render(name, lang):
    kind, scenes, words = IMAGES[name]
    img = canvas()
    top = caption(img, lang, *words[lang])
    if kind == "stack":
        lay_out(img, kind, [notification_stack(lang)], top)
        return img.convert("RGB")
    lay_out(img, kind, [source(s, lang) for s in scenes], top)
    return img.convert("RGB")


if __name__ == "__main__":
    langs = sys.argv[1:] or LANGS
    made = {}
    for lang in langs:
        for page, names in PAGES.items():
            folder = os.path.join(OUT, page, lang)
            os.makedirs(folder, exist_ok=True)
            for n, name in enumerate(names, 1):
                path = os.path.join(folder, f"{n:02d}_{name}.jpg")
                if name not in made or made[name][0] != lang:
                    made[name] = (lang, render(name, lang))
                made[name][1].save(path, quality=92, subsampling=0)
                print(path)
                path = os.path.join(OUT, "medium", page, lang, f"{n:02d}_{name}.jpg")
                os.makedirs(os.path.dirname(path), exist_ok=True)
                medium(made[name][1]).save(path, quality=92, subsampling=0)
                print(path)
            firsts = [Image.open(os.path.join(folder, f"{n:02d}_{name}.jpg")) for n, name in enumerate(names[:3], 1)]
            path = os.path.join(OUT, "search_results", f"{page}_{lang}.jpg")
            os.makedirs(os.path.dirname(path), exist_ok=True)
            search_result(lang, firsts).save(path, quality=90)
            print(path)
        sets = [(device, os.path.join(OUT, device, lang), spec[-1], False) for device, spec in DEVICES.items()]
        if lang in DEVICE_PAGE_LANGS:
            sets += [(device, os.path.join(OUT, device, page, lang), names, True)
                     for page, devices in DEVICE_PAGES.items() for device, names in devices.items()]
        shots = {}
        for device, folder, names, strict in sets:
            os.makedirs(folder, exist_ok=True)
            for old in os.listdir(folder):  # a renumbered set leaves no stale files
                if old.endswith(".jpg"):
                    os.remove(os.path.join(folder, old))
            n = 0
            for name in names:
                if (device, name, strict) not in shots:
                    shots[device, name, strict] = render_device(device, name, lang, strict)
                img = shots[device, name, strict]
                if img is None:
                    continue
                n += 1
                path = os.path.join(folder, f"{n:02d}_{name}.jpg")
                img.save(path, quality=92, subsampling=0)
                print(path)
        for device, shots in (("iphone_duo_outer", 3), ("iphone_duo_inner", 1)):
            folder = os.path.join(OUT, device, lang)
            firsts = [Image.open(os.path.join(folder, f)) for f in sorted(os.listdir(folder)) if f.endswith(".jpg")]
            path = os.path.join(OUT, "search_results", f"{device}_{lang}.jpg")
            search_result(lang, firsts, DEVICES[device][0][0], shots).save(path, quality=90)
            print(path)
        for kind in ("header", "search_art"):
            path = os.path.join(OUT, "product_page_art", f"{kind}_{lang}.png")
            os.makedirs(os.path.dirname(path), exist_ok=True)
            art(lang, "header" if kind == "header" else "search").save(path, optimize=True)
            print(path)
            path = os.path.join(OUT, "product_page_art", f"{kind}_duo_{lang}.png")
            duo_art(lang, "header" if kind == "header" else "search").save(path, optimize=True)
            print(path)
