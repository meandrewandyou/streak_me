#!/bin/sh
# Renders option_1_night_glass.svg into the legacy launcher PNGs that
# Android 7 (API 24-25) uses; newer versions use the adaptive icon layers.
# Needs Google Chrome. Run from the repository root.
set -e
here=$(cd "$(dirname "$0")" && pwd)
res="$here/../../android/app/src/main/res"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# A rounded square on a transparent page, 512px, then scaled per density.
cat > "$work/icon.html" <<HTML
<!doctype html><style>html,body{margin:0;background:transparent}
img{display:block;width:512px;height:512px;border-radius:92px}</style>
<img src="file://$here/option_1_night_glass.svg">
HTML
"$chrome" --headless=new --disable-gpu --hide-scrollbars \
  --default-background-color=00000000 --window-size=512,512 \
  --screenshot="$work/icon.png" "file://$work/icon.html" >/dev/null 2>&1

for pair in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
  density=${pair%%:*}
  size=${pair##*:}
  sips -z "$size" "$size" "$work/icon.png" \
    --out "$res/mipmap-$density/ic_launcher.png" >/dev/null
done
echo "Wrote ic_launcher.png for mdpi to xxxhdpi."
