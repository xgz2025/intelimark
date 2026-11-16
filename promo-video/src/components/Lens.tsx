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
import type { Lens as LensSpec } from "../copy";
import { COLORS, SCREEN_ASPECT } from "../theme";

// A band of a screenshot, magnified on a floating card: the UI detail a feature
// is about (the reminders, the cheapest row, a highlight).
export const lensHeight = (lens: LensSpec, width: number) =>
  width * SCREEN_ASPECT * (lens.y1 - lens.y0);

export const Lens: React.FC<{
  lens: LensSpec;
  width: number;
  style?: React.CSSProperties;
}> = ({ lens, width, style }) => {
  const height = lensHeight(lens, width);
  const imageHeight = width * SCREEN_ASPECT;
  return (
    <div
      style={{
        position: "relative",
        width,
        height,
        borderRadius: 34,
        overflow: "hidden",
        background: "#F2F2F7",
        boxShadow: `0 0 0 6px ${COLORS.white}, 0 0 0 12px ${COLORS.coral}, 0 40px 80px rgba(120, 40, 30, 0.35)`,
        ...style,
      }}
    >
      <Img
        src={staticFile(`shots/${lens.src}.jpg`)}
        style={{
          position: "absolute",
          left: 0,
          top: -lens.y0 * imageHeight,
          width,
          height: imageHeight,
        }}
      />
    </div>
  );
};
