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
# Short-video cuts for Laterwise 1.1 (9:16, 1080x1920, 60 fps, 11-13 s), for TikTok,
# Instagram Reels, YouTube Shorts and X (English, Japanese) and Douyin and Xiaohongshu
# (Simplified Chinese). The same rules as tiktok.py, which the 1.0 cuts taught us
# (Docs/promo_posting_guide.md): the phone's own screen full-bleed, the hook already on
# screen at the first frame over the payoff itself, the app named only at the end beside a
# question people answer in the comments, and an ending that loops to the start.
# Three 1.1 hooks:
#   offline  airplane mode on, the whole article still there, ad-free (relatable)
#   restock  "sold out, then this popped up": back in stock and price drop (money)
#   scan     a book page to a clean PDF and Markdown in seconds (a how-to)
# Chinese has no shop comparison (Douyin and Xiaohongshu read another shop's page as an
# ad for it); its restock cut shows only the Lock Screen's notifications.
# Usage: shorts_1_1.py [--preview t,t,...] [kind_lang ...]   e.g. shorts_1_1.py scan_ja
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
import promo
import tiktok as tk
from kit import Clip

OUT, WORK = promo.OUT, promo.WORK

# Where the Noto Sans CJK collections aren't installed, the per-language Noto Sans
# fonts (NotoSansJP-*, NotoSansSC-*) in CJK_DIR stand in.
if not os.path.exists(kit.CJK + "NotoSansCJK-Bold.ttc"):
    from PIL import ImageFont

    _latin_font = kit.font

    def _font(lang, weight, size):
        if lang not in kit.CJK_INDEX:
            return _latin_font(lang, weight, size)
        family = {"ja": "NotoSansJP", "zh": "NotoSansSC"}[lang]
        bold = weight in ("black", "bold", "semibold")
        return ImageFont.truetype(f"{kit.CJK}{family}-{'Bold' if bold else 'Regular'}.otf", max(8, int(size)))

    kit.font = _font
EN, JA, ZH = "iPhone/English/v1_1_0/", "iPhone/Japannese/v1_1_0/", "iPhone/Chinese/v1_1_0/"


def still(source, seconds=1.0):
    # The Lock Screens were already cleaned (status bar, carrier); recordings keep theirs,
    # whose airplane symbol is the point of the offline cut.
    return Clip(source, 0, seconds, 1.0, still=True, status_bar=False)


def rec(source, start, end, speed=1.0):
    return Clip(source, start, end, speed, status_bar=False)


SRC = {
    "en": {
        # The Reader, scrolling through the article and its photos in airplane mode.
        "offline_read": rec(EN + "reader_offline_en_1.MP4", 4.0, 12.0, 2.4),
        "offline_open": rec(EN + "reader_offline_en_1.MP4", 2.2, 4.4, 0.9),
        "offline_end": rec(EN + "reader_offline_en_1.MP4", 9.0, 9.0),
        "offline_hl": rec(EN + "highlight_en.mov", 16.0, 22.0, 1.6),
        "stock": EN + "in_stock_notification_en.png",
        "drop": EN + "price_drop_$300_en_clean.PNG",
        "chart": EN + "price_chart_drop_$300_en_clean.PNG",
        "compare": still(EN + "price_comparing_en.PNG"),
        # Not before 4 s or between 16 and 24 s: the Later list there shows a paper's author.
        "scan_cam": rec(EN + "book_scan_en.MP4", 4.0, 15.0, 2.6),
        "scan_pdf": EN + "bookscan_pdf_en.PNG",
        "scan_md": EN + "booscan_markdown en.PNG",
        "scan_end": rec(EN + "book_scan_en.MP4", 38.0, 38.0),
    },
    "ja": {
        "offline_read": rec(JA + "reader_offline_jp.MP4", 5.0, 12.6, 2.3),
        "offline_open": rec(JA + "reader_offline_jp.MP4", 1.0, 5.0, 1.3),
        "offline_end": rec(JA + "reader_offline_jp.MP4", 6.0, 6.0),
        "offline_hl": rec(JA + "higlight_add_article_jp.MP4", 7.5, 13.5, 1.6),
        "stock": JA + "in_stock_notification_ja.png",
        "drop": JA + "price_drop_ja.png",
        "compare": rec("iPhone/Japannese/v1_1_0/price_comparing_jp.mov", 65.0, 65.0),
        "scan_cam": rec(JA + "bookscan_jp.MP4", 4.0, 15.0, 2.6),
        "scan_pdf": JA + "bookscan_pdf_jp.PNG",
        "scan_md": JA + "booscan_markdown jp.PNG",
        "scan_end": rec(JA + "bookscan_jp.MP4", 38.6, 38.6),
    },
    "zh": {
        "offline_read": rec(ZH + "open_article_in_reader_cn.MP4", 3.0, 11.0, 2.4),
        "offline_open": rec(ZH + "open_article_in_reader_cn.MP4", 1.0, 3.0, 0.9),
        "offline_end": rec(ZH + "open_article_in_reader_cn.MP4", 3.5, 3.5),
        "offline_hl": rec(ZH + "highlight_add_article_cn.MP4", 5.5, 11.8, 1.6),
        "stock": ZH + "in_stock_notification_zh-Hans.png",
        "drop": ZH + "price_drop_zh-Hans.png",
        "scan_cam": rec(ZH + "bookscan_cn.MP4", 3.0, 14.0, 2.6),
        "scan_pdf": ZH + "bookscan_pdf_cn.PNG",
        "scan_md": ZH + "bookscan_markdown_cn.PNG",
        "scan_end": rec(ZH + "bookscan_cn.MP4", 34.6, 34.6),
    },
}

