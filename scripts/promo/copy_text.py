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
# The promotional videos' words and footage, per language. Caption markup (see
# kit.Caption): "\n" breaks a line, "|" separates Chinese and Japanese words, a word in
# *stars* sits on the coral marker, "_" keeps a marked phrase together. Every claim is
# what the recordings show: the prices, the shops, the reminders, the notifications'
# wording (as MomentGenerator writes them).
from kit import Clip

COPY = {
    "en": {
        "hook1": "You *save*\neverything.",
        "hook2": "Then forget\nit all.",
        "name": "Laterwise",
        "tagline": "Brings it back *when_it_matters.*",
        "shop_save": "Save from *any_shop*",
        "shop_compare": "Same watch. 5 shops.\n*Cheapest_first.*",
        "hl_add": "Highlight *right_on_the_page*",
        "hl_open": "Come back.\nIt's *all_still_there.*",
        "trip_add": "Save a ticket.\nIt reads *the_flight.*",
        "trip_remind": "Reminded\n*before_you_fly.*",
        "banner_trip": ("Munich", "UA 8870 JFK → MUC · leaves Tuesday, Nov 17, 17:30", "now"),
        "read": "Save a paper.\n*Read_it_tonight.*",
        "banner_read": ("Read it", "TEGRA: Text Encoding With Graph and Retrieval Augmentation for Misinformation Detection", "now"),
        "devices1": "iPhone · iPad · Mac",
        "devices2": "Sorted *on_your_device.*",
        "cta_tag": "From saved to done.",
        "cta_free": "Free to download",
        "mac_compare": "Same Mac mini. 4 shops. *Cheapest_first.*",
        "m_hook1": "*Stop* overpaying.",
        "m_hook2": "Same watch. 5 shops.\n*$26_apart.*",
        "m_share": "Tap Share in\n*any_shopping_app*",
        "m_group": "It finds the\n*same_product*",
        "m_cheap": "…and puts the\n*cheapest_first*",
        "m_watch": "Auto Price Watch:\n*know_when_it_drops*",
        "sticker": "$26 less",
    },
    "zh": {
        "hook1": "*收藏*|了|一大堆…",
        "hook2": "然后|再也\n没看过？",
        "name": "留一手",
        "tagline": "存下来，|*该用时|提醒你*",
        "shop_save": "任意网店|*一键保存*",
        "shop_compare": "同款|iPhone，|三家比价\n*最低价排第一*",
        "hl_add": "网页上|*直接划重点*",
        "hl_open": "下次打开，\n重点|*都还在*",
        "trip_add": "机票存进来\n*航班自动识别*",
        "trip_remind": "起飞前|*准时提醒*",
        "banner_trip": ("Munich", "UA 8870 JFK → MUC · 11月17日星期二 17:30出发", "现在"),
        "read": "论文先存下\n*今晚提醒你读*",
        "banner_read": ("阅读", "TEGRA: Text Encoding With Graph and Retrieval Augmentation for Misinformation Detection", "现在"),
        "devices1": "iPhone · iPad · Mac",
        "devices2": "整理全在|*你的设备上*",
        "cta_tag": "从保存到完成",
        "cta_free": "App Store 免费下载",
        "mac_compare": "同款|Mac mini，|多家比价，|*最低价排第一*",
        "m_hook1": "*别再*|多花|冤枉钱",
        "m_hook2": "同一台|iPhone\n三家店|*差¥300*",
        "m_share": "淘宝、京东链接\n*一键粘贴保存*",
        "m_group": "同款商品\n*自动归到一组*",
        "m_cheap": "*最低价*|排第一",
        "m_watch": "开启自动价格追踪\n*降价马上知道*",
        "sticker": "省 ¥300",
    },
    "ja": {
        "hook1": "とりあえず|*保存*|。",
        "hook2": "そして、\n二度と見ない。",
        "name": "あとで使う",
        "tagline": "保存したものを、|*必要な時に。*",
        "shop_save": "どのショップからも|*保存*",
        "shop_compare": "同じiPhone、3ショップ\n*最安値が一番上に*",
        "hl_add": "ページに|*直接ハイライト*",
        "hl_open": "あとで開いても\n*そのまま残る*",
        "trip_add": "航空券を保存すると\n*便を自動で読み取り*",
        "trip_remind": "出発前に|*リマインド*",
        "banner_trip": ("Munich", "UA 8870 JFK → MUC · 11月17日 火曜日 17:30発", "今"),
        "read": "論文を保存して\n*明日の朝に読む*",
        "banner_read": ("読む", "TEGRA: Text Encoding With Graph and Retrieval Augmentation for Misinformation Detection", "今"),
        "devices1": "iPhone · iPad · Mac",
        "devices2": "整理は|*デバイス上で*",
        "cta_tag": "保存から完了まで",
        "cta_free": "App Storeで無料ダウンロード",
        "mac_compare": "同じMac mini、4ショップ。|*最安値が一番上に*",
        "m_hook1": "まだ|*定価*|で買ってる？",
        "m_hook2": "同じiPhone、3ショップで\n*¥36,100の差*",
        "m_share": "ショッピングアプリから\n*共有するだけ*",
        "m_group": "同じ商品を\n*自動でまとめる*",
        "m_cheap": "*最安値*|が一番上に",
        "m_watch": "自動価格チェックで\n*値下がりをお知らせ*",
        "sticker": "¥36,100 おトク",
    },
}

