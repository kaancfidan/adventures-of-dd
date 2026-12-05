#!/bin/sh
# Builds the browser version with love.js into build/web (or the folder given as $1).
#
#   web/build.sh [output-dir]
#
# Needs Node.js. Uses love.js 11.4.1 through npx unless LOVEJS points at another
# love.js command. The output is a static site: serve the folder with any web server.
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=${1:-"$ROOT/build/web"}
LOVEJS=${LOVEJS:-"npx --yes love.js@11.4.1"}
TITLE="The Adventures of Doga and Deniz"

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# package only what the game needs (no .aseprite sources, git data or library docs)
cd "$ROOT"
zip -q -r "$WORK/game.love" ./*.lua shaders assets/*.png assets/*.json lib \
    -x '*.git*' 'lib/peachy/examples/*' 'lib/peachy/docs/*' '*.md'

rm -rf "$OUT"
# -c: compatibility build, which needs no special HTTP headers from the web server
$LOVEJS -c -t "$TITLE" "$WORK/game.love" "$OUT"

# replace love.js's page with ours: just the canvas, fitted to the window
cp "$ROOT/web/index.html" "$OUT/index.html"
rm -rf "$OUT/theme"

echo "Built $OUT"
