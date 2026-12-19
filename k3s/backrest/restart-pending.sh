#!/usr/bin/env bash
set -euo pipefail

restart() {
  local marker=$1 namespace app
  [[ -f $marker ]] || return 0

  # Accept the marker created by the original Forgejo backup hook.
  if [[ $marker == /state/restart-forgejo-forgejo ]]; then
    namespace=forgejo
    app=forgejo
  elif [[ $marker =~ ^/state/restart-([a-z0-9-]+)\.([a-z0-9-]+)$ ]]; then
    namespace=${BASH_REMATCH[1]}
    app=${BASH_REMATCH[2]}
  else
    echo "Invalid restart marker: $marker" >&2
    return 1
  fi

  timeout 30 /runtime/kubectl -n "$namespace" scale deployment/"$app" --replicas=1 || return 1
  /runtime/kubectl -n "$namespace" rollout status deployment/"$app" --timeout=180s || return 1
  rm -- "$marker"
}

# Attempt every pending deployment even if one rollout fails.
status=0
for marker in "$@"; do
  restart "$marker" || status=1
done
exit "$status"
