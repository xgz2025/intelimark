//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// Pieces the feature cuts share: the full-screen hook, the camera roll racing past,
// the ending (a question for the comments, then the app), and the shots cut's
// category icons.
import React from "react";
import { Video } from "@remotion/media";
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
import { CoralBackdrop } from "../components/Backdrops";
import { SearchIcon } from "../components/Icons";
import { KineticText } from "../components/KineticText";
import { COPY, isCJK, type Lang } from "../copy";
import { fontFamilyFor } from "../fonts";
import { COLORS, SAFE, SAFE_CENTER_X, SAFE_WIDTH, WIDTH } from "../theme";

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

// The hook's words over the footage: the first line already landing on the first
// frame, the second a beat later.
export const HookWords: React.FC<{
  lang: Lang;
  hook: string;
  hook2: string;
  hook2At?: number;
}> = ({ lang, hook, hook2, hook2At = 34 }) => {
  const cjk = isCJK(lang);
  return (
    <>
      <AbsoluteFill
        style={{
          background:
            "linear-gradient(180deg, rgba(12,12,14,0.86) 0%, rgba(12,12,14,0.6) 32%, rgba(12,12,14,0) 62%)",
        }}
      />
      <div
        style={{
          position: "absolute",
          left: SAFE.left,
          top: SAFE.top + 40,
          width: SAFE_WIDTH,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 26,
          textShadow: "0 6px 30px rgba(0,0,0,0.45)",
        }}
      >
        <KineticText
          markup={hook}
          lang={lang}
          fontSize={cjk ? 94 : 100}
          start={-5}
          stagger={3}
          mode="slam"
          color={COLORS.white}
          maxWidth={SAFE_WIDTH}
        />
        <KineticText
          markup={hook2}
          lang={lang}
          fontSize={cjk ? 72 : 76}
          start={hook2At}
          stagger={3}
          mode="slam"
          color={COLORS.white}
          maxWidth={SAFE_WIDTH}
        />
      </div>
    </>
  );
};

// A recording filling the screen, easing in from a little closer.
export const FullBleedHook: React.FC<{
  lang: Lang;
  clip: string;
  rate: number;
  hook: string;
  hook2: string;
}> = ({ lang, clip, rate, hook, hook2 }) => {
  const frame = useCurrentFrame();
  return (
    <AbsoluteFill style={{ background: COLORS.ink, overflow: "hidden" }}>
      <AbsoluteFill
        style={{
          scale: interpolate(frame, [0, 90], [1.14, 1.0], {
            ...clamp,
            easing: Easing.out(Easing.cubic),
          }),
        }}
      >
        <Video
          src={staticFile(`clips/${clip}.mp4`)}
          muted
          playbackRate={rate}
          objectFit="cover"
          style={{ width: "100%", height: "100%" }}
        />
      </AbsoluteFill>
      <HookWords lang={lang} hook={hook} hook2={hook2} />
    </AbsoluteFill>
  );
};

// The Photos grid racing past, a blur of screenshots, braking to a stop.
const COLS = 4;
const GAP = 4;
const TILE = (WIDTH - GAP * (COLS - 1)) / COLS;
const TRAVEL = 9000;

export const CameraRoll: React.FC<{ tiles: string[]; stopAt: number }> = ({
  tiles,
  stopAt,
}) => {
  const frame = useCurrentFrame();
  const p = Math.min(1, Math.max(0, frame / stopAt));
  const offset = TRAVEL * (1 - (1 - p) ** 3);
  const velocity = p < 1 ? ((3 * TRAVEL) / stopAt) * (1 - p) ** 2 : 0;
  const row = TILE + GAP;
  const first = Math.floor(-offset / row) - 1;
  const rows = Math.ceil(1920 / row) + 2;
  const cells: React.ReactNode[] = [];
  for (let r = first; r < first + rows; r++) {
    for (let c = 0; c < COLS; c++) {
      // A fixed shuffle, so neighbouring tiles differ.
      const k = Math.abs((r * 7 + c * 13 + r * c * 3) % tiles.length);
      cells.push(
        <Img
          key={`${r}-${c}`}
          src={staticFile(`tiles/${tiles[k]}.jpg`)}
          style={{
            position: "absolute",
            left: c * row,
            top: r * row + offset,
            width: TILE,
            height: TILE,
            objectFit: "cover",
          }}
        />,
      );
    }
  }
  return (
    <AbsoluteFill
      style={{
        background: COLORS.white,
        filter: `blur(${Math.min(10, velocity / 70)}px)`,
      }}
    >
      {cells}
    </AbsoluteFill>
  );
};

