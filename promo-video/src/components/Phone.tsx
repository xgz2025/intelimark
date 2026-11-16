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
import { SCREEN_ASPECT } from "../theme";

// An iPhone drawn in CSS around a screen-shaped child (a screenshot or a screen
// recording, 1206 × 2622 in shape). The screen recordings carry their own Dynamic
// Island, so `island` draws one only over screenshots.
export const phoneHeight = (width: number) => {
  const bezel = width * 0.034;
  return (width - 2 * bezel) * SCREEN_ASPECT + 2 * bezel;
};

export const Phone: React.FC<{
  width: number;
  island?: boolean;
  children: React.ReactNode;
  style?: React.CSSProperties;
}> = ({ width, island = false, children, style }) => {
  const bezel = width * 0.034;
  const screenW = width - 2 * bezel;
  const screenH = screenW * SCREEN_ASPECT;
  const height = screenH + 2 * bezel;
  const radius = width * 0.16;
  const button = (top: number, h: number, side: "left" | "right") => (
    <div
      style={{
        position: "absolute",
        top: height * top,
        [side]: -width * 0.012,
        width: width * 0.016,
        height: height * h,
        borderRadius: width * 0.01,
        background: "linear-gradient(90deg, #3a3a40, #1c1c20)",
      }}
    />
  );

  return (
    <div style={{ position: "relative", width, height, ...style }}>
      {button(0.17, 0.035, "left")}
      {button(0.235, 0.07, "left")}
      {button(0.32, 0.07, "left")}
      {button(0.26, 0.11, "right")}
      <div
        style={{
          position: "absolute",
          inset: 0,
          borderRadius: radius,
          background:
            "linear-gradient(145deg, #4a4a52 0%, #1d1d22 35%, #0c0c0f 70%, #2c2c33 100%)",
          boxShadow:
            "0 50px 90px rgba(120, 40, 30, 0.28), 0 18px 36px rgba(40, 20, 20, 0.25), inset 0 0 0 2px rgba(255,255,255,0.08)",
        }}
      />
      <div
        style={{
          position: "absolute",
          left: bezel,
          top: bezel,
          width: screenW,
          height: screenH,
          borderRadius: radius - bezel,
          overflow: "hidden",
          background: "#F2F2F7",
        }}
      >
        {children}
        {island ? (
          <div
            style={{
              position: "absolute",
              top: screenH * 0.0145,
              left: "50%",
              width: screenW * 0.3,
              height: screenH * 0.0175,
              marginLeft: -screenW * 0.15,
              borderRadius: 999,
              background: "#000",
            }}
          />
        ) : null}
        <div
          style={{
            position: "absolute",
            inset: 0,
            background:
              "linear-gradient(125deg, rgba(255,255,255,0.16) 0%, rgba(255,255,255,0) 32%)",
            pointerEvents: "none",
          }}
        />
      </div>
    </div>
  );
};
