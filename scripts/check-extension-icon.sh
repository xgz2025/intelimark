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

# Fails when the Mac's Share extension was built without its own icon: the Share
# menu shows the extension's icon, and a generic one when it has none. Prints what
# the built extension has, for the log.
set -euo pipefail

products="${1:-$HOME/Library/Developer/Xcode/DerivedData}"
# The Mac's build is in Products/Debug; the iPhone's in Products/Debug-iphonesimulator.
appex=$(find "$products" -type d -name "NextmarkShare.appex" -path "*/Products/Debug/*" 2>/dev/null | head -1 || true)
if [[ -z "$appex" ]]; then
  echo "error: no NextmarkShare.appex under $products"
  exit 1
fi
echo "Share extension: $appex"
plist="$appex/Contents/Info.plist"
icon_name=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIconName" "$plist" 2>/dev/null || true)
icon_file=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIconFile" "$plist" 2>/dev/null || true)
echo "CFBundleIconName: ${icon_name:-none}; CFBundleIconFile: ${icon_file:-none}"
ls -1 "$appex/Contents/Resources" 2>/dev/null | sed 's/^/  /' || true
if [[ -z "$icon_name" || ! -f "$appex/Contents/Resources/Assets.car" ]]; then
  echo "error: the Share extension has no icon of its own"
  exit 1
fi
