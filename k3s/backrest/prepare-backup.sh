#!/usr/bin/env bash
set -euo pipefail

[[ $# == 2 ]] || { echo "Usage: prepare-backup.sh <namespace> <app>" >&2; exit 2; }
namespace=$1
app=$2
[[ $namespace =~ ^[a-z0-9-]+$ && $app =~ ^[a-z0-9-]+$ ]]
source_dir=/sources/$app
snapshot=/snapshots/$app
marker=/state/restart-$namespace.$app
kubectl=(timeout 30 /runtime/kubectl -n "$namespace")

bash /settings/restart-pending.sh "$marker"
[[ -d $source_dir && -n $(ls -A "$source_dir") ]]
if [[ $app == forgejo ]]; then
  [[ -s $source_dir/gitea/gitea.db && -s $source_dir/gitea/conf/app.ini ]]
  [[ -d $source_dir/git/repositories && -d $source_dir/git/lfs ]]
fi
[[ $("${kubectl[@]}" get deployment "$app" -o jsonpath='{.spec.replicas}') == 1 ]]

# Only clear the private staging directory. The source mount is read-only.
mkdir -p "$snapshot"
find "$snapshot" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +
trap 'bash /settings/restart-pending.sh "$marker"' EXIT
touch "$marker"
"${kubectl[@]}" scale deployment/"$app" --current-replicas=1 --replicas=0
deadline=$((SECONDS + 180))
while true; do
  pods=$("${kubectl[@]}" get pods -l "app=$app" -o name)
  [[ -z $pods ]] && break
  if (( SECONDS >= deadline )); then
    echo "Timed out waiting for $app to stop" >&2
    exit 1
  fi
  sleep 1
done
cp -a "$source_dir/." "$snapshot/"
trap - EXIT
bash /settings/restart-pending.sh "$marker"
