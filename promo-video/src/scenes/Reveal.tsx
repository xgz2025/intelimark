//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

// Scene 2 (3–8 s): cream opens out of the coral; the icon lands, the name rises
// letter by letter with its promise; then the brand moves up and an iPhone swings
// in on the Later list, with the reasons a save can carry (Read, Buy, Go) popping
// out of it.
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
import { CreamBackdrop } from "../components/Backdrops";
import { IntentIcon } from "../components/Icons";
import { KineticText } from "../components/KineticText";
import { Phone, phoneHeight } from "../components/Phone";
import { COPY, isCJK, type Lang } from "../copy";
import { fontFamilyFor } from "../fonts";
import {
  COLORS,
  CORAL_GRADIENT,
  SAFE,
  SAFE_BOTTOM_EDGE,
  SAFE_CENTER_X,
  SAFE_WIDTH,
} from "../theme";

const PHONE_W = 492;
const PHONE_H = phoneHeight(PHONE_W);
const PHONE_TOP = SAFE_BOTTOM_EDGE - PHONE_H - 6;

// Where each reason pops out, around the phone, inside the safe area.
const CHIPS = [
  { x: SAFE.left + 6, y: 760, from: 92 },
  { x: 610, y: 980, from: 100 },
  { x: SAFE.left + 30, y: 1230, from: 108 },
];

