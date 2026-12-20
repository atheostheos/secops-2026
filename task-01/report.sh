#!/usr/bin/env sh
set -eu

cd "$(dirname "$0")"

pandoc REPORT.md \
  --from=gfm \
  --resource-path=. \
  --lua-filter=report-pdf.lua \
  --metadata=lang:ru \
  --variable=papersize:a4 \
  --variable=mainfont:Arial \
  --variable=fontsize:10pt \
  --syntax-highlighting=pygments \
  --pdf-engine=typst \
  --output=REPORT.pdf