_SHOP = "iPhone/online_shopping_price_comparing.mov"
_SHOP_ZH = "iPhone/Chinese/online_shopping_price_comparing.mp4"
_TAOBAO = "iPhone/Chinese/Add_products_from_taobao_JD.MP4"
_MAC_SHOP = "Mac/add_online_shopping_products_and_compare_price.mov"
_MAC_HL = "Mac/add_highlight_and_open_highlight.mov"
# The Japanese recordings (the screenshots repo's "iPhone/Japannese", as it's spelt there).
_JA = "iPhone/Japannese/"
_SHOP_JA = _JA + "online_shopping_price_comparing.mov"
# The share sheet's suggested contacts, blurred while it's up.
_SHEET_JA = (0.0, 0.53, 1.0, 0.70)


def _english(lang):
    sticker = COPY[lang]["sticker"]
    return {
        "cards": [
            f"{_SHOP}@14.5", "iPhone/Add_Article.mov@1.5", "iPhone/airline_ticket.mp4@2.0", "iPhone/highlight.mov@2.5",
            "iPhone/Scan_Price_Tag.JPG", f"{_SHOP}@28.0", "Mac/add_article.mov@3.0", f"{_SHOP}@4.0",
            "iPhone_Duo/English/highlight.mp4@5", "ipad/English/highlight_on_webpage.png", f"{_MAC_SHOP}@10",
            "iPhone/book_pages_scan.mov@8",
        ],
        # Target's page: Share, Laterwise, Buy, Save.
        "shop_save": Clip(_SHOP, 29.5, 34.4, 1.25, taps=[(32.3, 0.826, 0.405), (33.6, 0.43, 0.355), (34.1, 0.92, 0.10)],
                          blur=[(29.6, 32.7, 0.0, 0.18, 1.0, 0.33)]),
        "m_shop": Clip(_SHOP, 29.5, 34.4, 1.25, taps=[(32.3, 0.826, 0.405), (33.6, 0.43, 0.355), (34.1, 0.92, 0.10)],
                          blur=[(29.6, 32.7, 0.0, 0.18, 1.0, 0.33)]),
        "shop_compare": Clip(_SHOP, 48.6, 51.2, 1.0, still=True),
        "compare_still": Clip(_SHOP, 48.6, 48.6, 1.0, still=True),
        "sticker": (sticker, 0.66, 0.43, 70),
        "lowest_box": (0.035, 0.468, 0.965, 0.572),
        "group": Clip(_SHOP, 38.0, 47.6, 2.2),
        "watch": Clip(_SHOP, 48.6, 51.4, 1.0, still=True),
        "hl_add": Clip("iPhone/highlight.mov", 3.8, 8.2, 1.6),
        "hl_focus": 0.36,
        "hl_open": Clip("iPhone/highlight.mov", 36.5, 41.5, 2.0),
        "trip_add": Clip("iPhone/airline_ticket.mp4", 1.2, 4.6, 1.4),
        "trip_detail": Clip("iPhone/airline_ticket.mp4", 7.0, 12.0, 1.6),
        "read": Clip("iPhone/Add_Article.mov", 9.0, 12.6, 1.05, taps=[(9.9, 0.20, 0.377), (11.9, 0.33, 0.618)]),
        "trio": ("Mac/Later_list.png", "ipad/English/Later_list.png", "iPhone/Later_List.PNG"),
        "mac_shop": Clip(_MAC_SHOP, 18.0, 27.0, 1.8),
        "mac_compare": Clip(_MAC_SHOP, 51.0, 54.5, 1.0),
        "mac_compare_focus": (0.5, 0.30, 1.42),
        "mac_hl_add": Clip(_MAC_HL, 3.0, 7.4, 1.1),
        "mac_hl_focus": (0.41, 0.42, 1.45),
        "mac_hl_open": Clip(_MAC_HL, 26.8, 38.0, 2.3),
    }


