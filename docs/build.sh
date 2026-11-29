#!/usr/bin/env bash
# Usage: ./build.sh [input.md] [output.pdf]
# Default: report.md -> report.pdf
set -euo pipefail
cd "$(dirname "$0")"

IN="${1:-report.md}"
OUT="${2:-report.pdf}"
HTML="${OUT%.pdf}.html"

pandoc "$IN" -f markdown+lists_without_preceding_blankline -s -o "$HTML" \
  --embed-resources \
  --toc --toc-depth=4 \
  --lua-filter style/report.lua \
  --css style/clean.css \
  -M lang=pl -M toc-title="Spis treści"

google-chrome --headless --disable-gpu --no-pdf-header-footer \
  --print-to-pdf="$OUT" "$HTML" 2>/dev/null

rm -f "$HTML"
echo "$OUT: $(pdfinfo "$OUT" | awk '/^Pages/ {print $2}') pages"
