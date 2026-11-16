//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// Scene 4 (16–20 s): coral floods in; the icon, the name and its line, the App
// Store badge (tapped once), where it runs, where to find it.
import React from "react";
import {
  AbsoluteFill,
  Img,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { CoralBackdrop, CreamBackdrop } from "../components/Backdrops";
import { SearchIcon } from "../components/Icons";
import { COPY, isCJK, type Lang } from "../copy";
import { fontFamilyFor } from "../fonts";
import { COLORS, SAFE, SAFE_CENTER_X, SAFE_WIDTH } from "../theme";

const clamp = { extrapolateLeft: "clamp", extrapolateRight: "clamp" } as const;

export const CallToAction: React.FC<{ lang: Lang }> = ({ lang }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const copy = COPY[lang];
  const cjk = isCJK(lang);
  const font = fontFamilyFor(lang);

  const flood = spring({
    frame,
    fps,
    config: { damping: 200 },
    durationInFrames: 14,
  });
  const pop = (delay: number, damping = 12) =>
    spring({
      frame: frame - delay,
      fps,
      config: { damping, stiffness: 170, mass: 0.7 },
    });
  const icon = pop(6, 10);
  const tagline = pop(22, 200);
  const badge = pop(32);
  const free = pop(42, 200);
  const search = pop(50);
  const url = pop(58, 200);
  // A tap on the badge.
  const tap = interpolate(frame, [72, 77, 86], [1, 0.92, 1], clamp);
  const ripple = interpolate(frame, [74, 100], [0, 1], clamp);
  const float = Math.sin(frame / 16) * 6;

  const rise = (s: number, distance = 60): React.CSSProperties => ({
    opacity: interpolate(s, [0, 0.3], [0, 1], clamp),
    translate: `0px ${interpolate(s, [0, 1], [distance, 0])}px`,
  });

  return (
    <AbsoluteFill>
      <CreamBackdrop />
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
            top: SAFE.top + 150,
            width: SAFE_WIDTH,
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            fontFamily: font,
            color: COLORS.white,
            textAlign: "center",
            translate: `0px ${float}px`,
          }}
        >
          <div
            style={{
              width: 236,
              height: 236,
              borderRadius: 54,
              overflow: "hidden",
              boxShadow:
                "0 0 0 8px rgba(255,255,255,0.35), 0 30px 70px rgba(120, 20, 40, 0.4)",
              scale: interpolate(icon, [0, 1], [0, 1]),
              rotate: `${interpolate(icon, [0, 1], [24, 0])}deg`,
            }}
          >
            <Img
              src={staticFile("icon.png")}
              style={{ width: 236, height: 236 }}
            />
          </div>

          <div
            style={{
              marginTop: 34,
              display: "flex",
              fontSize: cjk ? 136 : 140,
              fontWeight: 900,
              letterSpacing: cjk ? "0.04em" : "-0.045em",
              lineHeight: 1.05,
              textShadow: "0 10px 40px rgba(120, 20, 40, 0.3)",
            }}
          >
            {Array.from(copy.name).map((ch, i) => {
              const s = spring({
                frame: frame - 12 - i * 2,
                fps,
                config: { damping: 14, stiffness: 190, mass: 0.6 },
              });
              return (
                <span
                  key={i}
                  style={{
                    display: "inline-block",
                    ...rise(s, 80),
                    rotate: `${interpolate(s, [0, 1], [-10, 0])}deg`,
                  }}
                >
                  {ch}
                </span>
              );
            })}
          </div>

          <div
            style={{
              marginTop: 18,
              fontSize: 58,
              fontWeight: 700,
              opacity: 0.95,
              ...rise(tagline),
            }}
          >
            {copy.ctaTagline}
          </div>

          <div
            style={{
              position: "relative",
              marginTop: 64,
              ...rise(badge, 90),
              scale: interpolate(badge, [0, 1], [0.6, 1]) * tap,
            }}
          >
            <div
              style={{
                position: "absolute",
                inset: 0,
                borderRadius: 40,
                boxShadow: "0 0 0 6px rgba(255,255,255,0.85)",
                scale: 1 + ripple * 0.35,
                opacity: ripple > 0 ? 1 - ripple : 0,
              }}
            />
            <Img
              src={staticFile("badge.png")}
              style={{
                width: 480,
                height: 160,
                display: "block",
                filter: "drop-shadow(0 18px 30px rgba(80, 10, 30, 0.35))",
              }}
            />
          </div>

          <div
            style={{
              marginTop: 34,
              fontSize: 46,
              fontWeight: 700,
              ...rise(free),
            }}
          >
            {copy.ctaFree}
          </div>

          <div
            style={{
              marginTop: 36,
              display: "flex",
              alignItems: "center",
              gap: 16,
              padding: "20px 38px",
              borderRadius: 999,
              background: COLORS.white,
              color: COLORS.coralDeep,
              fontSize: cjk ? 42 : 38,
              whiteSpace: "nowrap",
              fontWeight: 800,
              boxShadow: "0 18px 40px rgba(120, 20, 40, 0.25)",
              ...rise(search),
              scale: interpolate(search, [0, 1], [0.7, 1]),
            }}
          >
            <SearchIcon size={42} color={COLORS.coralDeep} />
            {copy.ctaSearch}
          </div>

          {copy.url ? (
            <div
              style={{
                marginTop: 30,
                fontSize: 40,
                fontWeight: 600,
                letterSpacing: "0.01em",
                opacity: 0.92,
                ...rise(url),
              }}
            >
              {copy.url}
            </div>
          ) : null}
        </div>
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
