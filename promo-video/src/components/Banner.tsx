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
import { Img, staticFile } from "remotion";
import type { Banner as BannerSpec, Lang } from "../copy";
import { fontFamilyFor } from "../fonts";
import { COLORS } from "../theme";

// An iOS notification from Laterwise, worded as the app's MomentGenerator writes
// it (the trip's name, then the flight and when it leaves).
export const Banner: React.FC<{
  banner: BannerSpec;
  lang: Lang;
  width: number;
  style?: React.CSSProperties;
}> = ({ banner, lang, width, style }) => (
  <div
    style={{
      width,
      display: "flex",
      alignItems: "center",
      gap: 26,
      padding: "26px 30px",
      borderRadius: 48,
      background: "rgba(250, 250, 252, 0.9)",
      backdropFilter: "blur(30px)",
      boxShadow:
        "0 24px 60px rgba(40, 20, 20, 0.28), inset 0 0 0 1.5px rgba(255,255,255,0.7)",
      fontFamily: fontFamilyFor(lang),
      color: COLORS.ink,
      ...style,
    }}
  >
    <Img
      src={staticFile("icon.png")}
      style={{ width: 92, height: 92, borderRadius: 22, flexShrink: 0 }}
    />
    <div style={{ flex: 1, minWidth: 0 }}>
      <div
        style={{
          display: "flex",
          justifyContent: "space-between",
          alignItems: "baseline",
        }}
      >
        <div style={{ fontSize: 38, fontWeight: 700 }}>{banner.title}</div>
        <div style={{ fontSize: 28, fontWeight: 500, color: COLORS.grey }}>
          {banner.time}
        </div>
      </div>
      <div
        style={{
          fontSize: 32,
          fontWeight: 500,
          lineHeight: 1.25,
          marginTop: 4,
          display: "-webkit-box",
          WebkitLineClamp: 2,
          WebkitBoxOrient: "vertical",
          overflow: "hidden",
        }}
      >
        {banner.body}
      </div>
    </div>
  </div>
);
