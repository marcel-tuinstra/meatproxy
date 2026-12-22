#!/bin/bash
# Renders tools/blocky-campus.html to a PNG with headless Chrome: tools/render-campus.sh out.png "night=1&crop=44,0,62,20&R=3"
set -e
out="$1"; query="${2:-}"
here="$(cd "$(dirname "$0")" && pwd)"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
"$chrome" --headless=new --disable-gpu --allow-file-access-from-files --virtual-time-budget=20000 --dump-dom \
  "file://$here/blocky-campus.html?dump=1&$query" 2>/dev/null \
  | tee >(sed -n 's/.*<i id="ms">\([^<]*\)<.*/\1/p' >&2) \
  | sed -n 's/.*<pre id="png">data:image\/png;base64,\([^<]*\)<\/pre>.*/\1/p' | base64 -D > "$out"
test -s "$out" || { echo "no image (see the page's console)" >&2; exit 1; }
echo "$out"