# Where each Lock Screen's notification sits (fraction of the screen's height).
# A notification card is 93% of the screen's width, so zooming in much cuts it off; at 1.07
# the card still fits and the Lock Screen clock is out of frame. Inset (tk.INSET), the card
# keeps about 80 px from each side, clear of what the platforms crop.
NOTE_ZOOM = 1.07

COPY = {
    "en": {
        "offline_hook": "✈️ Airplane mode.\nStill reading the\n*whole article*",
        "offline_open": "saved it once.\n*No ads. No signal.*",
        "offline_hl": "*highlight* on the page\nand it's there offline",
        "offline_q": "where do you read\nwith *no signal*? 👇",
        "restock_hook": "It sold out.\nThen *this* popped up 🔔",
        "restock_drop": "and the monitor I wanted\njust dropped *$300* 😭",
        "restock_chart": "it checks the price\n*every day* for me",
        "restock_compare": "and finds it *cheaper*\nat another shop",
        "restock_q": "what are you waiting\nto come *back in stock*? 👇",
        "scan_hook": "Book page →\n*clean PDF + Markdown*\nin seconds 🤯",
        "scan_pdf": "a *clean PDF*:\nstraight lines, no shadows",
        "scan_md": "and *Markdown*\nfor your notes ✍️",
        "scan_q": "which book would you\n*scan first*? 👇",
        "pro": "Price alerts & compare: Pro",
        "pro_scan": "Whole-book scans: Pro",
        "name": "Laterwise · free on iPhone",
    },
    "ja": {
        "offline_hook": "✈️機内モードでも\n記事が*まるごと*\n読める",
        "offline_open": "一度保存すれば\n*広告なし・電波なし*",
        "offline_hl": "ページで*ハイライト*\nオフラインでも残る",
        "offline_q": "電波がない所で\n何読んでる？👇",
        "restock_hook": "売り切れだったのに\n*この通知*が来た🔔",
        "restock_drop": "欲しかったモニターも\n*$300値下がり*😭",
        "restock_compare": "他のショップの\n*最安値*も並べてくれる",
        "restock_q": "再入荷を\n待ってるものある？👇",
        "scan_hook": "本のページが\n*PDFとMarkdown*に\n数秒で🤯",
        "scan_pdf": "まっすぐ・影なしの\n*きれいなPDF*",
        "scan_md": "*Markdown*で\nそのままメモアプリへ✍️",
        "scan_q": "最初に*スキャン*\nしたい本は？👇",
        "pro": "値下がり通知・比較はPro",
        "pro_scan": "本まるごとのスキャンはPro",
        "name": "あとで使う（無料）",
    },
    "zh": {
        "offline_hook": "✈️开着飞行模式\n文章照样\n*从头读到尾*",
        "offline_open": "存一次就行\n*没广告，不要网*",
        "offline_hl": "网页上*划的重点*\n离线也都在",
        "offline_q": "你在哪儿\n最常没信号？👇",
        "restock_hook": "之前卖断货了\n然后弹出了*这个*🔔",
        "restock_drop": "想买的显示器\n也*降了300刀*😭",
        "restock_q": "你在等什么\n*补货*？👇",
        "scan_hook": "书页一拍\n秒变*PDF + Markdown*🤯",
        "scan_pdf": "拉直、去阴影的\n*干净 PDF*",
        "scan_md": "还有 *Markdown*\n直接放进笔记✍️",
        "scan_q": "你最想先扫\n*哪本书*？👇",
        "pro": "降价、补货提醒为 Pro 功能",
        "pro_scan": "整本扫描为 Pro 功能",
        "name": "留一手（免费下载）",
    },
}