def _japanese():
    """The iPhone on the Japanese UI: Rakuten and Amazon Japan into a comparison, a
    highlight on an Asahi article, a flight, an arXiv paper. The Mac and iPad keep the
    English recordings (there are no Japanese ones)."""
    out = _english("ja")
    out.update({
        "cards": [
            f"{_SHOP_JA}@3.0", _JA + "Add_Article.mp4@3.0", _JA + "airline_ticket.mp4@5.0", _JA + "highlights.mp4@2.5",
            "iPhone/Scan_Price_Tag.JPG", f"{_SHOP_JA}@16.0", "Mac/add_article.mov@3.0", f"{_SHOP_JA}@24.5",
            "iPhone_Duo/English/highlight.mp4@5", "ipad/English/highlight_on_webpage.png", f"{_MAC_SHOP}@10",
            _JA + "highlights.mp4@37.0",
        ],
        # Rakuten's page: Share, あとで使う, 買う, 保存.
        "shop_save": Clip(_SHOP_JA, 7.6, 12.4, 1.25, taps=[(9.85, 0.83, 0.746), (11.0, 0.44, 0.378), (12.1, 0.92, 0.10)],
                          blur=[(8.6, 10.05) + _SHEET_JA]),
        # Amazon Japan's page, the same iPhone.
        "m_shop": Clip(_SHOP_JA, 15.8, 20.3, 1.6, blur=[(16.2, 18.1) + _SHEET_JA]),
        "shop_compare": Clip(_SHOP_JA, 29.0, 31.6, 1.0, still=True),
        "compare_still": Clip(_SHOP_JA, 29.0, 29.0, 1.0, still=True),
        "sticker": (COPY["ja"]["sticker"], 0.66, 0.414, 70),
        "lowest_box": (0.04, 0.454, 0.96, 0.554),
        "group": Clip(_SHOP_JA, 24.3, 29.6, 1.7),
        "watch": Clip(_SHOP_JA, 28.6, 31.0, 1.0),
        "hl_add": Clip(_JA + "highlights.mp4", 4.6, 8.6, 1.4),
        "hl_focus": 0.42,
        "hl_open": Clip(_JA + "highlights.mp4", 33.0, 38.0, 2.0),
        "trip_add": Clip(_JA + "airline_ticket.mp4", 7.6, 12.9, 1.9, blur=[(9.0, 10.3) + _SHEET_JA]),
        "trip_detail": Clip(_JA + "airline_ticket.mp4", 16.3, 21.5, 1.6),
        "read": Clip(_JA + "Add_Article.mp4", 7.6, 11.2, 1.05, taps=[(8.0, 0.19, 0.354), (9.25, 0.75, 0.595)]),
        "trio": ("Mac/Later_list.png", "ipad/English/Later_list.png", _JA + "Later_List.PNG"),
    })
    return out


FOOTAGE = {
    "en": _english("en"),
    "ja": _japanese(),
    "zh": {
        "cards": [
            f"{_TAOBAO}@7", f"{_SHOP_ZH}@6", "iPhone/Chinese/Add_Article.MP4@2", "iPhone/Chinese/airline_ticket.MP4@2",
            "iPhone/Chinese/highlight.mov@3.5", "iPhone/Chinese/book_pages_scan.PNG", f"{_TAOBAO}@45", f"{_SHOP_ZH}@27",
            "iPhone/Scan_Price_Tag.JPG", "Mac/produces_add_and_price_compare_Chinese.mov@10", f"{_TAOBAO}@42",
            "iPhone_Duo/Chinese/highlight.mp4@5",
        ],
        "shop_save": Clip(_SHOP_ZH, 8.0, 14.5, 1.6, blur=[(10.0, 10.45, 0.0, 0.5, 1.0, 1.0), (10.45, 11.42, 0.0, 0.52, 1.0, 0.685)]),
        "m_shop": Clip(_TAOBAO, 8.5, 21.0, 2.5),
        "shop_compare": Clip(_SHOP_ZH, 65.5, 68.1, 1.0, still=True),
        "compare_still": Clip(_SHOP_ZH, 65.5, 65.5, 1.0, still=True),
        "sticker": (COPY["zh"]["sticker"], 0.66, 0.385, 70),
        "lowest_box": (0.04, 0.425, 0.96, 0.515),
        "group": Clip(_SHOP_ZH, 57.0, 64.5, 2.0),
        "watch": Clip(_TAOBAO, 28.5, 33.5, 1.25),
        "hl_add": Clip("iPhone/Chinese/highlight.mov", 6.0, 10.0, 1.4),
        "hl_focus": 0.62,
        "hl_open": Clip("iPhone/Chinese/highlight.mov", 35.5, 45.5, 3.6),
        "trip_add": Clip("iPhone/Chinese/airline_ticket.MP4", 2.5, 8.0, 1.9),
        "trip_detail": Clip("iPhone/Chinese/airline_ticket.MP4", 13.5, 18.5, 1.6),
        "read": Clip("iPhone/Chinese/Add_Article.MP4", 6.0, 9.5, 0.9),
        "trio": ("Mac/Later_list_Chinese.png", "ipad/Chinese/highlight.png", "iPhone/Chinese/airline_ticket.PNG"),
        "mac_shop": Clip("Mac/produces_add_and_price_compare_Chinese.mov", 24.0, 31.5, 1.5),
        "mac_compare": Clip("Mac/produces_add_and_price_compare_Chinese.mov", 48.0, 51.5, 1.0),
        "mac_compare_focus": (0.5, 0.26, 1.25),
        "mac_hl_add": Clip(_MAC_HL, 3.0, 7.4, 1.1),
        "mac_hl_focus": (0.41, 0.42, 1.45),
        "mac_hl_open": Clip(_MAC_HL, 26.8, 38.0, 2.3),
    },
}
