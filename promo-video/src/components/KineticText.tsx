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
import { interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { isCJK, type Lang } from "../copy";
import { fontFamilyFor } from "../fonts";
import { COLORS } from "../theme";

type Token = { text: string; key: boolean };

// See copy.ts for the markup.
export const parseMarkup = (markup: string, lang: Lang): Token[][] => {
  const cjk = isCJK(lang);
  let inKey = false;
  return markup.split("\n").map((line) =>
    line
      .split(cjk ? "|" : " ")
      .filter((t) => t.length > 0)
      .map((raw) => {
        const opens = raw.startsWith("*");
        const closes = raw.endsWith("*") && (raw.length > 1 || !opens);
        const text = raw.replace(/\*/g, "").replace(/_/g, " ");
        const key = inKey || opens;
        if (opens) inKey = true;
        if (closes) inKey = false;
        return { text, key };
      }),
  );
};

type Props = {
  markup: string;
  lang: Lang;
  fontSize: number;
  // The frame the first word starts landing; may be negative so the first word is
  // already on screen at the scene's first frame.
  start: number;
  stagger?: number;
  // "slam": words punch in from large; "rise": words rise into place.
  mode?: "slam" | "rise";
  color?: string;
  keyColor?: string;
  keyTextColor?: string;
  weight?: number;
  lineHeight?: number;
  maxWidth: number;
  style?: React.CSSProperties;
};

export const KineticText: React.FC<Props> = ({
  markup,
  lang,
  fontSize,
  start,
  stagger = 4,
  mode = "rise",
  color = COLORS.ink,
  keyColor = COLORS.marker,
  keyTextColor = COLORS.white,
  weight = 900,
  lineHeight = 1.18,
  maxWidth,
  style,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const cjk = isCJK(lang);
  const lines = parseMarkup(markup, lang);
  let index = 0;

  return (
    <div
      style={{
        width: maxWidth,
        fontFamily: fontFamilyFor(lang),
        fontSize,
        fontWeight: weight,
        lineHeight,
        letterSpacing: cjk ? "0.01em" : "-0.035em",
        color,
        display: "flex",
        flexDirection: "column",
        alignItems: "center",
        ...style,
      }}
    >
      {lines.map((tokens, li) => (
        <div
          key={li}
          style={{
            display: "flex",
            flexWrap: "wrap",
            justifyContent: "center",
            columnGap: cjk ? 0 : "0.26em",
          }}
        >
          {tokens.map((token, ti) => {
            const delay = start + index * stagger;
            index += 1;
            const s = spring({
              frame: frame - delay,
              fps,
              config:
                mode === "slam"
                  ? { damping: 13, stiffness: 210, mass: 0.6 }
                  : { damping: 15, stiffness: 170, mass: 0.7 },
            });
            const marker = spring({
              frame: frame - delay - 4,
              fps,
              config: { damping: 200 },
              durationInFrames: 10,
            });
            // Neighbouring keyword chunks in Chinese and Japanese share one marker.
            const joinLeft = cjk && token.key && Boolean(tokens[ti - 1]?.key);
            const joinRight = cjk && token.key && Boolean(tokens[ti + 1]?.key);
            const joined = joinLeft || joinRight;
            return (
              <span
                key={ti}
                style={{
                  position: "relative",
                  display: "inline-block",
                  whiteSpace: "pre",
                  padding: token.key
                    ? `0 ${joinRight ? 0 : 0.14}em 0 ${joinLeft ? 0 : 0.14}em`
                    : 0,
                  margin: token.key && !cjk ? "0 -0.04em" : 0,
                  color: token.key ? keyTextColor : color,
                  opacity: interpolate(s, [0, 0.25], [0, 1], {
                    extrapolateLeft: "clamp",
                    extrapolateRight: "clamp",
                  }),
                  scale:
                    mode === "slam"
                      ? interpolate(s, [0, 1], [2.3, 1])
                      : interpolate(s, [0, 1], [0.86, 1]),
                  translate:
                    mode === "slam"
                      ? `0px ${interpolate(s, [0, 1], [-40, 0])}px`
                      : `0px ${interpolate(s, [0, 1], [0.55 * fontSize, 0])}px`,
                  rotate:
                    mode === "slam"
                      ? "0deg"
                      : `${interpolate(s, [0, 1], [5, 0])}deg`,
                  filter: `blur(${interpolate(s, [0, 0.7], [mode === "slam" ? 14 : 6, 0], { extrapolateLeft: "clamp", extrapolateRight: "clamp" })}px)`,
                }}
              >
                {token.key ? (
                  <span
                    style={{
                      position: "absolute",
                      left: 0,
                      right: 0,
                      top: cjk ? "0.06em" : "0.1em",
                      bottom: cjk ? "0.02em" : "0.04em",
                      background: keyColor,
                      borderRadius: `${joinLeft ? 0 : 0.16}em ${joinRight ? 0 : 0.16}em ${joinRight ? 0 : 0.16}em ${joinLeft ? 0 : 0.16}em`,
                      transformOrigin: "0% 50%",
                      scale: `${marker} 1`,
                      rotate: joined ? "0deg" : "-1.5deg",
                      boxShadow: "0 0.08em 0.3em rgba(232, 56, 106, 0.35)",
                    }}
                  />
                ) : null}
                <span style={{ position: "relative" }}>{token.text}</span>
              </span>
            );
          })}
        </div>
      ))}
    </div>
  );
};
