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

// Small line icons in the spirit of SF Symbols (drawn here: the video can't use
// Apple's symbols), plus the app icon's ribbon silhouette.

type IconProps = { size: number; color: string };

export const BookIcon: React.FC<IconProps> = ({ size, color }) => (
  <svg
    width={size}
    height={size}
    viewBox="0 0 24 24"
    fill="none"
    stroke={color}
    strokeWidth={2.2}
    strokeLinecap="round"
    strokeLinejoin="round"
  >
    <path d="M12 6.5C10 5 7 4.5 3.5 5v13c3.5-.5 6.5 0 8.5 1.5 2-1.5 5-2 8.5-1.5V5C17 4.5 14 5 12 6.5z" />
    <path d="M12 6.5v13" />
  </svg>
);

export const CartIcon: React.FC<IconProps> = ({ size, color }) => (
  <svg
    width={size}
    height={size}
    viewBox="0 0 24 24"
    fill="none"
    stroke={color}
    strokeWidth={2.2}
    strokeLinecap="round"
    strokeLinejoin="round"
  >
    <path d="M2.5 3.5h3l2.2 11h10.3l2-8H6.6" />
    <circle cx="9.5" cy="19" r="1.5" fill={color} />
    <circle cx="17" cy="19" r="1.5" fill={color} />
  </svg>
);

export const PlaneIcon: React.FC<IconProps> = ({ size, color }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill={color}>
    <path d="M21.5 15.5v-2l-8-5V3.8c0-.9-.7-1.8-1.5-1.8s-1.5.9-1.5 1.8V8.5l-8 5v2l8-2.5v5.2l-2 1.5V21l3.5-1 3.5 1v-1.3l-2-1.5V13z" />
  </svg>
);

export const SearchIcon: React.FC<IconProps> = ({ size, color }) => (
  <svg
    width={size}
    height={size}
    viewBox="0 0 24 24"
    fill="none"
    stroke={color}
    strokeWidth={2.6}
    strokeLinecap="round"
  >
    <circle cx="10.5" cy="10.5" r="6.5" />
    <path d="M15.5 15.5L21 21" />
  </svg>
);

// The ribbon of the app icon ("Next Ribbon"): a bookmark with a forward chevron.
export const Ribbon: React.FC<{
  width: number;
  color: string;
  style?: React.CSSProperties;
}> = ({ width, color, style }) => (
  <svg width={width} height={width * 1.6} viewBox="0 0 100 160" style={style}>
    <path
      fillRule="evenodd"
      fill={color}
      d="M12 0h76a12 12 0 0 1 12 12v148l-50-36-50 36V12A12 12 0 0 1 12 0zM38 36l26 26-26 26-9-9 17-17-17-17z"
    />
  </svg>
);

export const IntentIcon: React.FC<
  IconProps & { icon: "book" | "cart" | "plane" }
> = ({ icon, ...rest }) =>
  icon === "book" ? (
    <BookIcon {...rest} />
  ) : icon === "cart" ? (
    <CartIcon {...rest} />
  ) : (
    <PlaneIcon {...rest} />
  );
