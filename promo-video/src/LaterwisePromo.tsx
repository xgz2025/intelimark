//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// The 20-second TikTok promo: four scenes on one 600-frame timeline (30 fps).
import React from "react";
import { AbsoluteFill, Sequence } from "remotion";
import { SafeZoneGuides } from "./components/Backdrops";
import type { Lang } from "./copy";
import { CallToAction } from "./scenes/CallToAction";
import { Features } from "./scenes/Features";
import { Hook } from "./scenes/Hook";
import { Reveal } from "./scenes/Reveal";
import { COLORS } from "./theme";

export type PromoProps = { lang: Lang; showSafeZones: boolean };

export const SCENES = {
  hook: { from: 0, duration: 90 },
  reveal: { from: 90, duration: 150 },
  features: { from: 240, duration: 240 },
  cta: { from: 480, duration: 120 },
} as const;

export const PROMO_DURATION = 600;

export const LaterwisePromo: React.FC<PromoProps> = ({
  lang,
  showSafeZones,
}) => (
  <AbsoluteFill style={{ background: COLORS.ink }}>
    <Sequence name="Hook" durationInFrames={90}>
      <Hook lang={lang} />
    </Sequence>
    <Sequence name="Product Reveal" from={90} durationInFrames={150}>
      <Reveal lang={lang} />
    </Sequence>
    <Sequence name="Key Features" from={240} durationInFrames={240}>
      <Features lang={lang} />
    </Sequence>
    <Sequence name="Call to Action" from={480} durationInFrames={120}>
      <CallToAction lang={lang} />
    </Sequence>
    {showSafeZones ? <SafeZoneGuides /> : null}
  </AbsoluteFill>
);
