//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// Laterwise's brand, as the app icon (Design/AppIcon/README.md) and the existing
// promo kit (scripts/promo/kit.py) define it: a coral gradient, warm cream
// backgrounds, near-black ink.

export const WIDTH = 1080;
export const HEIGHT = 1920;
export const FPS = 30;

export const COLORS = {
  coralLight: "#FF9B62",
  coral: "#FA6B61",
  coralDeep: "#E8386A",
  marker: "#E8553F",
  ink: "#18181C",
  inkSoft: "#26262C",
  grey: "#62626C",
  creamTop: "#FFEEE6",
  creamBottom: "#FFF9F5",
  white: "#FFFFFF",
  lowestGreen: "#34C759",
};

export const CORAL_GRADIENT = `linear-gradient(150deg, ${COLORS.coralLight} 0%, ${COLORS.coral} 48%, ${COLORS.coralDeep} 100%)`;
export const CREAM_GRADIENT = `linear-gradient(180deg, ${COLORS.creamTop} 0%, ${COLORS.creamBottom} 100%)`;

// TikTok's own interface covers the right edge (like, comment, share buttons) and
// the bottom (caption, sound): 15% on the right and 20% at the bottom stay clear.
// The top keeps clear of the Following / For You tabs, the left of the edge.
export const SAFE = {
  left: 80,
  right: Math.round(WIDTH * 0.15), // 162 px
  top: 150,
  bottom: Math.round(HEIGHT * 0.2), // 384 px
};
export const SAFE_WIDTH = WIDTH - SAFE.left - SAFE.right; // 838 px
export const SAFE_HEIGHT = HEIGHT - SAFE.top - SAFE.bottom; // 1386 px
export const SAFE_CENTER_X = SAFE.left + SAFE_WIDTH / 2; // 499 px
export const SAFE_RIGHT_EDGE = WIDTH - SAFE.right; // 918 px
export const SAFE_BOTTOM_EDGE = HEIGHT - SAFE.bottom; // 1536 px

// Every iPhone capture in the screenshots repository is 1206 × 2622 (or the same
// shape at 886 × 1920).
export const SCREEN_ASPECT = 2622 / 1206;
