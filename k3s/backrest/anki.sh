#!/usr/bin/env bash
set -euo pipefail

shopt -s nullglob
collections=(/sources/anki/*/collection.anki2)
if (( ${#collections[@]} == 0 )); then
  echo "No Anki collections found" >&2
  exit 1
fi
for collection in "${collections[@]}"; do
  if [[ ! -s $collection || ! -d ${collection%/*}/media ]]; then
    echo "Empty Anki collection or missing media directory" >&2
    exit 1
  fi
done

exec bash /settings/prepare-backup.sh anki anki
