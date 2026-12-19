#!/usr/bin/env bash
set -euo pipefail

data=/sources/forgejo
if [[ ! -s $data/gitea/gitea.db || ! -s $data/gitea/conf/app.ini ]]; then
  echo "Missing Forgejo database or configuration" >&2
  exit 1
fi
if [[ ! -d $data/git/repositories || ! -d $data/git/lfs ]]; then
  echo "Missing Forgejo repositories or LFS directory" >&2
  exit 1
fi

exec bash /settings/prepare-backup.sh forgejo forgejo
