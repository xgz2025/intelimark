#!/usr/bin/env bash
#
#  Copyright © 2026 Gaoliang Luo. All rights reserved.
#
#  This software and associated documentation are proprietary
#  and confidential. Unauthorized copying, modification,
#  distribution, or use of this software is strictly prohibited.
#
#  Created by Gaoliang Luo.
#

# Rebuilds promo-video/public from the screenshots repository
# (github.com/xgz2025/Laterwise_screenshots): short trimmed clips of the screen
# recordings (silent, 720 px wide, H.264) and JPEGs of the screenshots the video
# shows or zooms into. The results are committed, so the Remotion project renders
# without the screenshots repository; run this only to change the footage.
#
# Usage: SCREENSHOTS_DIR=~/laterwise_screenshots scripts/prepare-assets.sh
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT="$(dirname "$HERE")"
REPO="$(dirname "$PROJECT")"
SRC="${SCREENSHOTS_DIR:-$HOME/laterwise_screenshots}"
OUT="$PROJECT/public"

if [[ ! -d "$SRC/iPhone" ]]; then
  echo "Screenshots repository not found at $SRC (set SCREENSHOTS_DIR)." >&2
  exit 1
fi
command -v ffmpeg >/dev/null || { echo "ffmpeg is required." >&2; exit 1; }

mkdir -p "$OUT/clips" "$OUT/shots"

# clip <name> <source> <start s> <end s>: the segment as it was recorded; the
# composition sets its playback speed.
clip() {
  ffmpeg -v error -y -ss "$3" -to "$4" -i "$SRC/$2" -an \
    -vf "scale=720:-2:flags=lanczos,fps=30,format=yuv420p" \
    -c:v libx264 -preset slow -crf 22 -movflags +faststart "$OUT/clips/$1.mp4"
}

# shot <name> <source>: a screenshot as a JPEG at its own size.
shot() {
  ffmpeg -v error -y -i "$SRC/$2" -q:v 3 "$OUT/shots/$1.jpg"
}

# frame <name> <source> <time s>: one frame of a recording, as a screenshot.
frame() {
  ffmpeg -v error -y -ss "$3" -i "$SRC/$2" -frames:v 1 -q:v 3 "$OUT/shots/$1.jpg"
}

# English (US shops, a United flight, an Apple ML article).
clip en_trip iPhone/airline_ticket.mp4 9.0 13.6
clip en_price iPhone/online_shopping_price_comparing.mov 46.4 50.6
clip en_highlight iPhone/highlight.mov 4.0 9.9
shot en_later iPhone/Later_List.PNG
shot en_trip iPhone/Airline_ticket.PNG
shot en_price iPhone/Price_Compare.PNG
shot en_highlight iPhone/Highlight.PNG

# Japanese (Rakuten and Amazon Japan, an Asahi article).
clip ja_trip iPhone/Japannese/airline_ticket.mp4 16.0 19.2
clip ja_price iPhone/Japannese/online_shopping_price_comparing.mov 26.4 30.6
clip ja_highlight iPhone/Japannese/highlights.mp4 4.0 9.7
shot ja_later iPhone/Japannese/Later_List.PNG
shot ja_trip iPhone/Japannese/airline_ticket.PNG
shot ja_price iPhone/Japannese/price_compare.PNG
shot ja_highlight iPhone/Japannese/highlight.PNG

# Simplified Chinese: no shop's page or product (Douyin and RedNote take those as
# ads for the shops, see Docs/promo_posting_guide.md), so the third feature is the
# "why you saved it" sheet with its reading reminder instead of price comparison.
clip zh_trip iPhone/Chinese/airline_ticket.MP4 14.7 18.6
clip zh_read iPhone/Chinese/Add_Article.MP4 6.6 10.6
clip zh_highlight iPhone/Chinese/highlight.mov 6.0 11.1
shot zh_later iPhone/Chinese/Welcome_Chinese.PNG
frame zh_read iPhone/Chinese/Add_Article.MP4 8.2
shot zh_trip iPhone/Chinese/airline_ticket.PNG
shot zh_highlight iPhone/Chinese/highlight.PNG

# The app icon, from the app's own asset catalog.
cp "$REPO/App/Shared/Assets.xcassets/AppIcon.appiconset/AppIcon-iOS.png" "$OUT/icon.png"

du -sh "$OUT"
