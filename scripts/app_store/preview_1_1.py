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
# The 1.1.0 iPhone app previews (886x1920, 30 fps, 15-30 s) in English, Japanese and
# both Chinese, from each language's screen recordings in the screenshots repo: only
# Laterwise's own screens, a caption on each part (it plays muted), and the payoff
# first: the offline Reader.
#
#   SCREENSHOTS_DIR, CJK_DIR, OUTPUT_DIR as for compose_1_1.py; needs ffmpeg.
#
# python3 scripts/app_store/preview_1_1.py [lang …]
import os
import subprocess
import sys
import tempfile
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import compose_1_1 as c

VW, VH, FPS = 886, 1920, 30
EN = "iPhone/English/v1_1_0/"
JA = "iPhone/Japannese/v1_1_0/"
ZH = "iPhone/Chinese/v1_1_0/"
TW = "iPhone/Traditional_Chinese/v_1_1_0/"

# Per language: (kind, source, start s, end s, speed, caption headline, caption line,
# shows the Reader). A still shows for (end - start) seconds.
# In the English recording, the Reader page slides sideways while the selection runs
# into the formula (59.5-67.7 s), so the Reader highlight is the selection before that,
# then the coloured highlight after it. The papers part is section 2, whose lists don't
# show the doubled numbers ("1. 1.") of copies made before that was fixed. The other
# languages' Reader highlights show those numbers, so they go without one. Their arXiv
# parts start after the paper's header, which shows its author's email, and their saves
# skip the share sheet, which shows other apps and devices.
PARTS = {
    "en": [
        ("clip", EN + "reader_offline_en.MP4", 3.0, 6.1, 1.0, "No signal?", "Still reading.", True),
        ("clip", EN + "highlight_en.mov", 16.0, 22.0, 1.5, "Highlight in Safari", "with Pro", False),
        ("clip", EN + "highlight_en.mov", 57.0, 59.4, 1.0, "Highlight in the Reader", "even offline", True),
        ("clip", EN + "highlight_en.mov", 68.0, 69.6, 1.0, "Highlight in the Reader", "even offline", True),
        ("clip", EN + "highlight_en.mov", 50.0, 54.5, 1.6, "Made for papers", "formulas included", True),
        ("still", EN + "price_drop_$300_en_clean.PNG", 0, 1.6, 1, "Price drops", "from any shop (Pro)", False),
        ("still", EN + "in_stock_notification_en.png", 0, 1.6, 1, "Back in stock", "the moment it is (Pro)", False),
        ("still", EN + "price_comparing_en.PNG", 0, 1.6, 1, "Compare shops", "cheapest first (Pro)", False),
        ("clip", EN + "book_scan_en.MP4", 4.0, 9.0, 2.0, "Scan book pages", "into a clean PDF", False),
        ("clip", EN + "book_scan_en.MP4", 36.6, 39.8, 1.2, "Scan book pages", "searchable, ready for notes", False),
    ],
    "ja": [
        ("clip", JA + "reader_offline_jp.MP4", 5.0, 8.6, 1.0, "電波がなくても読める", "保存した記事をオフラインで", True),
        ("clip", JA + "higlight_add_article_jp.MP4", 7.5, 13.5, 1.5, "Safariでハイライト", "Proで", False),
        ("still", JA + "in_stock_notification_ja.png", 0, 1.8, 1, "再入荷をすぐ通知", "Proで", False),
        ("clip", JA + "price_comparing_jp.mov", 65.0, 67.6, 1.0, "同じ商品をショップごとに比較", "いちばん安い順（Pro）", False),
        ("clip", JA + "bookscan_jp.MP4", 4.0, 15.0, 2.5, "本のページをスキャン", "きれいなPDFに", False),
        ("clip", JA + "bookscan_jp.MP4", 36.0, 38.6, 1.0, "本のページをスキャン", "検索できる、メモに使える", False),
    ],
    "zh-Hans": [
        ("clip", ZH + "open_article_in_reader_cn.MP4", 3.0, 6.6, 1.0, "没信号？照样读", "保存的文章离线也能打开", True),
        ("clip", ZH + "highlight_add_article_cn.MP4", 5.5, 11.8, 1.5, "在 Safari 里高亮", "Pro 功能", False),
        ("clip", ZH + "add_article_cn.MP4", 6.0, 8.2, 1.0, "从 Safari 保存", "写下理由，设个提醒", False),
        ("still", ZH + "in_stock_notification_zh-Hans.png", 0, 1.8, 1, "到货立即提醒", "Pro 功能", False),
        ("still", "iPhone/Chinese/Price_Compare_Chinese.PNG", 0, 1.8, 1, "同一商品，各家比价", "最便宜的排最前（Pro）", False),
        ("clip", ZH + "bookscan_cn.MP4", 3.0, 14.0, 2.5, "扫描书页", "生成干净的 PDF", False),
        ("clip", ZH + "bookscan_cn.MP4", 32.0, 34.6, 1.0, "扫描书页", "文字可搜索，方便做笔记", False),
    ],
    "zh-Hant": [
        ("clip", TW + "safari_save_article_open_reader_tcn.MP4", 24.4, 28.0, 1.0, "沒訊號？照樣讀", "儲存的文章離線也能打開", True),
        ("clip", TW + "highlight_save_article_tcn.MP4", 6.5, 12.8, 1.5, "在 Safari 裡標記重點", "Pro 功能", False),
        ("clip", TW + "safari_save_article_open_reader_tcn.MP4", 9.0, 12.6, 1.2, "從 Safari 儲存", "寫下理由，設個提醒", False),
        ("still", TW + "in_stock_notification_zh-Hant.png", 0, 1.8, 1, "到貨立即通知", "Pro 功能", False),
        ("clip", TW + "bookscan_tcn.MP4", 3.0, 12.8, 2.5, "掃描書頁", "產生乾淨的 PDF", False),
        ("clip", TW + "bookscan_tcn.MP4", 33.0, 35.8, 1.0, "掃描書頁", "文字可搜尋，方便做筆記", False),
    ],
}
# The end card: the app's name on the Home Screen, its promise and what else it does.
END = {
    "en": ("Laterwise", "Read later. Even offline.", "Highlights · Price alerts · Book scans · Trips"),
    "ja": ("あとで使う", "あとで読む。オフラインでも。", "ハイライト・値下がり通知・本のスキャン・旅程"),
    "zh-Hans": ("留一手", "稍后阅读，离线也能读", "高亮 · 降价提醒 · 书页扫描 · 行程"),
    "zh-Hant": ("留一手", "稍後閱讀，離線也能讀", "重點標記 · 降價通知 · 書頁掃描 · 行程"),
}
BAND = 300  # the caption band at the top, over the status bar
# Rows cut from the top of each 2622-row recording: the status bar and recording
# indicator, and in the Reader also its toolbar, which would otherwise peek out under
# the caption band.
CUT, READER_CUT = 300, 372


