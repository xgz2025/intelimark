//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// Scene 3 (8–16 s): three features, 80 frames each. Each beat whips its phone in
// on a real screen recording, a short caption punches in above it, a lens pops out
// magnifying the UI detail, and the trip's notification (or the price saved) lands
// on top; then the phone whips out for the next. Story-style progress bars count
// the three.
import React from "react";
import { Video } from "@remotion/media";
import {
  AbsoluteFill,
  Easing,
  interpolate,
  Sequence,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { CreamBackdrop } from "../components/Backdrops";
import { Banner } from "../components/Banner";
import { KineticText } from "../components/KineticText";
import { Lens, lensHeight } from "../components/Lens";
import { Phone, phoneHeight } from "../components/Phone";
import { COPY, isCJK, type Feature, type Lang } from "../copy";
import { fontFamilyFor } from "../fonts";
import {
  COLORS,
  CORAL_GRADIENT,
  SAFE,
  SAFE_BOTTOM_EDGE,
  SAFE_CENTER_X,
  SAFE_WIDTH,
} from "../theme";

export const BEAT = 80;

const PHONE_W = 452;
const PHONE_H = phoneHeight(PHONE_W);
const PHONE_TOP = SAFE_BOTTOM_EDGE - PHONE_H - 20;
const LENS_W = 760;

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

// One beat: also used by the feature cuts (src/cuts), with longer durations.
export const FeatureBeat: React.FC<{
  feature: Feature;
  lang: Lang;
  duration?: number;
}> = ({ feature, lang, duration = BEAT }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  // Starts a few frames "early" so a beat is already arriving on its first frame.
  const enter = spring({
    frame: frame + 4,
    fps,
    config: { damping: 17, stiffness: 150, mass: 0.8 },
  });
  const exit = interpolate(frame, [duration - 9, duration], [0, 1], {
    ...clamp,
    easing: Easing.in(Easing.cubic),
  });
  const lensIn = spring({
    frame: frame - Math.round(duration * 0.35),
    fps,
    config: { damping: 13, stiffness: 160, mass: 0.7 },
  });
  const bannerIn = spring({
    frame: frame - Math.round(duration * 0.55),
    fps,
    config: { damping: 15, stiffness: 150, mass: 0.8 },
  });
  const stickerIn = spring({
    frame: frame - Math.round(duration * 0.575),
    fps,
    config: { damping: 9, stiffness: 200, mass: 0.6 },
  });
  const lensH = lensHeight(feature.lens, LENS_W);
  const lensTop = Math.min(1090, SAFE_BOTTOM_EDGE - 30 - lensH);
  const motionBlur = Math.abs(1 - enter) * 10 + exit * 14;

  return (
    <AbsoluteFill>
      {/* Caption. */}
      <div
        style={{
          position: "absolute",
          left: SAFE.left,
          top: SAFE.top + 48,
          width: SAFE_WIDTH,
          opacity: 1 - exit,
          translate: `${exit * -160}px 0px`,
        }}
      >
        <KineticText
          markup={feature.caption}
          lang={lang}
          fontSize={isCJK(lang) ? 76 : 82}
          weight={900}
          start={-2}
          stagger={3}
          maxWidth={SAFE_WIDTH}
        />
      </div>

      {/* The phone, playing the recording. */}
      <div
        style={{
          position: "absolute",
          left: SAFE_CENTER_X - PHONE_W / 2,
          top: PHONE_TOP,
          perspective: 2000,
        }}
      >
        <div
          style={{
            translate: `${interpolate(enter, [0, 1], [820, 0]) + exit * -1000}px 0px`,
            transform: `rotateY(${interpolate(enter, [0, 1], [-38, 0]) + exit * 30}deg)`,
            scale: interpolate(frame, [0, duration], [0.97, 1.03]),
            filter: `blur(${motionBlur}px)`,
          }}
        >
          <Phone width={PHONE_W}>
            <Video
              src={staticFile(`clips/${feature.clip}.mp4`)}
              muted
              playbackRate={feature.rate}
              objectFit="cover"
              style={{ width: "100%", height: "100%" }}
            />
          </Phone>
        </div>
      </div>

      {/* The detail, magnified. */}
      <div
        style={{
          position: "absolute",
          left: SAFE_CENTER_X - LENS_W / 2,
          top: lensTop,
          opacity: interpolate(lensIn, [0, 0.2], [0, 1], clamp) * (1 - exit),
          scale: interpolate(lensIn, [0, 1], [0.35, 1]),
          translate: `${exit * -700}px ${interpolate(lensIn, [0, 1], [120, 0])}px`,
          rotate: `${interpolate(lensIn, [0, 1], [-6, -1.5])}deg`,
        }}
      >
        <Lens lens={feature.lens} width={LENS_W} />
      </div>

      {feature.banner ? (
        <div
          style={{
            position: "absolute",
            left: SAFE_CENTER_X - 410,
            top: PHONE_TOP + 24,
            opacity:
              interpolate(bannerIn, [0, 0.3], [0, 1], clamp) * (1 - exit),
            translate: `${exit * -500}px ${interpolate(bannerIn, [0, 1], [-260, 0])}px`,
            scale: interpolate(bannerIn, [0, 1], [0.9, 1]),
          }}
        >
          <Banner banner={feature.banner} lang={lang} width={820} />
        </div>
      ) : null}

      {feature.sticker ? (
        <div
          style={{
            position: "absolute",
            right: SAFE.right + 6,
            top: lensTop - 92,
            padding: "18px 34px",
            borderRadius: 999,
            background: CORAL_GRADIENT,
            color: COLORS.white,
            fontFamily: fontFamilyFor(lang),
            fontSize: 56,
            fontWeight: 900,
            letterSpacing: "-0.02em",
            boxShadow:
              "0 18px 40px rgba(232, 56, 106, 0.45), 0 0 0 5px rgba(255,255,255,0.9)",
            opacity:
              interpolate(stickerIn, [0, 0.2], [0, 1], clamp) * (1 - exit),
            scale: interpolate(stickerIn, [0, 1], [0, 1]),
            rotate: `${interpolate(stickerIn, [0, 1], [-40, -7])}deg`,
          }}
        >
          {feature.sticker}
        </div>
      ) : null}
    </AbsoluteFill>
  );
};

export const Features: React.FC<{ lang: Lang }> = ({ lang }) => {
  const frame = useCurrentFrame();
  const copy = COPY[lang];
  const gap = 14;
  const barW = (SAFE_WIDTH - 2 * gap) / 3;

  return (
    <AbsoluteFill>
      <CreamBackdrop />

      {/* Story-style progress: which of the three features this is. */}
      {copy.features.map((_, i) => (
        <div
          key={i}
          style={{
            position: "absolute",
            left: SAFE.left + i * (barW + gap),
            top: SAFE.top,
            width: barW,
            height: 10,
            borderRadius: 99,
            background: "rgba(24, 24, 28, 0.12)",
            overflow: "hidden",
          }}
        >
          <div
            style={{
              width: "100%",
              height: "100%",
              background: CORAL_GRADIENT,
              transformOrigin: "0% 50%",
              scale: `${interpolate(frame, [i * BEAT, (i + 1) * BEAT], [0, 1], clamp)} 1`,
            }}
          />
        </div>
      ))}

      <Sequence name="Feature 1" durationInFrames={BEAT}>
        <FeatureBeat feature={copy.features[0]} lang={lang} />
      </Sequence>
      <Sequence name="Feature 2" from={BEAT} durationInFrames={BEAT}>
        <FeatureBeat feature={copy.features[1]} lang={lang} />
      </Sequence>
      <Sequence name="Feature 3" from={2 * BEAT} durationInFrames={BEAT}>
        <FeatureBeat feature={copy.features[2]} lang={lang} />
      </Sequence>
    </AbsoluteFill>
  );
};
