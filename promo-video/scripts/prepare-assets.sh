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

# --- Feature cuts (src/cuts) -------------------------------------------------------

# bleed <name> <source> <start s> <end s>: a clip for a full-screen hook, under
# the hook's words, so it can be lighter.
bleed() {
  ffmpeg -v error -y -ss "$3" -to "$4" -i "$SRC/$2" -an \
    -vf "scale=720:-2:flags=lanczos,fps=30,format=yuv420p" \
    -c:v libx264 -preset slow -crf 28 -movflags +faststart "$OUT/clips/$1.mp4"
}

# Book pages: the system scanner on a book, the Save sheet (one searchable PDF, the
# book found by its barcode), the item titled by its page numbers, the book's group.
# There's no Japanese recording: the Japanese cut uses the English one.
bleed en_book_hook iPhone/book_pages_scan.mov 6.0 13.5
clip en_book_sheet iPhone/book_pages_scan.mov 18.6 25.0
clip en_book_title iPhone/book_pages_scan.mov 38.0 41.6
clip en_book_group iPhone/book_pages_scan.mov 27.5 31.8
frame en_book_sheet iPhone/book_pages_scan.mov 22.5
frame en_book_title iPhone/book_pages_scan.mov 40.2
frame en_book_group iPhone/book_pages_scan.mov 31.2
bleed zh_book_hook iPhone/Chinese/book_page_scan.MP4 5.5 14.5
clip zh_book_sheet iPhone/Chinese/book_page_scan.MP4 19.5 25.0
clip zh_book_title iPhone/Chinese/book_page_scan.MP4 28.0 31.5
clip zh_book_group iPhone/Chinese/book_page_scan.MP4 31.5 35.0
frame zh_book_sheet iPhone/Chinese/book_page_scan.MP4 24.0
frame zh_book_title iPhone/Chinese/book_page_scan.MP4 31.0
frame zh_book_group iPhone/Chinese/book_page_scan.MP4 34.0

# Grouping: the same product saved from several shops lands in one group, compared.
# Shop pages and products: the Chinese one is for TikTok, not Douyin or RedNote.
bleed en_group_hook iPhone/online_shopping_price_comparing.mov 39.3 43.0
clip en_group iPhone/online_shopping_price_comparing.mov 42.8 46.6
frame en_group iPhone/online_shopping_price_comparing.mov 44.6
bleed ja_group_hook iPhone/Japannese/online_shopping_price_comparing.mov 22.8 25.6
clip ja_group iPhone/Japannese/online_shopping_price_comparing.mov 25.6 29.4
frame ja_group iPhone/Japannese/online_shopping_price_comparing.mov 26.3
bleed zh_group_hook iPhone/Chinese/online_shopping_price_comparing.mp4 56.6 60.2
clip zh_group iPhone/Chinese/online_shopping_price_comparing.mp4 60.2 64.6
clip zh_price iPhone/Chinese/online_shopping_price_comparing.mp4 64.8 68.4
frame zh_group iPhone/Chinese/online_shopping_price_comparing.mp4 61.5
frame zh_price iPhone/Chinese/online_shopping_price_comparing.mp4 65.8

# Screenshot Rescue: its intro sheet (recorded in Chinese only), and square tiles
# for the camera roll, as the Photos grid crops them. s_ tiles show no shop's page or
# product (the Chinese cut uses only those); p_ tiles do.
shot zh_rescue iPhone/Screenshots.PNG
mkdir -p "$OUT/tiles"
rm -f "$OUT/tiles/"*.jpg
n=0
# tile <s|p> <source> [time s]
tile() {
  n=$((n + 1))
  local name
  name=$(printf '%s_%02d' "$1" "$n")
  local seek=()
  [[ $# -ge 3 ]] && seek=(-ss "$3")
  ffmpeg -v error -y "${seek[@]}" -i "$SRC/$2" -frames:v 1 \
    -vf "scale=240:-2:flags=lanczos,crop=240:240:0:(ih-240)*0.35" -q:v 4 "$OUT/tiles/$name.jpg"
}
for t in 3 12 20 42; do tile s iPhone/highlight.mov "$t"; done
# (Not its first frames: the article opens on a shop's logo and its prices.)
for t in 20 30; do tile s iPhone/Japannese/highlights.mp4 "$t"; done
for t in 5 15 25; do tile s iPhone/Chinese/highlight.mov "$t"; done
for t in 2 11; do tile s iPhone/airline_ticket.mp4 "$t"; done
for t in 8 18; do tile s iPhone/Japannese/airline_ticket.mp4 "$t"; done
for t in 3 16; do tile s iPhone/Chinese/airline_ticket.MP4 "$t"; done
for t in 3 20; do tile s iPhone/Add_Article.mov "$t"; done
for t in 3 15; do tile s iPhone/Japannese/Add_Article.mp4 "$t"; done
for t in 3 17; do tile s iPhone/Chinese/Add_Article.MP4 "$t"; done
for t in 8 35; do tile s iPhone/book_pages_scan.mov "$t"; done
for t in 12 30; do tile s iPhone/Chinese/book_page_scan.MP4 "$t"; done
for f in iPhone/Article.PNG iPhone/Highlight.PNG iPhone/Airline_ticket.PNG iPhone/Japannese/Article.PNG \
  iPhone/Japannese/highlight.PNG iPhone/Japannese/airline_ticket.PNG iPhone/Chinese/Article.PNG \
  iPhone/Chinese/highlight.PNG iPhone/Chinese/airline_ticket.PNG iPhone/Chinese/book_pages_scan.PNG \
  iPhone/Chinese/Welcome_Chinese.PNG; do tile s "$f"; done
for t in 5 15 25 36 48; do tile p iPhone/online_shopping_price_comparing.mov "$t"; done
for t in 5 13 20 29; do tile p iPhone/Japannese/online_shopping_price_comparing.mov "$t"; done
for f in iPhone/Price_Compare.PNG iPhone/Later_List.PNG iPhone/Weekly_Review.PNG iPhone/Next_Action.PNG \
  iPhone/Scan_Price_Tag.JPG iPhone/Result_Scan_Price_Tag.PNG iPhone/Japannese/Later_List.PNG \
  iPhone/Japannese/price_compare.PNG; do tile p "$f"; done

# The app icon, from the app's own asset catalog.
cp "$REPO/App/Shared/Assets.xcassets/AppIcon.appiconset/AppIcon-iOS.png" "$OUT/icon.png"

du -sh "$OUT"