def band(lang, head, line):
    """The caption band: the app's warm background, the headline and a coral line."""
    img = Image.new("RGBA", (VW, BAND), c.TOP + (255,))
    draw = ImageDraw.Draw(img)
    f1 = c.fitted(lang, True, 76, [head], VW - 80)
    f2 = c.fitted(lang, True, 60, [line], VW - 80)
    draw.text((VW // 2, 58), head, font=f1, fill=c.INK, anchor="ma")
    draw.text((VW // 2, 58 + int(f1.size * 1.25)), line, font=f2, fill=c.CORAL, anchor="ma")
    return img


def end_card(lang):
    name, promise, more = END[lang]
    img = Image.new("RGB", (VW, VH), c.BOTTOM)
    icon = Image.open(c.ICON).convert("RGBA").resize((300, 300), Image.LANCZOS)
    mask = Image.new("L", icon.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 299, 299), 68, fill=255)
    img.paste(icon, ((VW - 300) // 2, 640), mask)
    draw = ImageDraw.Draw(img)
    draw.text((VW // 2, 1010), name, font=c.fitted(lang, True, 96, [name], VW - 80), fill=c.INK, anchor="ma")
    draw.text((VW // 2, 1140), promise, font=c.fitted(lang, True, 58, [promise], VW - 80), fill=c.CORAL, anchor="ma")
    draw.text((VW // 2, 1230), more, font=c.fitted(lang, False, 40, [more], VW - 80), fill=c.GREY, anchor="ma")
    return img


def run(args):
    subprocess.run(["ffmpeg", "-v", "error", "-y"] + args, check=True)


def build(lang):
    out = os.path.join(c.OUT, "preview")
    os.makedirs(out, exist_ok=True)
    tmp = tempfile.mkdtemp()
    pieces = []
    parts = PARTS[lang] + [("end", None, 0, 2.6, 1, "", "", False)]
    for n, (kind, src, start, end, speed, head, line, reader) in enumerate(parts):
        piece = os.path.join(tmp, f"{n:02d}.mp4")
        # Without the status bar (and the Reader's toolbar), scaled into the space under
        # the caption band. Safari's own toolbar is at the bottom, so its clips keep
        # their top content.
        cut = READER_CUT if reader else CUT
        frame = (f"crop=iw:ih-ih*{cut}/2622:0:ih*{cut}/2622,scale=-2:{VH - BAND},"
                 f"pad={VW}:{VH}:(ow-iw)/2:{BAND}:color=0xFFFAF7")
        if kind == "end":
            still = os.path.join(tmp, f"{n:02d}.png")
            end_card(lang).save(still)
            run(["-loop", "1", "-t", str(end), "-i", still, "-r", str(FPS), "-vf", "format=yuv420p", "-an", piece])
        else:
            cap = os.path.join(tmp, f"{n:02d}_band.png")
            band(lang, head, line).save(cap)
            path = os.path.join(c.ROOT, src)
            if kind == "still":
                inputs = ["-loop", "1", "-t", str(end), "-i", path]
                video = f"[0:v]{frame},fps={FPS}[v]"
            else:
                inputs = ["-ss", str(start), "-t", str(end - start), "-i", path]
                video = f"[0:v]setpts=PTS/{speed},{frame},fps={FPS}[v]"
            run(inputs + ["-i", cap, "-filter_complex", f"{video};[v][1:v]overlay=0:0,format=yuv420p[o]",
                          "-map", "[o]", "-an", "-r", str(FPS), piece])
        pieces.append(piece)
    listing = os.path.join(tmp, "list.txt")
    with open(listing, "w") as f:
        f.writelines(f"file '{p}'\n" for p in pieces)
    final = os.path.join(out, f"preview_iphone_{lang}.mp4")
    # App Store Connect wants a stereo audio track, even a silent one.
    run(["-f", "concat", "-safe", "0", "-i", listing, "-f", "lavfi", "-i", "anullsrc=r=44100:cl=stereo",
         "-shortest", "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p", "-r", str(FPS),
         "-level:v", "4.0", "-b:v", "11M", "-minrate", "11M", "-maxrate", "11M", "-bufsize", "11M",
         "-x264-params", "nal-hrd=cbr", "-c:a", "aac", "-b:a", "256k", "-ar", "44100", "-movflags", "+faststart", final])
    poster = os.path.join(out, f"preview_iphone_{lang}_poster.png")
    run(["-ss", "1.5", "-i", final, "-frames:v", "1", poster])
    print(final)
    print(poster)


if __name__ == "__main__":
    for lang in sys.argv[1:] or PARTS:
        build(lang)
