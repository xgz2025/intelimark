//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// The three feature cuts' words and footage, per language (markup as in
// ../copy.ts). Each makes one promise: a hook on screen from the first frame, the
// feature shown, and a question at the end for the comments. The claims follow
// the app's own strings and Docs/save_types.md; the shots cut's categories are the
// app's ("receipts, tickets, recipes and quotes").
import type { Feature, Lang } from "../copy";

export type CutKind = "shots" | "book" | "group";

export type FootageCut = {
  hook: string;
  hook2: string;
  hookClip: string; // public/clips, full screen under the hook
  hookRate: number;
  beats: Feature[];
  question: string;
};

export type ShotsCut = {
  hook: string;
  hook2: string;
  count: string; // the camera roll's counter, as it lands
  countTo: number;
  read: string;
  sort: string;
  categories: [string, string, string, string];
  clear: string;
  local: string;
  question: string;
};

const TILE_SAFE = Array.from(
  { length: 36 },
  (_, i) => `s_${String(i + 1).padStart(2, "0")}`,
);
const TILE_SHOP = Array.from(
  { length: 17 },
  (_, i) => `p_${String(i + 37).padStart(2, "0")}`,
);

// public/tiles, as scripts/prepare-assets.sh names them. The Chinese cut takes only
// the tiles that show no shop's page or product.
export const tilesFor = (lang: Lang): string[] => {
  if (lang === "zh") return TILE_SAFE;
  const mixed: string[] = [];
  TILE_SAFE.forEach((t, i) => {
    mixed.push(t);
    if (i % 2 === 1 && TILE_SHOP[i >> 1]) mixed.push(TILE_SHOP[i >> 1]);
  });
  return mixed;
};

export const SHOTS: Record<Lang, ShotsCut> = {
  en: {
    hook: "Screenshots\nsaved *“for later”*",
    hook2: "…never opened again.",
    count: "screenshots",
    countTo: 2847,
    read: "Laterwise reads\n*every one*",
    sort: "and sorts out the\n*receipts, tickets,\nrecipes and quotes*",
    categories: ["Receipts", "Tickets", "Recipes", "Quotes"],
    clear: "Keep what matters.\n*Clear the rest.*",
    local: "Everything stays on your devices.",
    question: "How many\nscreenshots do\n*you* have?",
  },
  ja: {
    hook: "「あとで見る」つもりの\n*スクショ*",
    hook2: "一度も見返してない…",
    count: "枚のスクショ",
    countTo: 2847,
    read: "「あとで使う」が\n*全部読み取って*",
    sort: "*レシート・チケット・\nレシピ・引用*に仕分け",
    categories: ["レシート", "チケット", "レシピ", "引用"],
    clear: "大事なものは残して\n*あとは写真から削除*",
    local: "すべてデバイス上に残ります",
    question: "あなたのスクショ、\n*何枚*ある？",
  },
  zh: {
    hook: "说好“以后再看”的\n*截图*",
    hook2: "一次都没再打开过…",
    count: "张截图",
    countTo: 2847,
    read: "“留一手”读取\n*每张截图的文字*",
    sort: "整理出\n*收据、票据、|食谱和摘录*",
    categories: ["收据", "票据", "食谱", "摘录"],
    clear: "重要的留下\n*其余从照片清理掉*",
    local: "所有内容都保留在你的设备上",
    question: "你相册里\n有*多少张*截图？",
  },
};

// The English book recording, captioned in Japanese (there's no Japanese one).
const BOOK_EN = {
  sheet: {
    clip: "en_book_sheet",
    rate: 2.6,
    lens: { src: "en_book_sheet", y0: 0.345, y1: 0.485 },
  },
  title: {
    clip: "en_book_title",
    rate: 1.45,
    lens: { src: "en_book_title", y0: 0.545, y1: 0.645 },
  },
  group: {
    clip: "en_book_group",
    rate: 1.75,
    lens: { src: "en_book_group", y0: 0.835, y1: 0.935 },
  },
};

