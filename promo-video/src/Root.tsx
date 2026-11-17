//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import React from "react";
import { Composition, Folder } from "remotion";
import type { Lang } from "./copy";
import {
  CUT_DURATION,
  FootageCut,
  type FootageCutProps,
} from "./cuts/FootageCut";
import { ShotsCut, type ShotsCutProps } from "./cuts/ShotsCut";
import {
  LaterwisePromo,
  PROMO_DURATION,
  SCENES,
  type PromoProps,
} from "./LaterwisePromo";
import { CallToAction } from "./scenes/CallToAction";
import { Features } from "./scenes/Features";
import { Hook } from "./scenes/Hook";
import { Reveal } from "./scenes/Reveal";
import { FPS, HEIGHT, WIDTH } from "./theme";

const LANGS: { lang: Lang; id: string }[] = [
  { lang: "en", id: "Laterwise-TikTok-EN" },
  { lang: "ja", id: "Laterwise-TikTok-JA" },
  { lang: "zh", id: "Laterwise-TikTok-ZH" },
];

export const RemotionRoot: React.FC = () => (
  <>
    <Folder name="TikTok">
      {LANGS.map(({ lang, id }) => (
        <Composition
          key={id}
          id={id}
          component={LaterwisePromo}
          width={WIDTH}
          height={HEIGHT}
          fps={FPS}
          durationInFrames={PROMO_DURATION}
          defaultProps={{ lang, showSafeZones: false } satisfies PromoProps}
        />
      ))}
    </Folder>
    {/* The 12-second feature cuts: Screenshot Rescue, book pages, grouping. */}
    <Folder name="Feature-cuts">
      {LANGS.map(({ lang }) => (
        <Composition
          key={`shots-${lang}`}
          id={`Laterwise-Shots-${lang.toUpperCase()}`}
          component={ShotsCut}
          width={WIDTH}
          height={HEIGHT}
          fps={FPS}
          durationInFrames={CUT_DURATION}
          defaultProps={{ lang, showSafeZones: false } satisfies ShotsCutProps}
        />
      ))}
      {LANGS.map(({ lang }) => (
        <Composition
          key={`book-${lang}`}
          id={`Laterwise-Book-${lang.toUpperCase()}`}
          component={FootageCut}
          width={WIDTH}
          height={HEIGHT}
          fps={FPS}
          durationInFrames={CUT_DURATION}
          defaultProps={
            {
              lang,
              kind: "book",
              showSafeZones: false,
            } satisfies FootageCutProps
          }
        />
      ))}
      {LANGS.map(({ lang }) => (
        <Composition
          key={`group-${lang}`}
          id={`Laterwise-Group-${lang.toUpperCase()}`}
          component={FootageCut}
          width={WIDTH}
          height={HEIGHT}
          fps={FPS}
          durationInFrames={CUT_DURATION}
          defaultProps={
            {
              lang,
              kind: "group",
              showSafeZones: false,
            } satisfies FootageCutProps
          }
        />
      ))}
    </Folder>
    {/* Each scene on its own timeline, for editing in the Studio. */}
    <Folder name="Scenes">
      <Composition
        id="Hook"
        component={Hook}
        width={WIDTH}
        height={HEIGHT}
        fps={FPS}
        durationInFrames={SCENES.hook.duration}
        defaultProps={{ lang: "en" as Lang }}
      />
      <Composition
        id="Reveal"
        component={Reveal}
        width={WIDTH}
        height={HEIGHT}
        fps={FPS}
        durationInFrames={SCENES.reveal.duration}
        defaultProps={{ lang: "en" as Lang }}
      />
      <Composition
        id="Features"
        component={Features}
        width={WIDTH}
        height={HEIGHT}
        fps={FPS}
        durationInFrames={SCENES.features.duration}
        defaultProps={{ lang: "en" as Lang }}
      />
      <Composition
        id="CallToAction"
        component={CallToAction}
        width={WIDTH}
        height={HEIGHT}
        fps={FPS}
        durationInFrames={SCENES.cta.duration}
        defaultProps={{ lang: "en" as Lang }}
      />
    </Folder>
  </>
);