// The ending: coral floods in; the question people answer in the comments; the app.
export const EndCard: React.FC<{ lang: Lang; question: string }> = ({
  lang,
  question,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const copy = COPY[lang];
  const cjk = isCJK(lang);
  const font = fontFamilyFor(lang);
  const flood = spring({
    frame,
    fps,
    config: { damping: 200 },
    durationInFrames: 12,
  });
  const app = spring({
    frame: frame - 16,
    fps,
    config: { damping: 12, stiffness: 160, mass: 0.7 },
  });
  const rest = spring({ frame: frame - 26, fps, config: { damping: 200 } });
  const float = Math.sin(frame / 14) * 5;

  return (
    <AbsoluteFill
      style={{
        clipPath: `circle(${flood * 1500}px at ${SAFE_CENTER_X}px 843px)`,
      }}
    >
      <CoralBackdrop />
      <div
        style={{
          position: "absolute",
          left: SAFE.left,
          top: SAFE.top + 190,
          width: SAFE_WIDTH,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          fontFamily: font,
          color: COLORS.white,
          translate: `0px ${float}px`,
        }}
      >
        <KineticText
          markup={question}
          lang={lang}
          fontSize={cjk ? 104 : 108}
          start={3}
          stagger={3}
          mode="slam"
          color={COLORS.white}
          keyColor={COLORS.white}
          keyTextColor={COLORS.coralDeep}
          maxWidth={SAFE_WIDTH}
          style={{ textShadow: "0 8px 30px rgba(120, 20, 40, 0.3)" }}
        />
        <div
          style={{
            marginTop: 110,
            display: "flex",
            alignItems: "center",
            gap: 30,
            opacity: interpolate(app, [0, 0.3], [0, 1], clamp),
            scale: interpolate(app, [0, 1], [0.6, 1]),
          }}
        >
          <Img
            src={staticFile("icon.png")}
            style={{
              width: 168,
              height: 168,
              borderRadius: 40,
              boxShadow:
                "0 0 0 6px rgba(255,255,255,0.35), 0 24px 50px rgba(120, 20, 40, 0.4)",
            }}
          />
          <div
            style={{
              fontSize: cjk ? 112 : 116,
              fontWeight: 900,
              letterSpacing: cjk ? "0.04em" : "-0.045em",
            }}
          >
            {copy.name}
          </div>
        </div>
        <div
          style={{
            marginTop: 40,
            fontSize: 46,
            fontWeight: 700,
            opacity: interpolate(rest, [0, 1], [0, 1]),
            translate: `0px ${interpolate(rest, [0, 1], [30, 0])}px`,
          }}
        >
          {copy.ctaFree}
        </div>
        <div
          style={{
            marginTop: 30,
            display: "flex",
            alignItems: "center",
            gap: 16,
            padding: "20px 38px",
            borderRadius: 999,
            background: COLORS.white,
            color: COLORS.coralDeep,
            fontSize: cjk ? 42 : 38,
            fontWeight: 800,
            whiteSpace: "nowrap",
            boxShadow: "0 18px 40px rgba(120, 20, 40, 0.25)",
            opacity: interpolate(rest, [0, 1], [0, 1]),
            scale: interpolate(rest, [0, 1], [0.8, 1]),
          }}
        >
          <SearchIcon size={40} color={COLORS.coralDeep} />
          {copy.ctaSearch}
        </div>
      </div>
    </AbsoluteFill>
  );
};

// Screenshot Rescue's four kinds, as the app names them.
type IconProps = { size: number; color: string };

const ReceiptIcon: React.FC<IconProps> = ({ size, color }) => (
  <svg
    width={size}
    height={size}
    viewBox="0 0 24 24"
    fill="none"
    stroke={color}
    strokeWidth={2}
    strokeLinejoin="round"
    strokeLinecap="round"
  >
    <path d="M5 2.5h14v19l-2.3-1.5-2.4 1.5-2.3-1.5-2.3 1.5-2.4-1.5L5 21.5z" />
    <path d="M8.5 7.5h7M8.5 11h7M8.5 14.5h4.5" />
  </svg>
);

const TicketIcon: React.FC<IconProps> = ({ size, color }) => (
  <svg
    width={size}
    height={size}
    viewBox="0 0 24 24"
    fill="none"
    stroke={color}
    strokeWidth={2}
    strokeLinejoin="round"
    strokeLinecap="round"
  >
    <path d="M3 7a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v2.5a2.5 2.5 0 0 0 0 5V17a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-2.5a2.5 2.5 0 0 0 0-5z" />
    <path d="M14.5 5.5v2M14.5 11v2M14.5 16.5v2" />
  </svg>
);

const RecipeIcon: React.FC<IconProps> = ({ size, color }) => (
  <svg
    width={size}
    height={size}
    viewBox="0 0 24 24"
    fill="none"
    stroke={color}
    strokeWidth={2}
    strokeLinejoin="round"
    strokeLinecap="round"
  >
    <path d="M7 2.5v6.5a2.5 2.5 0 0 0 5 0V2.5M9.5 2.5v19" />
    <path d="M17 21.5V2.5c-2 1.5-3 4-3 7.5v3h3" />
  </svg>
);

const QuoteIcon: React.FC<IconProps> = ({ size, color }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill={color}>
    <path d="M4 18.5V13c0-4 2-7.2 5.5-8.5l.9 1.6C8.4 7.2 7.6 8.8 7.5 11H10v7.5zM13.5 18.5V13c0-4 2-7.2 5.5-8.5l.9 1.6c-2 1.1-2.8 2.7-2.9 4.9h2.5v7.5z" />
  </svg>
);

export const CategoryIcon: React.FC<IconProps & { index: number }> = ({
  index,
  ...rest
}) =>
  index === 0 ? (
    <ReceiptIcon {...rest} />
  ) : index === 1 ? (
    <TicketIcon {...rest} />
  ) : index === 2 ? (
    <RecipeIcon {...rest} />
  ) : (
    <QuoteIcon {...rest} />
  );

export const TrashIcon: React.FC<IconProps & { lid: number }> = ({
  size,
  color,
  lid,
}) => (
  <svg
    width={size}
    height={size}
    viewBox="0 0 24 24"
    fill="none"
    stroke={color}
    strokeWidth={1.8}
    strokeLinejoin="round"
    strokeLinecap="round"
  >
    <g transform={`translate(0 ${-3.5 * lid}) rotate(${-14 * lid} 20.5 6)`}>
      <path d="M3.5 6h17M9 6V3.8h6V6" />
    </g>
    <path d="M5.5 6l1.2 14.2a1.5 1.5 0 0 0 1.5 1.3h7.6a1.5 1.5 0 0 0 1.5-1.3L18.5 6M10 10v7.5M14 10v7.5" />
  </svg>
);
