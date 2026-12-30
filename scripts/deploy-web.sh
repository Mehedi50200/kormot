#!/usr/bin/env bash
# Deploy Firebase Hosting (web), then tag and create the GitHub Release.
#
#   ./scripts/deploy-web.sh
#   ./scripts/deploy-web.sh --dry-run-tag
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DRY_TAG=0

usage() {
  cat <<'EOF'
Usage: deploy-web.sh [--dry-run-tag] [--] [firebase args...]

  Runs:  firebase deploy --only hosting:web
  Then:  ./scripts/tag-web-release.sh --deployed --push

  Firebase predeploy builds the site with node web/build.mjs.
  HEAD must already be in origin/prod, with no uncommitted web changes.
  --dry-run-tag    Deploy for real; do not create/push the tag or release.
  --               Extra args go to firebase deploy.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run-tag) DRY_TAG=1; shift ;;
    --label)
      echo "note: --label is ignored; web tags use web/VERSION" >&2
      shift 2
      ;;
    -h|--help) usage; exit 0 ;;
    --) shift; break ;;
    *) break ;;
  esac
done

REMOTE="${REMOTE:-origin}"
commit_sha="$(git rev-parse HEAD)"
short_sha="$(git rev-parse --short "$commit_sha")"

# Check before deploying, so a blocked tag never follows a live deploy.
if ! git fetch --no-tags "$REMOTE" "+refs/heads/prod:refs/remotes/$REMOTE/prod" >/dev/null 2>&1; then
  echo "error: could not fetch prod from $REMOTE" >&2
  exit 1
fi
if ! git merge-base --is-ancestor "$commit_sha" "refs/remotes/$REMOTE/prod"; then
  echo "error: commit $short_sha is not in $REMOTE/prod. Merge it into prod first, or check out prod." >&2
  exit 1
fi
dirty="$(git status --porcelain -- web firebase.json .firebaserc)"
if [[ -n "$dirty" ]]; then
  echo "error: uncommitted web changes. Commit and merge them into prod first." >&2
  echo "$dirty" >&2
  exit 1
fi

echo "==> firebase deploy --only hosting:web $*"
firebase deploy --only hosting:web "$@"

echo "==> deploy succeeded — tagging web release"
if [[ "$DRY_TAG" -eq 1 ]]; then
  ./scripts/tag-web-release.sh --deployed --dry-run --commit "$commit_sha"
else
  ./scripts/tag-web-release.sh --deployed --push --commit "$commit_sha"
fi
