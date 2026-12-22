#!/bin/sh
# Writes the campus's walk map (tools/campus-walk.html) to the tests' fixture with headless Chrome. Run it after the
# campus art changes where people walk: tools/campus-walk.sh [town|harbour|western]
set -e
here="$(cd "$(dirname "$0")" && pwd)"
theme="${1:-town}"
out="$here/../Tests/FactoryScenesTests/campus-walk$([ "$theme" = town ] || echo "-$theme").json"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
"$chrome" --headless=new --disable-gpu --allow-file-access-from-files --virtual-time-budget=20000 --dump-dom \
  "file://$here/campus-walk.html?theme=$theme" 2>/dev/null \
  | sed -n 's/.*<pre id="json">\(.*\)<\/pre>.*/\1/p' | sed 's/&quot;/"/g; s/&amp;/\&/g; s/&lt;/</g; s/&gt;/>/g' > "$out"
test -s "$out" || { echo "no walk map (see the page's console)" >&2; exit 1; }
echo "$out"
