//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// The Screenshot Rescue cut (12 s, 360 frames). The camera roll races past under
// the hook (0–3.2 s). Then, as the app does it: every screenshot is read (in Chinese,
// on the app's own Screenshot Rescue sheet; there's no recording of it in the other
// languages, so they show the reading as a scan), sorted into the app's four kinds,
// and the rest cleared from Photos (3.2–10 s). The question and the app (10–12 s).
// The tiles are the screenshots repository's real screens.
import React from "react";
import {
  AbsoluteFill,
  Easing,
  Img,
  interpolate,
  Sequence,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { CreamBackdrop, SafeZoneGuides } from "../components/Backdrops";
import { KineticText } from "../components/KineticText";
import { Lens } from "../components/Lens";
import { Phone } from "../components/Phone";
import { isCJK, type Lang } from "../copy";
import { fontFamilyFor } from "../fonts";
import {
  COLORS,
  CORAL_GRADIENT,
  SAFE,
  SAFE_BOTTOM_EDGE,
  SAFE_CENTER_X,
  SAFE_WIDTH,
} from "../theme";
import { SHOTS, tilesFor } from "./copy";
import {
  CameraRoll,
  CategoryIcon,
  EndCard,
  HookWords,
  TrashIcon,
} from "./parts";

const HOOK = 96;
const END = 300;
const OVERLAP = 10;
const DEMO = END - HOOK; // 204

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

export type ShotsCutProps = { lang: Lang; showSafeZones: boolean };

const Hook: React.FC<{ lang: Lang }> = ({ lang }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const copy = SHOTS[lang];
  const count = Math.round(
    interpolate(frame, [0, 62], [0, copy.countTo], {
      ...clamp,
      easing: Easing.out(Easing.cubic),
    }),
  );
  const landed = spring({
    frame: frame - 62,
    fps,
    config: { damping: 9, stiffness: 220, mass: 0.6 },
  });
  const number = count.toLocaleString("en-US");
  return (
    <AbsoluteFill style={{ overflow: "hidden" }}>
      <CameraRoll tiles={tilesFor(lang)} stopAt={66} />
      <HookWords lang={lang} hook={copy.hook} hook2={copy.hook2} hook2At={40} />
      <div
        style={{
          position: "absolute",
          left: SAFE.left,
          width: SAFE_WIDTH,
          top: 1180,
          display: "flex",
          justifyContent: "center",
        }}
      >
        <div
          style={{
            padding: "24px 44px",
            borderRadius: 999,
            background: "rgba(24, 24, 28, 0.82)",
            backdropFilter: "blur(20px)",
            color: COLORS.white,
            fontFamily: fontFamilyFor(lang),
            fontSize: 64,
            fontWeight: 900,
            letterSpacing: "-0.02em",
            fontVariantNumeric: "tabular-nums",
            boxShadow: "0 20px 50px rgba(0,0,0,0.4)",
            scale:
              1 + interpolate(landed, [0, 1], [0, 0.08]) * (1 - landed) * 4,
          }}
        >
          <span style={{ color: COLORS.coral }}>{number}</span>
          {isCJK(lang) ? "" : " "}
          {copy.count}
        </div>
      </div>
    </AbsoluteFill>
  );
};

// The twelve screenshots on screen, and the four kinds they're sorted into.
const GRID_COLS = 3;
const TILE = 220;
const TILE_GAP = 22;
const GRID_W = GRID_COLS * TILE + (GRID_COLS - 1) * TILE_GAP; // 704
const GRID_LEFT = SAFE_CENTER_X - GRID_W / 2;
const GRID_TOP = 540;
const CARD_W = (GRID_W - TILE_GAP) / 2;
const CARD_H = 290;
const CARD_TOP = 560;
const PILE_Y = 1280;

const tileHome = (i: number) => ({
  x: GRID_LEFT + (i % GRID_COLS) * (TILE + TILE_GAP) + TILE / 2,
  y: GRID_TOP + Math.floor(i / GRID_COLS) * (TILE + TILE_GAP) + TILE / 2,
});
const cardCenter = (c: number) => ({
  x: GRID_LEFT + (c % 2) * (CARD_W + TILE_GAP) + CARD_W / 2,
  y: CARD_TOP + Math.floor(c / 2) * (CARD_H + TILE_GAP) + CARD_H / 2,
});

const Caption: React.FC<{
  lang: Lang;
  markup: string;
  from: number;
  to: number;
}> = ({ lang, markup, from, to }) => {
  const frame = useCurrentFrame();
  return (
    <Sequence from={from} durationInFrames={to - from} layout="none">
      <div
        style={{
          position: "absolute",
          left: SAFE.left,
          top: SAFE.top + 30,
          width: SAFE_WIDTH,
          opacity: interpolate(frame, [to - 6, to], [1, 0], clamp),
        }}
      >
        <KineticText
          markup={markup}
          lang={lang}
          fontSize={isCJK(lang) ? 76 : 80}
          start={-2}
          stagger={3}
          maxWidth={SAFE_WIDTH}
        />
      </div>
    </Sequence>
  );
};

const Demo: React.FC<{ lang: Lang }> = ({ lang }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const copy = SHOTS[lang];
  const font = fontFamilyFor(lang);
  const tiles = tilesFor(lang);
  const zh = lang === "zh";
  const open = spring({
    frame,
    fps,
    config: { damping: 200 },
    durationInFrames: 14,
  });
  // In Chinese the reading is shown on the app's own sheet first; the tiles arrive after.
  const tilesFrom = zh ? 70 : 0;
  const scan = interpolate(frame, [14, 60], [0, 1], clamp);
  const scanY = GRID_TOP - 30 + scan * (4 * (TILE + TILE_GAP) + 40);
  const phoneIn = spring({
    frame,
    fps,
    config: { damping: 16, stiffness: 130 },
  });
  const phoneOut = interpolate(frame, [62, 72], [0, 1], {
    ...clamp,
    easing: Easing.in(Easing.cubic),
  });
  const trash = spring({
    frame: frame - 150,
    fps,
    config: { damping: 12, stiffness: 170 },
  });
  // The lid lifts while the screenshots drop in (0 shut, 1 open).
  const lid = interpolate(frame, [158, 164, 186, 194], [0, 1, 1, 0], clamp);

  return (
    <AbsoluteFill
      style={{
        clipPath: `circle(${open * 1500}px at ${SAFE_CENTER_X}px 843px)`,
      }}
    >
      <CreamBackdrop />

      <Caption lang={lang} markup={copy.read} from={0} to={72} />
      <Caption lang={lang} markup={copy.sort} from={72} to={150} />
      <Caption lang={lang} markup={copy.clear} from={150} to={DEMO + OVERLAP} />

      {zh ? (
        // The app's Screenshot Rescue sheet, its promise magnified.
        <div
          style={{
            position: "absolute",
            left: SAFE_CENTER_X - 230,
            top: 470,
            opacity: 1 - phoneOut,
            translate: `${phoneOut * -900}px ${interpolate(phoneIn, [0, 1], [1100, 0])}px`,
          }}
        >
          <Phone width={460} island>
            <Img
              src={staticFile("shots/zh_rescue.jpg")}
              style={{ width: "100%", height: "100%" }}
            />
          </Phone>
          <div
            style={{
              position: "absolute",
              left: 230 - 380,
              top: 300,
              scale: interpolate(
                spring({ frame: frame - 22, fps, config: { damping: 13 } }),
                [0, 1],
                [0.3, 1],
              ),
              opacity: interpolate(frame, [22, 26], [0, 1], clamp),
              rotate: "-1.5deg",
            }}
          >
            <Lens
              lens={{ src: "zh_rescue", y0: 0.195, y1: 0.305 }}
              width={760}
            />
          </div>
        </div>
      ) : null}

      {/* The four kinds. */}
      {copy.categories.map((label, c) => {
        const at = cardCenter(c);
        const s = spring({
          frame: frame - 76 - c * 4,
          fps,
          config: { damping: 12, stiffness: 170, mass: 0.7 },
        });
        // A bump as each card takes its screenshots.
        const bump = [0, 1].reduce(
          (acc, j) =>
            acc +
            interpolate(
              frame,
              [
                102 + (c * 2 + j) * 5,
                106 + (c * 2 + j) * 5,
                112 + (c * 2 + j) * 5,
              ],
              [0, 0.06, 0],
              clamp,
            ),
          0,
        );
        return (
          <div
            key={label}
            style={{
              position: "absolute",
              left: at.x - CARD_W / 2,
              top: at.y - CARD_H / 2,
              width: CARD_W,
              height: CARD_H,
              borderRadius: 40,
              background: COLORS.white,
              boxShadow:
                "0 24px 50px rgba(120, 40, 30, 0.16), 0 0 0 3px rgba(250, 107, 97, 0.18)",
              display: "flex",
              flexDirection: "column",
              alignItems: "center",
              justifyContent: "center",
              gap: 22,
              opacity: interpolate(s, [0, 0.25], [0, 1], clamp),
              scale: interpolate(s, [0, 1], [0.4, 1]) + bump,
            }}
          >
            <div
              style={{
                width: 112,
                height: 112,
                borderRadius: 999,
                background: CORAL_GRADIENT,
                display: "flex",
                alignItems: "center",
                justifyContent: "center",
                boxShadow: "0 12px 26px rgba(232, 56, 106, 0.35)",
              }}
            >
              <CategoryIcon index={c} size={60} color={COLORS.white} />
            </div>
            <div
              style={{
                fontFamily: font,
                fontSize: 52,
                fontWeight: 800,
                color: COLORS.ink,
              }}
            >
              {label}
            </div>
          </div>
        );
      })}

      {/* The screenshots: read, sorted, the rest cleared. */}
      {Array.from({ length: 12 }, (_, i) => {
        const home = tileHome(i);
        const arrive = spring({
          frame: frame - tilesFrom - i * 1.5,
          fps,
          config: { damping: 14, stiffness: 170 },
        });
        const scanned = scanY > home.y && !zh;
        const check = spring({
          frame:
            frame -
            (14 +
              ((home.y - GRID_TOP + 30) / (4 * (TILE + TILE_GAP) + 40)) * 46),
          fps,
          config: { damping: 12 },
        });
        const toCard = i < 8;
        const go = toCard ? 100 + i * 5 : 132 + (i - 8) * 3;
        const fly = spring({
          frame: frame - go,
          fps,
          config: { damping: 16, stiffness: 140, mass: 0.8 },
        });
        const target = toCard
          ? cardCenter(Math.floor(i / 2))
          : { x: SAFE_CENTER_X - 120 + (i - 8) * 80, y: PILE_Y };
        const drop = toCard
          ? 0
          : spring({
              frame: frame - 160 - (i - 8) * 4,
              fps,
              config: { damping: 200 },
              durationInFrames: 14,
            });
        const x =
          interpolate(fly, [0, 1], [home.x, target.x]) +
          interpolate(drop, [0, 1], [0, SAFE_CENTER_X - target.x]);
        const y =
          interpolate(fly, [0, 1], [home.y, target.y]) +
          interpolate(drop, [0, 1], [0, 90]);
        const scale =
          interpolate(arrive, [0, 1], [0.4, 1]) *
          (toCard
            ? interpolate(fly, [0, 1], [1, 0.25])
            : interpolate(fly, [0, 1], [1, 0.42])) *
          (1 - drop);
        const opacity =
          interpolate(arrive, [0, 0.3], [0, 1], clamp) *
          (toCard ? interpolate(fly, [0.6, 1], [1, 0], clamp) : 1);
        return (
          <div
            key={i}
            style={{
              position: "absolute",
              left: x - TILE / 2,
              top: y - TILE / 2,
              width: TILE,
              height: TILE,
              borderRadius: 26,
              overflow: "hidden",
              boxShadow: "0 14px 30px rgba(40, 20, 20, 0.22)",
              opacity,
              scale,
              rotate: `${interpolate(fly, [0, 1], [0, (i % 2 ? 1 : -1) * 10])}deg`,
            }}
          >
            <Img
              src={staticFile(`tiles/${tiles[(i * 5 + 3) % tiles.length]}.jpg`)}
              style={{ width: TILE, height: TILE, objectFit: "cover" }}
            />
            {!zh ? (
              <div
                style={{
                  position: "absolute",
                  right: 12,
                  top: 12,
                  width: 54,
                  height: 54,
                  borderRadius: 999,
                  background: CORAL_GRADIENT,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  scale: scanned ? check : 0,
                  boxShadow: "0 6px 14px rgba(232, 56, 106, 0.4)",
                }}
              >
                <svg
                  width={30}
                  height={30}
                  viewBox="0 0 24 24"
                  fill="none"
                  stroke="#fff"
                  strokeWidth={3.2}
                  strokeLinecap="round"
                  strokeLinejoin="round"
                >
                  <path d="M5 12.5l4.5 4.5L19 7.5" />
                </svg>
              </div>
            ) : null}
          </div>
        );
      })}

      {/* The scan reading each screenshot (English and Japanese). */}
      {!zh ? (
        <div
          style={{
            position: "absolute",
            left: GRID_LEFT - 30,
            width: GRID_W + 60,
            top: scanY - 70,
            height: 80,
            opacity: interpolate(frame, [12, 16, 58, 64], [0, 1, 1, 0], clamp),
            background: `linear-gradient(180deg, rgba(250,107,97,0) 0%, rgba(250,107,97,0.28) 100%)`,
            borderBottom: `6px solid ${COLORS.coral}`,
            boxShadow: `0 8px 24px ${COLORS.coral}`,
            borderRadius: 6,
          }}
        />
      ) : null}

      {/* Cleared from Photos. */}
      <div
        style={{
          position: "absolute",
          left: SAFE_CENTER_X - 75,
          top: PILE_Y + 20,
          width: 150,
          height: 150,
          borderRadius: 999,
          background: COLORS.white,
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          boxShadow: "0 18px 40px rgba(120, 40, 30, 0.2)",
          opacity: interpolate(trash, [0, 0.3], [0, 1], clamp),
          scale: interpolate(trash, [0, 1], [0.3, 1]),
        }}
      >
        <TrashIcon size={86} color={COLORS.coralDeep} lid={lid} />
      </div>
      <div
        style={{
          position: "absolute",
          left: SAFE.left,
          width: SAFE_WIDTH,
          top: SAFE_BOTTOM_EDGE - 56,
          textAlign: "center",
          fontFamily: font,
          fontSize: 36,
          fontWeight: 600,
          color: COLORS.grey,
          opacity: interpolate(frame, [168, 178], [0, 1], clamp),
        }}
      >
        {copy.local}
      </div>
    </AbsoluteFill>
  );
};

export const ShotsCut: React.FC<ShotsCutProps> = ({ lang, showSafeZones }) => (
  <AbsoluteFill>
    <Sequence name="Hook" durationInFrames={HOOK + OVERLAP}>
      <Hook lang={lang} />
    </Sequence>
    <Sequence
      name="Read, sort, clear"
      from={HOOK}
      durationInFrames={DEMO + OVERLAP}
    >
      <Demo lang={lang} />
    </Sequence>
    <Sequence name="Question and app" from={END} durationInFrames={360 - END}>
      <EndCard lang={lang} question={SHOTS[lang].question} />
    </Sequence>
    {showSafeZones ? <SafeZoneGuides /> : null}
  </AbsoluteFill>
);
