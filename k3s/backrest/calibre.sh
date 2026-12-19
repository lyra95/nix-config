#!/usr/bin/env bash
set -euo pipefail

library="/sources/calibre/Calibre Library"
if [[ ! -s "$library/metadata.db" || ! -s /sources/calibre/cwa/app.db || ! -s /sources/calibre/cwa/cwa.db ]]; then
  echo "Missing or empty Calibre or Calibre-Web Automated database" >&2
  exit 1
fi

if [[ -z $(find "$library" -type f \( -iname '*.pdf' -o -iname '*.epub' -o -iname '*.djvu' \) -print -quit) ]]; then
  echo "No Calibre books found" >&2
  exit 1
fi

exec bash /settings/prepare-backup.sh calibre calibre
