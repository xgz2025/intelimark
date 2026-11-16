//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// The words and footage per language. Lines follow the existing promo copy
// (scripts/promo/copy_text.py on the promo-videos branch) and the App Store
// listing; every claim is what the footage shows (the prices, the flight, the
// reminders, the notifications' wording).
//
// Markup for kinetic text: "\n" breaks a line; words split on spaces, or on "|" in
// Chinese and Japanese (which have no spaces); a word in *stars* sits on the coral
// marker (stars may open on one word and close on a later one); "_" keeps a
// marked phrase together as one word.

export type Lang = "en" | "ja" | "zh";

export type Lens = {
  // A screenshot in public/shots and the band of it to magnify, as fractions of
  // the screenshot's height (the full width is shown).
  src: string;
  y0: number;
  y1: number;
};

export type Banner = { title: string; body: string; time: string };

export type Feature = {
  caption: string;
  clip: string; // public/clips
  rate: number; // playback speed, so the clip fills its beat
  lens: Lens;
  banner?: Banner;
  sticker?: string;
};

export type Intent = { icon: "book" | "cart" | "plane"; label: string };

export type Copy = {
  hookA: string;
  hookB: string;
  hookCards: string[]; // public/shots, falling behind the hook
  name: string;
  tagline: string;
  later: string; // the screen in the reveal's phone
  intents: Intent[];
  features: [Feature, Feature, Feature];
  ctaTagline: string;
  ctaFree: string;
  ctaSearch: string;
  // Douyin and RedNote limit posts that send people elsewhere: the Chinese cut
  // says where to search instead (Docs/promo_posting_guide.md).
  url: string | null;
};

const URL = "veloworkspaces.com/laterwise";

export const COPY: Record<Lang, Copy> = {
  en: {
    hookA: "You *save*\neverything.",
    hookB: "Then forget\nit all.",
    hookCards: [
      "en_later",
      "en_trip",
      "en_price",
      "en_highlight",
      "ja_later",
      "ja_price",
      "zh_highlight",
      "ja_highlight",
    ],
    name: "Laterwise",
    tagline: "Brings it back\n*when_it_matters.*",
    later: "en_later",
    intents: [
      { icon: "book", label: "Read" },
      { icon: "cart", label: "Buy" },
      { icon: "plane", label: "Go" },
    ],
    features: [
      {
        caption: "Save a ticket.\nReminded *before_you_fly.*",
        clip: "en_trip",
        rate: 1.65,
        lens: { src: "en_trip", y0: 0.795, y1: 0.985 },
        banner: {
          title: "Munich",
          body: "UA 8870 JFK → MUC · leaves Tuesday, Nov 17, 17:30",
          time: "now",
        },
      },
      {
        caption: "Same_watch. 5_shops.\n*Cheapest_first.*",
        clip: "en_price",
        rate: 1.45,
        lens: { src: "en_price", y0: 0.37, y1: 0.555 },
        sticker: "$26 less",
      },
      {
        caption: "Highlight\n*right_on_the_page.*",
        clip: "en_highlight",
        rate: 2.1,
        lens: { src: "en_highlight", y0: 0.555, y1: 0.745 },
      },
    ],
    ctaTagline: "From saved to done.",
    ctaFree: "Free on iPhone · iPad · Mac",
    ctaSearch: "Find “Laterwise” on the App Store",
    url: URL,
  },
  ja: {
    hookA: "とりあえず|*保存*|。",
    hookB: "そして、\n二度と見ない。",
    hookCards: [
      "ja_later",
      "ja_trip",
      "ja_price",
      "ja_highlight",
      "en_later",
      "en_price",
      "zh_highlight",
      "en_highlight",
    ],
    name: "あとで使う",
    tagline: "保存したものを、\n*必要な時に。*",
    later: "ja_later",
    intents: [
      { icon: "book", label: "読む" },
      { icon: "cart", label: "買う" },
      { icon: "plane", label: "行く" },
    ],
    features: [
      {
        caption: "航空券を保存すると\n*出発前に|リマインド*",
        clip: "ja_trip",
        rate: 1.15,
        lens: { src: "ja_trip", y0: 0.775, y1: 0.955 },
        banner: {
          title: "Munich",
          body: "UA 8870 JFK → MUC · 11月17日 火曜日 17:30発",
          time: "今",
        },
      },
      {
        caption: "同じiPhone、|3ショップ\n*最安値が|一番上に*",
        clip: "ja_price",
        rate: 1.5,
        lens: { src: "ja_price", y0: 0.37, y1: 0.66 },
        sticker: "¥36,100 おトク",
      },
      {
        caption: "ページに\n*直接|ハイライト*",
        clip: "ja_highlight",
        rate: 2.05,
        lens: { src: "ja_highlight", y0: 0.625, y1: 0.765 },
      },
    ],
    ctaTagline: "保存から完了まで",
    ctaFree: "iPhone・iPad・Macで無料",
    ctaSearch: "App Storeで「あとで使う」を検索",
    url: URL,
  },
  zh: {
    hookA: "*收藏*|了\n一大堆…",
    hookB: "然后|再也\n没看过？",
    // No shop's page or product anywhere in the Chinese cut.
    hookCards: [
      "zh_trip",
      "zh_highlight",
      "zh_read",
      "zh_later",
      "en_highlight",
      "ja_highlight",
      "en_trip",
      "ja_trip",
    ],
    name: "留一手",
    tagline: "存下来，\n*该用时|提醒你*",
    later: "zh_later",
    intents: [
      { icon: "book", label: "阅读" },
      { icon: "cart", label: "购买" },
      { icon: "plane", label: "前往" },
    ],
    features: [
      {
        caption: "机票存进来\n*起飞前|准时提醒*",
        clip: "zh_trip",
        rate: 1.4,
        lens: { src: "zh_trip", y0: 0.755, y1: 0.94 },
        banner: {
          title: "Munich",
          body: "UA 8870 JFK → MUC · 11月17日星期二 17:30出发",
          time: "现在",
        },
      },
      {
        caption: "论文先存下\n*今晚|提醒你读*",
        clip: "zh_read",
        rate: 1.45,
        lens: { src: "zh_read", y0: 0.505, y1: 0.715 },
        banner: {
          title: "阅读",
          body: "TEGRA: Text Encoding With Graph and Retrieval Augmentation for Misinformation Detection",
          time: "现在",
        },
      },
      {
        caption: "网页上\n*直接|划重点*",
        clip: "zh_highlight",
        rate: 1.85,
        lens: { src: "zh_highlight", y0: 0.72, y1: 0.97 },
      },
    ],
    ctaTagline: "从保存到完成",
    ctaFree: "iPhone · iPad · Mac 免费下载",
    ctaSearch: "App Store 搜「留一手」",
    url: null,
  },
};

export const isCJK = (lang: Lang) => lang !== "en";
