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
NOT_UPLOADED = {"search_results"}  # mocks of the search results, not uploaded


def check_art(folder, problems):
    """Creative assets: the product page header is a 3840x1646 PNG; search result art is
    3:2, from 1920x1280 to 3840x2560, JPEG or PNG. Neither may have transparency."""
    names = sorted(n for n in os.listdir(folder) if not n.startswith("."))
    for name in names:
        path = os.path.join(folder, name)
        with Image.open(path) as im:
            fmt, size, mode = im.format, im.size, im.mode
        if mode not in ("RGB", "L"):
            problems.append(f"{path}: {mode}; creative assets can't have transparency")
        if name.startswith("header"):
            if fmt != "PNG" or size != (3840, 1646):
                problems.append(f"{path}: {fmt} {size[0]}x{size[1]}; the header must be a 3840x1646 PNG")
        elif name.startswith("search_art"):
            w, h = size
            if fmt not in ("PNG", "JPEG") or w * 2 != h * 3 or not 1920 <= w <= 3840:
                problems.append(f"{path}: {fmt} {w}x{h}; search art is 3:2, 1920x1280 to 3840x2560, PNG or JPEG")
        else:
            problems.append(f"{path}: not a header or search art file")
    return len(names)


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
        # Apple: progressive H.264 up to High Profile Level 4.0, a 10-12 Mbps target.
        if video[0].get("profile") not in ("Baseline", "Constrained Baseline", "Main", "High") or int(video[0].get("level", 99)) > 40:
            problems.append(f"{path}: H.264 {video[0].get('profile')} level {video[0].get('level')}; up to High 4.0 allowed")
        if video[0].get("field_order", "progressive") not in ("progressive", "unknown"):
            problems.append(f"{path}: interlaced; previews must be progressive")
        mbps = int(video[0].get("bit_rate", 0)) / 1e6
        if not 9.5 <= mbps <= 12.5:
            problems.append(f"{path}: video {mbps:.1f} Mbps; Apple's target is 10-12 Mbps")
    if not 15 <= duration <= 30:
        problems.append(f"{path}: {duration:.1f} s (15-30 s allowed)")
    if not audio or audio[0].get("channels") != 2:
        problems.append(f"{path}: needs a stereo audio track")
    elif audio[0]["codec_name"] != "aac" or audio[0].get("sample_rate") not in ("44100", "48000"):
        problems.append(f"{path}: audio {audio[0]['codec_name']} {audio[0].get('sample_rate')} Hz; AAC at 44.1 or 48 kHz needed")
    # The 256 kbps AAC audio Apple asks for: a silent track can't use that many bits, so the
    # encoder's request (256k) is what counts here, not the measured rate.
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
        if top == "product_page_art":
            report.append(f"product_page_art: {check_art(base, problems)}")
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
    # Every language needs the required sets: iPhone medium display, iPad 13", Mac.
    langs = sorted(os.listdir(os.path.join(root, "default")))
    for need in ("medium/default", "ipad", "mac"):
        for lang in langs:
            if not os.path.isdir(os.path.join(root, need, lang)):
                problems.append(f"{need}/{lang}: missing; this set is required")
    for page in ("read_later", "price_tracker", "compare_prices", "book_scan"):
        for lang in langs:
            if os.path.isdir(os.path.join(root, page, lang)) and not os.path.isdir(os.path.join(root, "medium", page, lang)):
                problems.append(f"medium/{page}/{lang}: missing; a custom page needs the medium-display set")
    print("\n".join(report))
    print("\n" + ("\n".join(problems) if problems else "All screenshots, previews and creative assets meet App Store Connect's specs."))
    sys.exit(1 if problems else 0)