def _film(kind, lang):
    f = promo.Film(f"short11-{kind}_{lang}", lang, tk.W, tk.H)
    f.marks["drop"] = 0.0
    f.cue(0.0, "impact", 0.8)
    return f


def _hold(clip, seconds):
    return Clip(clip.source, clip.start, clip.start + seconds, 1.0, still=True, status_bar=False)


# Under the captions (three lines at most end above it), and clear of the notification
# cards lower down and of the platforms' text at the bottom.
PRO_TOP = int(tk.H * 0.335)


def _small(film, start, end, text):
    """A quiet line for what's Pro, under the captions: small, so it doesn't compete."""
    img = tk.text_block(film.lang, text, 44)
    tk.caption(film, start, end, text, 44, top=PRO_TOP, cue=False, image=img)


def offline(lang):
    f, s, c = _film("offline", lang), SRC[lang], COPY[lang]
    r = s["offline_read"]
    sh = tk.Screen(f, 0.0, [r], cams=[(0, 0.5, 0.5, 1.0), (r.length, 0.5, 0.5, 1.04)], punch=False)
    tk.caption(f, 0.0, sh.end, c["offline_hook"], 96, instant=True)
    t = sh.end
    o = s["offline_open"]
    sh = tk.Screen(f, t, [o], cams=[(0, 0.5, 0.45, 1.0), (o.length, 0.5, 0.45, 1.04)])
    tk.caption(f, t, sh.end, c["offline_open"], 84)
    t = sh.end
    h = s["offline_hl"]
    sh = tk.Screen(f, t, [h], cams=[(0, 0.5, 0.45, 1.04), (h.length, 0.5, 0.45, 1.0)])
    tk.caption(f, t, sh.end, c["offline_hl"], 84)
    t = sh.end
    sh = tk.Screen(f, t, [_hold(s["offline_end"], 2.3)], cams=[(0, 0.5, 0.5, 1.0), (2.3, 0.5, 0.5, 1.06)], cut_cue=False)
    tk.ending(f, t, sh.end, c["offline_q"], c["name"])
    f.marks["outro"], f.marks["end"] = t, sh.end
    return f