export const BOOK: Record<Lang, FootageCut> = {
  en: {
    hook: "Stop photographing\nbook pages.",
    hook2: "*Do this instead.*",
    hookClip: "en_book_hook",
    hookRate: 2.35,
    beats: [
      { caption: "Saved as one PDF\n*you can search*", ...BOOK_EN.sheet },
      { caption: "Titled with\n*the page numbers*", ...BOOK_EN.title },
      { caption: "Each book gets\n*its own group*", ...BOOK_EN.group },
    ],
    question: "Do you photograph\nbook pages *too*?",
  },
  ja: {
    hook: "本のページ、\nまだ写真で撮ってる？",
    hook2: "*こうすればいい*",
    hookClip: "en_book_hook",
    hookRate: 2.35,
    beats: [
      { caption: "検索できる\n*1つのPDFに*", ...BOOK_EN.sheet },
      { caption: "印刷された\n*ページ番号で命名*", ...BOOK_EN.title },
      { caption: "本ごとに\n*自動でグループに*", ...BOOK_EN.group },
    ],
    question: "本のページ、\n*写真で*撮ってない？",
  },
  zh: {
    hook: "别再拍照\n记书摘了",
    hook2: "*试试这样*",
    hookClip: "zh_book_hook",
    hookRate: 2.8,
    beats: [
      {
        caption: "扫好的书页\n*存成可搜索的PDF*",
        clip: "zh_book_sheet",
        rate: 2.2,
        lens: { src: "zh_book_sheet", y0: 0.345, y1: 0.49 },
      },
      {
        caption: "按书名和页码\n*自动命名*",
        clip: "zh_book_title",
        rate: 1.4,
        lens: { src: "zh_book_title", y0: 0.445, y1: 0.575 },
      },
      {
        caption: "同一本书\n*自动归到一组*",
        clip: "zh_book_group",
        rate: 1.4,
        lens: { src: "zh_book_group", y0: 0.69, y1: 0.79 },
      },
    ],
    question: "你也是\n*拍照*记书摘的吗？",
  },
};

// Shops' pages and products: the Chinese cut is for TikTok, not Douyin or RedNote
// (Docs/promo_posting_guide.md).
export const GROUP: Record<Lang, FootageCut> = {
  en: {
    hook: "Same watch,\nsaved from *5_shops?*",
    hook2: "Watch this.",
    hookClip: "en_group_hook",
    hookRate: 1.15,
    beats: [
      {
        caption: "It finds the\n*same product*",
        clip: "en_group",
        rate: 1.05,
        lens: { src: "en_group", y0: 0.64, y1: 0.84 },
      },
      {
        caption: "…and puts the\n*cheapest first*",
        clip: "en_price",
        rate: 1.15,
        lens: { src: "en_price", y0: 0.37, y1: 0.555 },
        sticker: "$26 less",
      },
    ],
    question: "Which shop\nwould *you* have\nbought from?",
  },
  ja: {
    hook: "同じiPhoneを\n*3ショップ*|で保存したら？",
    hook2: "見てて",
    hookClip: "ja_group_hook",
    hookRate: 0.88,
    beats: [
      {
        caption: "同じ商品を\n*自動でまとめる*",
        clip: "ja_group",
        rate: 1.05,
        lens: { src: "ja_group", y0: 0.645, y1: 0.79 },
      },
      {
        caption: "*最安値*が|一番上に",
        clip: "ja_price",
        rate: 1.15,
        lens: { src: "ja_price", y0: 0.37, y1: 0.66 },
        sticker: "¥36,100 おトク",
      },
    ],
    question: "どこで|*買う派*？",
  },
  zh: {
    hook: "同一台iPhone\n存了*好几家*？",
    hook2: "看这里",
    hookClip: "zh_group_hook",
    hookRate: 1.12,
    beats: [
      {
        caption: "同款商品\n*自动归到一组*",
        clip: "zh_group",
        rate: 1.2,
        lens: { src: "zh_group", y0: 0.645, y1: 0.79 },
      },
      {
        caption: "*最低价*|排第一",
        clip: "zh_price",
        rate: 0.98,
        lens: { src: "zh_price", y0: 0.43, y1: 0.71 },
        sticker: "省 ¥300",
      },
    ],
    question: "你会在|*哪家*买？",
  },
};
