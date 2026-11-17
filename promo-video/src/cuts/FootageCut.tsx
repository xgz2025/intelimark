//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// The book-pages and grouping cuts (12 s, 360 frames): the recording full screen
// under the hook (0–3 s), the feature in beats on the phone with its detail
// magnified (3–10 s), the question and the app (10–12 s).
import React from "react";
import {
  AbsoluteFill,
  Sequence,
  spring,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { CreamBackdrop } from "../components/Backdrops";
import { SafeZoneGuides } from "../components/Backdrops";
import type { Lang } from "../copy";
import { FeatureBeat } from "../scenes/Features";
import { SAFE_CENTER_X } from "../theme";
import { BOOK, GROUP } from "./copy";
import { EndCard, FullBleedHook } from "./parts";

export const CUT_DURATION = 360;
const HOOK = 84;
const END = 300;
const OVERLAP = 10; // each scene's wipe opens over the end of the one before

export type FootageCutProps = {
  lang: Lang;
  kind: "book" | "group";
  showSafeZones: boolean;
};

const Demo: React.FC<{ lang: Lang; kind: "book" | "group" }> = ({
  lang,
  kind,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const cut = (kind === "book" ? BOOK : GROUP)[lang];
  const beat = (END - HOOK) / cut.beats.length;
  const open = spring({
    frame,
    fps,
    config: { damping: 200 },
    durationInFrames: 14,
  });
  return (
    <AbsoluteFill
      style={{
        clipPath: `circle(${open * 1500}px at ${SAFE_CENTER_X}px 843px)`,
      }}
    >
      <CreamBackdrop />
      {cut.beats.map((feature, i) => (
        <Sequence
          key={feature.clip}
          name={`Beat ${i + 1}`}
          from={i * beat}
          durationInFrames={beat}
        >
          <FeatureBeat feature={feature} lang={lang} duration={beat} />
        </Sequence>
      ))}
    </AbsoluteFill>
  );
};

export const FootageCut: React.FC<FootageCutProps> = ({
  lang,
  kind,
  showSafeZones,
}) => {
  const cut = (kind === "book" ? BOOK : GROUP)[lang];
  return (
    <AbsoluteFill>
      <Sequence name="Hook" durationInFrames={HOOK + OVERLAP}>
        <FullBleedHook
          lang={lang}
          clip={cut.hookClip}
          rate={cut.hookRate}
          hook={cut.hook}
          hook2={cut.hook2}
        />
      </Sequence>
      <Sequence
        name="Feature"
        from={HOOK}
        durationInFrames={END - HOOK + OVERLAP}
      >
        <Demo lang={lang} kind={kind} />
      </Sequence>
      <Sequence
        name="Question and app"
        from={END}
        durationInFrames={CUT_DURATION - END}
      >
        <EndCard lang={lang} question={cut.question} />
      </Sequence>
      {showSafeZones ? <SafeZoneGuides /> : null}
    </AbsoluteFill>
  );
};