def restock(lang):
    f, s, c = _film("restock", lang), SRC[lang], COPY[lang]
    sh = tk.Screen(f, 0.0, [still(s["stock"], 2.4)], cams=[(0, 0.5, 1.0, NOTE_ZOOM), (2.4, 0.5, 1.0, NOTE_ZOOM)], punch=False)
    tk.caption(f, 0.0, sh.end, c["restock_hook"], 96, instant=True)
    t = sh.end
    sh = tk.Screen(f, t, [still(s["drop"], 2.3)], cams=[(0, 0.5, 1.0, NOTE_ZOOM), (2.3, 0.5, 1.0, NOTE_ZOOM)], punch=False)
    tk.caption(f, t, sh.end, c["restock_drop"], 84)
    t = sh.end
    if "chart" in s:
        sh = tk.Screen(f, t, [still(s["chart"], 2.2)], cams=[(0, 0.5, 0.6, 1.0), (2.2, 0.5, 0.7, 1.15)])
        tk.caption(f, t, sh.end, c["restock_chart"], 84)
        t = sh.end
    if "compare" in s:
        sh = tk.Screen(f, t, [_hold(s["compare"], 2.2)], cams=[(0, 0.5, 0.38, 1.0), (2.2, 0.5, 0.42, 1.06)])
        tk.caption(f, t, sh.end, c["restock_compare"], 84)
        t = sh.end
    _small(f, 2.4, t, c["pro"])
    sh = tk.Screen(f, t, [still(s["stock"], 2.4)], cams=[(0, 0.5, 1.0, NOTE_ZOOM), (2.4, 0.5, 1.0, NOTE_ZOOM)], punch=False, cut_cue=False)
    tk.ending(f, t, sh.end, c["restock_q"], c["name"])
    f.marks["outro"], f.marks["end"] = t, sh.end
    return f


# The PDF's title and the Markdown's "# Walden" are at the top of the page: their captions
# go lower, over the body text, so the result itself shows.
LOW = int(tk.H * 0.53)


def scan(lang):
    f, s, c = _film("scan", lang), SRC[lang], COPY[lang]
    cam = s["scan_cam"]
    sh = tk.Screen(f, 0.0, [cam], cams=[(0, 0.5, 0.5, 1.0), (cam.length, 0.5, 0.5, 1.05)], punch=False)
    tk.caption(f, 0.0, sh.end, c["scan_hook"], 96, instant=True)
    t = sh.end
    pdf = still(s["scan_pdf"], 2.4)
    sh = tk.Screen(f, t, [pdf], cams=[(0, 0.5, 0.0, 1.0), (2.4, 0.5, 0.0, 1.04)])
    tk.caption(f, t, sh.end, c["scan_pdf"], 84, top=LOW)
    t = sh.end
    md = still(s["scan_md"], 2.4)
    sh = tk.Screen(f, t, [md], cams=[(0, 0.5, 0.0, 1.0), (2.4, 0.5, 0.0, 1.03)])
    tk.caption(f, t, sh.end, c["scan_md"], 84, top=LOW)
    t = sh.end
    _small(f, 1.0, t, c["pro_scan"])
    sh = tk.Screen(f, t, [_hold(s["scan_end"], 2.3)], cams=[(0, 0.5, 0.5, 1.0), (2.3, 0.5, 0.5, 1.06)], cut_cue=False)
    tk.ending(f, t, sh.end, c["scan_q"], c["name"])
    f.marks["outro"], f.marks["end"] = t, sh.end
    return f


FILMS = {"offline": offline, "restock": restock, "scan": scan}
FOLDER = {"en": "Shorts_1_1/English", "ja": "Shorts_1_1/Japanese", "zh": "Shorts_1_1/Chinese"}


def finish(kind, lang):
    """The film with its music and effects (-14 LUFS), and with effects only (to add a
    sound in the platform's editor)."""
    film = FILMS[kind](lang)
    video = promo.render(film, OUT)
    prefix = os.path.join(WORK, film.name)
    subprocess.run([sys.executable, os.path.join(kit.HERE, "audio.py"), prefix + "_cues.json", prefix], check=True)
    folder = os.path.join(OUT, FOLDER[lang])
    os.makedirs(folder, exist_ok=True)
    for suffix, wav, target in (("", prefix + "_mix.wav", -14), ("_sfx-only", prefix + "_sfx.wav", -16)):
        out = os.path.join(folder, f"Laterwise_1.1_{kind}_{lang}{suffix}.mp4")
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
    names = args or [f"{k}_{l}" for k in FILMS for l in ("en", "ja", "zh")]
    os.makedirs(WORK, exist_ok=True)
    for name in names:
        kind, lang = name.split("_")
        if preview is not None:
            out = os.path.join(OUT, "preview")
            os.makedirs(out, exist_ok=True)
            promo.render(FILMS[kind](lang), out, preview)
        else:
            finish(kind, lang)
