//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// Scene 1 (0–3 s): the problem, as kinetic type on near-black. Saves rain down and
// pile up behind "You save everything."; "Then forget it all." blurs away with
// them; a coral flood carries into the reveal.
import React from "react";
import {
  AbsoluteFill,
  Easing,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { KineticText } from "../components/KineticText";
import { COPY, isCJK, type Lang } from "../copy";
import {
  COLORS,
  CORAL_GRADIENT,
  SAFE,
  SAFE_CENTER_X,
  SAFE_WIDTH,
} from "../theme";

const CARDS = [
  { x: 60, y: 1180, rot: -12 },
  { x: 700, y: 1260, rot: 9 },
  { x: 380, y: 1400, rot: -4 },
  { x: 820, y: 260, rot: 14 },
  { x: -40, y: 250, rot: -16 },
  { x: 560, y: 1560, rot: 16 },
  { x: 150, y: 1600, rot: 6 },
  { x: 880, y: 1640, rot: -10 },
];

export const Hook: React.FC<{ lang: Lang }> = ({ lang }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const copy = COPY[lang];
  const size = isCJK(lang) ? 132 : 142;

  const forget = interpolate(frame, [70, 86], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const flood = interpolate(frame, [80, 90], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.bezier(0.55, 0, 0.75, 0.4),
  });

  return (
    <AbsoluteFill style={{ background: COLORS.ink, overflow: "hidden" }}>
      <AbsoluteFill
        style={{
          background: `radial-gradient(circle at 50% 44%, ${COLORS.coralDeep}40 0%, ${COLORS.ink}00 55%)`,
          opacity: interpolate(frame, [0, 40, 90], [0.6, 1, 0.4]),
        }}
      />

      {/* The pile of saves nobody opens again. */}
      {CARDS.map((card, i) => {
        const land = spring({
          frame: frame - i * 4,
          fps,
          config: { damping: 12, stiffness: 120, mass: 0.8 },
        });
        return (
          <div
            key={i}
            style={{
              position: "absolute",
              left: card.x,
              top: card.y,
              width: 230,
              height: 300,
              borderRadius: 30,
              overflow: "hidden",
              boxShadow: "0 20px 50px rgba(0,0,0,0.5)",
              translate: `0px ${interpolate(land, [0, 1], [-1300, 0]) + forget * 160}px`,
              rotate: `${card.rot + interpolate(land, [0, 1], [40, 0])}deg`,
              opacity: interpolate(forget, [0, 1], [0.4, 0]),
              filter: `blur(${1.5 + forget * 14}px)`,
            }}
          >
            <Img
              src={staticFile(
                `shots/${copy.hookCards[i % copy.hookCards.length]}.jpg`,
              )}
              style={{
                width: 230,
                height: 500,
                objectFit: "cover",
                objectPosition: "top",
              }}
            />
          </div>
        );
      })}

      {/* "You save everything." — on screen from the first frame. */}
      <div
        style={{
          position: "absolute",
          left: SAFE.left,
          top: 640,
          width: SAFE_WIDTH,
          opacity: interpolate(frame, [38, 46], [1, 0], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          }),
          translate: `0px ${interpolate(frame, [38, 46], [0, -120], { extrapolateLeft: "clamp", extrapolateRight: "clamp", easing: Easing.in(Easing.cubic) })}px`,
          scale: interpolate(frame, [38, 46], [1, 0.9], {
            extrapolateLeft: "clamp",
            extrapolateRight: "clamp",
          }),
        }}
      >
        <KineticText
          markup={copy.hookA}
          lang={lang}
          fontSize={size}
          start={-5}
          stagger={5}
          mode="slam"
          color={COLORS.white}
          maxWidth={SAFE_WIDTH}
        />
      </div>

      {/* "Then forget it all." — and it goes. */}
      <div
        style={{
          position: "absolute",
          left: SAFE.left,
          top: 640,
          width: SAFE_WIDTH,
          opacity: interpolate(forget, [0, 1], [1, 0]),
          filter: `blur(${forget * 22}px)`,
          scale: interpolate(forget, [0, 1], [1, 1.12]),
          letterSpacing: `${forget * 0.3}em`,
        }}
      >
        <KineticText
          markup={copy.hookB}
          lang={lang}
          fontSize={size}
          start={45}
          stagger={5}
          mode="slam"
          color={COLORS.white}
          keyTextColor={COLORS.white}
          maxWidth={SAFE_WIDTH}
        />
      </div>

      {/* Coral flood into the reveal. */}
      <AbsoluteFill
        style={{
          background: CORAL_GRADIENT,
          clipPath: `circle(${flood * 1400}px at ${SAFE_CENTER_X}px 843px)`,
        }}
      />
    </AbsoluteFill>
  );
};
