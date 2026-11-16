//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// Inter for Latin (as the promo kit uses Inter Display), Noto Sans JP and SC for
// Japanese and Chinese (the kit's Noto Sans CJK). The CJK families are large, so
// each loads only when a composition in that language first asks for it.
import { loadFont as loadInter } from "@remotion/google-fonts/Inter";
import { loadFont as loadNotoJP } from "@remotion/google-fonts/NotoSansJP";
import { loadFont as loadNotoSC } from "@remotion/google-fonts/NotoSansSC";
import type { Lang } from "./copy";

const inter = loadInter("normal", {
  weights: ["500", "600", "700", "800", "900"],
  subsets: ["latin"],
}).fontFamily;

let japanese: string | null = null;
let chinese: string | null = null;

export const fontFamilyFor = (lang: Lang): string => {
  if (lang === "ja") {
    japanese ??= loadNotoJP("normal", {
      weights: ["500", "700", "900"],
      subsets: ["japanese"],
      ignoreTooManyRequestsWarning: true,
    }).fontFamily;
    return `${inter}, ${japanese}, sans-serif`;
  }
  if (lang === "zh") {
    chinese ??= loadNotoSC("normal", {
      weights: ["500", "700", "900"],
      subsets: ["chinese-simplified"],
      ignoreTooManyRequestsWarning: true,
    }).fontFamily;
    return `${inter}, ${chinese}, sans-serif`;
  }
  return `${inter}, sans-serif`;
};
