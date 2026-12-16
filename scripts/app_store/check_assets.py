#!/usr/bin/env python3
#
#  Copyright © 2026 Gaoliang Luo. All rights reserved.
#
#  This software and associated documentation are proprietary
#  and confidential. Unauthorized copying, modification,
#  distribution, or use of this software is strictly prohibited.
#
#  Created by Gaoliang Luo.
#
# Checks the generated App Store images and previews against what App Store Connect
# accepts: pixel sizes per display, JPEG or PNG without transparency, 1-10 screenshots
# per set, and previews of 15-30 s, H.264, at most 30 fps, with a stereo track, under
# 500 MB. Needs ffprobe for the previews.
#
# python3 scripts/app_store/check_assets.py <folder that holds v1_1_0>
import json
import os
import subprocess
import sys
from PIL import Image

IPHONE_LARGE = {(1260, 2736), (1290, 2796), (1320, 2868)}
IPHONE_MEDIUM = {(1179, 2556), (1206, 2622)}
SIZES = {
    # The top folder (or the one under it) decides the display.
    "default": IPHONE_LARGE, "read_later": IPHONE_LARGE, "price_tracker": IPHONE_LARGE,
    "compare_prices": IPHONE_LARGE, "book_scan": IPHONE_LARGE, "trips": IPHONE_LARGE,
    "medium": IPHONE_MEDIUM,
    "ipad": {(2064, 2752), (2048, 2732)},
    "mac": {(1280, 800), (1440, 900), (2560, 1600), (2880, 1800)},
    "iphone_duo_outer": {(1398, 2034), (2034, 1398)},
    "iphone_duo_inner": {(2007, 2853), (2853, 2007)},
}
PREVIEW = {"iphone": {(886, 1920), (1920, 886)}, "ipad": {(1200, 1600), (1600, 1200)}, "mac": {(1920, 1080)}}
NOT_UPLOADED = {"search_results", "product_page_art"}  # mocks, and art with no published size


def landscape(size):
    return (max(size), min(size))


def check_set(folder, allowed, problems):
    files = sorted(f for f in os.listdir(folder) if not f.startswith("."))
    if not 1 <= len(files) <= 10:
        problems.append(f"{folder}: {len(files)} screenshots (1-10 allowed)")
    shapes = set()
    for name in files:
        path = os.path.join(folder, name)
        if not name.lower().endswith((".jpg", ".jpeg", ".png")):
            problems.append(f"{path}: not JPEG or PNG")
            continue
        with Image.open(path) as img:
            if img.size not in allowed:
                problems.append(f"{path}: {img.size[0]}x{img.size[1]} not accepted here")
            if img.mode not in ("RGB", "L"):
                problems.append(f"{path}: mode {img.mode} (no transparency allowed)")
            shapes.add(img.size)
    if len(shapes) > 1:
        problems.append(f"{folder}: mixed sizes {sorted(shapes)} in one set")
    return len(files)


def check_preview(path, problems):
    kind = next((k for k in PREVIEW if f"_{k}" in os.path.basename(path)), "iphone")
    info = json.loads(subprocess.run(["ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", path],
                                     capture_output=True, text=True, check=True).stdout)
    video = [s for s in info["streams"] if s["codec_type"] == "video"]
    audio = [s for s in info["streams"] if s["codec_type"] == "audio"]
    duration = float(info["format"]["duration"])
    if not video or video[0]["codec_name"] != "h264":
        problems.append(f"{path}: video is not H.264")
    elif (video[0]["width"], video[0]["height"]) not in PREVIEW[kind]:
        problems.append(f"{path}: {video[0]['width']}x{video[0]['height']} not accepted for {kind}")
    else:
        num, den = video[0]["r_frame_rate"].split("/")
        if int(num) / int(den) > 30:
            problems.append(f"{path}: over 30 fps")
    if not 15 <= duration <= 30:
        problems.append(f"{path}: {duration:.1f} s (15-30 s allowed)")
    if not audio or audio[0].get("channels") != 2:
        problems.append(f"{path}: needs a stereo audio track")
    if os.path.getsize(path) >= 500 * 1024 * 1024:
        problems.append(f"{path}: 500 MB or more")
    return f"{os.path.basename(path)}: {video[0]['width']}x{video[0]['height']}, {duration:.1f} s"


if __name__ == "__main__":
    root = os.path.join(sys.argv[1] if len(sys.argv) > 1 else ".", "v1_1_0")
    problems, report = [], []
    for top in sorted(os.listdir(root)):
        base = os.path.join(root, top)
        if not os.path.isdir(base) or top in NOT_UPLOADED:
            continue
        if top == "preview":
            for name in sorted(os.listdir(base)):
                if name.endswith((".mp4", ".mov", ".m4v")):
                    report.append(check_preview(os.path.join(base, name), problems))
            continue
        if top not in SIZES:
            problems.append(f"{base}: unknown folder, not checked")
            continue
        for dirpath, dirnames, filenames in os.walk(base):
            if dirnames:
                continue
            n = check_set(dirpath, SIZES[top], problems)
            report.append(f"{os.path.relpath(dirpath, root)}: {n}")
    print("\n".join(report))
    print("\n" + ("\n".join(problems) if problems else "All screenshots and previews meet App Store Connect's specs."))
    sys.exit(1 if problems else 0)