export const Reveal: React.FC<{ lang: Lang }> = ({ lang }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const copy = COPY[lang];
  const cjk = isCJK(lang);
  const font = fontFamilyFor(lang);

  const open = spring({
    frame,
    fps,
    config: { damping: 200 },
    durationInFrames: 16,
  });
  const icon = spring({
    frame: frame - 3,
    fps,
    config: { damping: 11, stiffness: 140, mass: 0.8 },
  });
  const lift = spring({
    frame: frame - 58,
    fps,
    config: { damping: 200 },
    durationInFrames: 20,
  });
  const phoneIn = spring({
    frame: frame - 62,
    fps,
    config: { damping: 16, stiffness: 110, mass: 0.9 },
  });
  const shine = interpolate(frame, [22, 42], [-1, 1.4], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });
  const nameChars = Array.from(copy.name);

  return (
    <AbsoluteFill style={{ background: CORAL_GRADIENT }}>
      <AbsoluteFill
        style={{
          clipPath: `circle(${open * 1500}px at ${SAFE_CENTER_X}px 843px)`,
        }}
      >
        <CreamBackdrop />

        {/* The brand: icon, name, promise. */}
        <div
          style={{
            position: "absolute",
            left: SAFE.left,
            top: 470,
            width: SAFE_WIDTH,
            display: "flex",
            flexDirection: "column",
            alignItems: "center",
            transformOrigin: "50% 0%",
            translate: `0px ${interpolate(lift, [0, 1], [0, SAFE.top + 10 - 470])}px`,
            scale: interpolate(lift, [0, 1], [1, 0.5]),
          }}
        >
          <div
            style={{
              position: "relative",
              width: 280,
              height: 280,
              borderRadius: 64,
              overflow: "hidden",
              boxShadow: "0 30px 70px rgba(232, 56, 106, 0.38)",
              scale: interpolate(icon, [0, 1], [0, 1]),
              rotate: `${interpolate(icon, [0, 1], [-28, 0])}deg`,
            }}
          >
            <Img
              src={staticFile("icon.png")}
              style={{ width: 280, height: 280 }}
            />
            <div
              style={{
                position: "absolute",
                inset: 0,
                background:
                  "linear-gradient(105deg, rgba(255,255,255,0) 40%, rgba(255,255,255,0.65) 50%, rgba(255,255,255,0) 60%)",
                translate: `${shine * 280}px 0px`,
              }}
            />
          </div>

          <div
            style={{
              marginTop: 40,
              display: "flex",
              fontFamily: font,
              fontSize: cjk ? 148 : 150,
              fontWeight: 900,
              letterSpacing: cjk ? "0.04em" : "-0.045em",
              color: COLORS.ink,
              lineHeight: 1.05,
            }}
          >
            {nameChars.map((ch, i) => {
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
                    opacity: interpolate(s, [0, 0.3], [0, 1], {
                      extrapolateLeft: "clamp",
                      extrapolateRight: "clamp",
                    }),
                    translate: `0px ${interpolate(s, [0, 1], [90, 0])}px`,
                    rotate: `${interpolate(s, [0, 1], [12, 0])}deg`,
                  }}
                >
                  {ch}
                </span>
              );
            })}
          </div>

          <div
            style={{
              marginTop: 26,
              opacity: interpolate(lift, [0, 0.4], [1, 0], {
                extrapolateLeft: "clamp",
                extrapolateRight: "clamp",
              }),
            }}
          >
            <KineticText
              markup={copy.tagline}
              lang={lang}
              fontSize={66}
              weight={800}
              start={26}
              stagger={3}
              color={COLORS.grey}
              maxWidth={SAFE_WIDTH}
            />
          </div>
        </div>

        {/* The iPhone, on the Later list. */}
        <div
          style={{
            position: "absolute",
            left: SAFE_CENTER_X - PHONE_W / 2,
            top: PHONE_TOP,
            perspective: 2200,
          }}
        >
          <div
            style={{
              translate: `0px ${interpolate(phoneIn, [0, 1], [1700, 0]) + Math.sin(frame / 18) * 6}px`,
              rotate: `${interpolate(phoneIn, [0, 1], [-9, 0])}deg`,
              transform: `rotateX(${interpolate(phoneIn, [0, 1], [32, 0])}deg) rotateY(${interpolate(frame, [62, 150], [-10, 6], { extrapolateLeft: "clamp", extrapolateRight: "clamp" })}deg)`,
            }}
          >
            <Phone width={PHONE_W} island>
              <Img
                src={staticFile(`shots/${copy.later}.jpg`)}
                style={{ width: "100%", height: "100%", objectFit: "cover" }}
              />
            </Phone>
          </div>
        </div>

        {/* Why it was saved. */}
        {copy.intents.map((intent, i) => {
          const chip = CHIPS[i];
          const s = spring({
            frame: frame - chip.from,
            fps,
            config: { damping: 12, stiffness: 180, mass: 0.7 },
          });
          return (
            <div
              key={intent.label}
              style={{
                position: "absolute",
                left: chip.x,
                top: chip.y,
                display: "flex",
                alignItems: "center",
                gap: 16,
                padding: "22px 34px 22px 26px",
                borderRadius: 999,
                background: COLORS.white,
                boxShadow:
                  "0 18px 44px rgba(120, 40, 30, 0.22), 0 0 0 3px rgba(250, 107, 97, 0.25)",
                fontFamily: font,
                fontSize: 50,
                fontWeight: 800,
                color: COLORS.ink,
                opacity: interpolate(s, [0, 0.2], [0, 1], {
                  extrapolateLeft: "clamp",
                  extrapolateRight: "clamp",
                }),
                scale: interpolate(s, [0, 1], [0.3, 1]),
                translate: `0px ${interpolate(s, [0, 1], [40, 0]) + Math.sin((frame + i * 20) / 14) * 5}px`,
                rotate: `${interpolate(s, [0, 1], [i % 2 ? 14 : -14, i % 2 ? 3 : -3])}deg`,
              }}
            >
              <div
                style={{
                  width: 66,
                  height: 66,
                  borderRadius: 999,
                  background: CORAL_GRADIENT,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                }}
              >
                <IntentIcon icon={intent.icon} size={38} color={COLORS.white} />
              </div>
              {intent.label}
            </div>
          );
        })}
      </AbsoluteFill>
    </AbsoluteFill>
  );
};
