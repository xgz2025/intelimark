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
import { AbsoluteFill, useCurrentFrame } from "remotion";
import {
  COLORS,
  CORAL_GRADIENT,
  CREAM_GRADIENT,
  HEIGHT,
  SAFE,
  SAFE_BOTTOM_EDGE,
  SAFE_RIGHT_EDGE,
  WIDTH,
} from "../theme";
import { Ribbon } from "./Icons";

// The warm cream of the app's promo backgrounds, with two soft coral glows that
// drift so the frame is never still.
export const CreamBackdrop: React.FC = () => {
  const frame = useCurrentFrame();
  const t = frame / 30;
  return (
    <AbsoluteFill style={{ background: CREAM_GRADIENT, overflow: "hidden" }}>
      <div
        style={{
          position: "absolute",
          width: 900,
          height: 900,
          left: -260 + Math.sin(t * 0.7) * 60,
          top: 120 + Math.cos(t * 0.5) * 50,
          borderRadius: "50%",
          background: `radial-gradient(circle, ${COLORS.coralLight}55 0%, ${COLORS.coralLight}00 70%)`,
        }}
      />
      <div
        style={{
          position: "absolute",
          width: 1000,
          height: 1000,
          left: 420 + Math.cos(t * 0.6) * 70,
          top: 1050 + Math.sin(t * 0.8) * 60,
          borderRadius: "50%",
          background: `radial-gradient(circle, ${COLORS.coralDeep}33 0%, ${COLORS.coralDeep}00 70%)`,
        }}
      />
    </AbsoluteFill>
  );
};

// The app icon's coral gradient, a slow sheen, and ribbons drifting upward.
export const CoralBackdrop: React.FC = () => {
  const frame = useCurrentFrame();
  const ribbons = [
    { x: 40, size: 90, speed: 2.2, phase: 0, rot: -14 },
    { x: 860, size: 130, speed: 1.6, phase: 500, rot: 12 },
    { x: 700, size: 70, speed: 2.8, phase: 1100, rot: -8 },
    { x: 180, size: 110, speed: 1.9, phase: 1500, rot: 18 },
    { x: 950, size: 60, speed: 2.5, phase: 300, rot: -20 },
  ];
  return (
    <AbsoluteFill style={{ background: CORAL_GRADIENT, overflow: "hidden" }}>
      <div
        style={{
          position: "absolute",
          inset: -400,
          background:
            "radial-gradient(circle at 30% 20%, rgba(255,255,255,0.35) 0%, rgba(255,255,255,0) 45%)",
          rotate: `${frame * 0.4}deg`,
        }}
      />
      {ribbons.map((r, i) => {
        const travel = HEIGHT + 400;
        const y = HEIGHT + 200 - ((frame * r.speed * 4 + r.phase) % travel);
        return (
          <Ribbon
            key={i}
            width={r.size}
            color="rgba(255,255,255,0.13)"
            style={{
              position: "absolute",
              left: r.x,
              top: y,
              rotate: `${r.rot + Math.sin(frame / 20 + i) * 6}deg`,
            }}
          />
        );
      })}
    </AbsoluteFill>
  );
};

// Development aid: TikTok's covered areas, shaded. Off in the final renders.
export const SafeZoneGuides: React.FC = () => (
  <AbsoluteFill style={{ pointerEvents: "none" }}>
    <div
      style={{
        position: "absolute",
        left: 0,
        top: 0,
        width: WIDTH,
        height: SAFE.top,
        background: "rgba(0, 120, 255, 0.25)",
      }}
    />
    <div
      style={{
        position: "absolute",
        left: SAFE_RIGHT_EDGE,
        top: 0,
        right: 0,
        bottom: 0,
        background: "rgba(255, 0, 0, 0.3)",
      }}
    />
    <div
      style={{
        position: "absolute",
        left: 0,
        top: SAFE_BOTTOM_EDGE,
        right: 0,
        bottom: 0,
        background: "rgba(255, 0, 0, 0.3)",
      }}
    />
    <div
      style={{
        position: "absolute",
        left: 0,
        top: 0,
        width: SAFE.left,
        bottom: 0,
        background: "rgba(0, 120, 255, 0.18)",
      }}
    />
  </AbsoluteFill>
);
