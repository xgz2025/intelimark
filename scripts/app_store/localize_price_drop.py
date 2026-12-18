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
# The price-drop notification screenshot in every language: the English capture with the
# date, the card's text and its time redrawn with the app's own localized notification text
# (Localizable.xcstrings: "Price drop: %@", "Now %@, was %@."). A body too long for one line
# wraps to two, as iOS draws it. Needs numpy, OpenCV, Inter and Noto Sans CJK.
#
# CJK_DIR=<Noto fonts> python3 scripts/app_store/localize_price_drop.py \
#     "<screenshots>/iPhone/English/v1_1_0/price_drop_$300_en_clean.PNG" <output folder>
import os
import sys
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont

SRC, OUT = sys.argv[1], sys.argv[2]
FD = os.environ.get('CJK_DIR', '/usr/share/fonts/opentype/noto') + '/'
INTER = '/usr/share/fonts/opentype/inter/Inter-%s.otf'
CJK = {'zh-Hans': 'NotoSansSC', 'zh-Hant': 'NotoSansTC', 'ja': 'NotoSansJP'}
PRODUCT = 'Samsung - 27" Odyssey OLED G6 Gaming Monitor'
L = {
 'zh-Hans': dict(date='12月15日 星期二', time='1分钟前', title='降价：%s', body='现价 US$149.99，原价 US$449.99。'),
 'zh-Hant': dict(date='12月15日 星期二', time='1分鐘前', title='降價：%s', body='現價 US$149.99，原價 US$449.99。'),
 'ja':      dict(date='12月15日(火)', time='1分前', title='値下がり：%s', body='現在$149.99、以前は$449.99。'),
 'de':      dict(date='Di. 15. Dez.', time='vor 1 Min.', title='Preissenkung: %s', body='Jetzt 149,99 $, vorher 449,99 $.'),
 'fr':      dict(date='mar. 15 déc.', time='il y a 1 min', title='Baisse de prix : %s', body='Maintenant 149,99 $US, auparavant 449,99 $US.'),
 'es':      dict(date='mar 15 dic', time='hace 1 min', title='Bajada de precio: %s', body='Ahora 149,99 US$, antes 449,99 US$.'),
}
def is_cjk(ch):
    o = ord(ch)
    return o >= 0x2E80 or ch in '：，。（）'

class Text:
    def __init__(self, lang, size, weight):
        self.latin = ImageFont.truetype(INTER % weight, size)
        cjk = CJK.get(lang, 'NotoSansJP')
        self.cjk = ImageFont.truetype(FD + f"{cjk}-{'Medium' if weight != 'Regular' else 'Regular'}.otf", size)
    def runs(self, s):
        out = []
        for ch in s:
            f = self.cjk if is_cjk(ch) else self.latin
            if out and out[-1][0] is f: out[-1][1] += ch
            else: out.append([f, ch])
        return out
    def width(self, s):
        return sum(f.getlength(t) for f, t in self.runs(s))
    def draw(self, d, x, baseline, s, fill):
        for f, t in self.runs(s):
            d.text((x, baseline), t, font=f, fill=fill, anchor='ls')
            x += f.getlength(t)
    def fit(self, s, maxw):
        if self.width(s) <= maxw: return s
        while s and self.width(s.rstrip() + '...') > maxw: s = s[:-1]
        return s.rstrip() + '...'
    def wrap(self, s, maxw):
        lines, cur = [], ''
        tokens = []
        for ch in s:  # words for Latin, characters for CJK
            if is_cjk(ch) or not tokens or is_cjk(tokens[-1][-1]) or ch == ' ' or tokens[-1] == ' ':
                tokens.append(ch)
            else:
                tokens[-1] += ch
        for t in tokens:
            if self.width(cur + t) <= maxw or not cur: cur += t
            else:
                lines.append(cur.rstrip()); cur = t.lstrip()
        lines.append(cur)
        return lines

def inpaint(img, box, thr=60, pad=6):
    a = np.array(img)
    x0, y0, x1, y1 = box
    region = a[y0:y1, x0:x1]
    mask = np.zeros(a.shape[:2], np.uint8)
    m = (region.max(axis=2) > thr).astype(np.uint8) * 255
    mask[y0:y1, x0:x1] = cv2.dilate(m, np.ones((pad, pad), np.uint8))
    out = cv2.inpaint(a, mask, 7, cv2.INPAINT_TELEA)
    return Image.fromarray(out)


def make(lang):
    img = Image.open(SRC).convert('RGB')
    a = np.array(img)
    s = L[lang]
    a[2080:2200, 230:1125] = a[2068, 230:1125].copy()   # the card's text, refilled from a plain row
    body = Text(lang, 45, 'Regular')
    lines = body.wrap(s['body'], 1109 - 237)
    e = 54 * (len(lines) - 1)
    if e:  # a taller card, as iOS draws a two-line body: rows below move down
        edge = np.r_[0:75, 1125:a.shape[1]]      # the card's straight sides, stretched at row 2150
        a[2150 + e:, edge] = a[2150:a.shape[0] - e, edge].copy()
        a[2150:2150 + e, edge] = a[2150, edge]
        inner = np.r_[75:1125]                    # inside, below the app icon
        a[2198 + e:, inner] = a[2198:a.shape[0] - e, inner].copy()
        a[2198:2198 + e, inner] = a[2068, 600]
    img = inpaint(Image.fromarray(a), (300, 245, 900, 325))
    d = ImageDraw.Draw(img)
    date = Text(lang, 66, 'SemiBold'); w = date.width(s['date'])
    date.draw(d, 601.5 - w / 2, 309, s['date'], (255, 255, 255))
    t = Text(lang, 42, 'Regular'); tw = t.width(s['time'])
    title = Text(lang, 45, 'SemiBold')
    left, right = 237, 1109
    t.draw(d, right - tw, 2116, s['time'], (147, 147, 147))
    title.draw(d, left, 2123, title.fit(s['title'] % PRODUCT, right - tw - 28 - left), (255, 255, 255))
    for i, line in enumerate(lines):
        body.draw(d, left, 2177 + 54 * i, line, (255, 255, 255))
    return img

for lang in L:
    make(lang).save(f"{OUT}/price_drop_{lang}.png", optimize=True)
    print(lang)
