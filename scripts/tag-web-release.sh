#!/usr/bin/env bash
# Tag the web deploy and create the matching GitHub Release.
# Call only after Hosting deploy succeeded. Local deploy-web.sh and prod CI both do this.
#
#   ./scripts/tag-web-release.sh --deployed --push
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION_FILE="web/VERSION"
REMOTE="${REMOTE:-origin}"
PUSH=0
DRY=0
DEPLOYED=0
COMMIT="HEAD"
FORCE=0

usage() {
  cat <<'EOF'
Usage: tag-web-release.sh --deployed [--push] [--commit <rev>] [--dry-run] [--force]

  Reads web/VERSION and creates:
    annotated tag   web/v<version>     e.g. web/v1.0.0
    GitHub Release  same tag

  --deployed  Required. Confirms Hosting deploy already succeeded.
  --push      Push the tag, then create the GitHub Release.
  --commit    Commit to tag (default: HEAD).
  --dry-run   Print only.
  --force     Allow dirty web sources.

  If web/v<version> already points at another commit, this skips.
  Bump web/VERSION before the next web release.
  The commit must already be in origin/prod (--force does not skip this).
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --deployed) DEPLOYED=1; shift ;;
    --push) PUSH=1; shift ;;
    --dry-run) DRY=1; shift ;;
    --force) FORCE=1; shift ;;
    --commit)
      [[ $# -ge 2 ]] || { echo "error: --commit needs a revision" >&2; exit 2; }
      COMMIT="$2"; shift 2
      ;;
    --label|--date)
      echo "note: $1 is ignored; web tags use web/VERSION" >&2
      shift 2
      ;;
    -h|--help) usage; exit 0 ;;
    *)
      echo "error: unknown arg: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

cd "$ROOT"

git fetch --tags "$REMOTE" >/dev/null 2>&1 || true

if [[ "$DEPLOYED" -ne 1 && "$DRY" -ne 1 ]]; then
  echo "error: refuse to tag without --deployed" >&2
  exit 1
fi

commit_sha="$(git rev-parse --verify "$COMMIT^{commit}")"
short_sha="$(git rev-parse --short "$commit_sha")"

# Tags and releases are only for commits already in prod. No --force bypass.
if ! git fetch --no-tags "$REMOTE" "+refs/heads/prod:refs/remotes/$REMOTE/prod" >/dev/null 2>&1; then
  echo "error: could not fetch prod from $REMOTE" >&2
  exit 1
fi
if ! git merge-base --is-ancestor "$commit_sha" "refs/remotes/$REMOTE/prod"; then
  echo "error: commit $short_sha is not in $REMOTE/prod. Merge it into prod first, with a merge commit." >&2
  exit 1
fi
version="$(git show "${commit_sha}:${VERSION_FILE}" | tr -d '[:space:]')"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "error: ${VERSION_FILE} at $short_sha must be X.Y.Z (got: ${version:-empty})" >&2
  exit 1
fi
tag="web/v${version}"

echo "Web release"
echo "  version : $version"
echo "  tag     : $tag"
echo "  commit  : $short_sha"

web_dirty="$(git status --porcelain -- web firebase.json .firebaserc 2>/dev/null || true)"
if [[ -n "$web_dirty" ]]; then
  if [[ "$DRY" -eq 1 ]]; then
    echo "note: uncommitted web changes (ok for --dry-run)"
  elif [[ "$FORCE" -ne 1 ]]; then
    echo "error: uncommitted web changes. Commit first, or --force." >&2
    echo "$web_dirty" >&2
    exit 1
  fi
fi

github_release() {
  if ! command -v gh >/dev/null 2>&1; then
    echo "error: gh is required to create the GitHub Release" >&2
    exit 1
  fi
  if gh release view "$tag" >/dev/null 2>&1; then
    echo "ok: GitHub release $tag already exists"
    return 0
  fi
  if [[ "$DRY" -eq 1 ]]; then
    echo "dry-run: would create GitHub release $tag"
    return 0
  fi
  gh release create "$tag" --verify-tag --title "web ${version}" --notes "Web ${version}

Deployed to https://kormot.com
Commit: \`${short_sha}\`"
  echo "created: GitHub release $tag"
}

if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
  existing="$(git rev-parse "refs/tags/$tag^{}")"
  if [[ "$existing" != "$commit_sha" ]]; then
    echo "skip: $tag already points at $(git rev-parse --short "$existing"). Bump web/VERSION for a new web release."
    exit 0
  fi
  echo "ok: tag $tag already points at $short_sha"
elif git ls-remote --tags "$REMOTE" "refs/tags/$tag" | grep -q .; then
  echo "skip: $tag already exists on $REMOTE. Bump web/VERSION for a new web release."
  exit 0
else
  if [[ "$DRY" -eq 1 ]]; then
    echo "dry-run: would create annotated tag $tag on $short_sha"
  else
    git tag -a "$tag" "$commit_sha" -m "Web ${version}

Tagged after successful Hosting deploy.
Commit: ${commit_sha}
"
    echo "created: $tag → $short_sha"
  fi
fi

if [[ "$PUSH" -eq 1 ]]; then
  if [[ "$DRY" -eq 1 ]]; then
    echo "dry-run: would push $tag → $REMOTE"
    github_release
  else
    git push "$REMOTE" "refs/tags/$tag"
    echo "pushed: $REMOTE $tag"
    github_release
  fi
elif [[ "$DRY" -eq 1 ]]; then
  echo "dry-run: GitHub release needs --push"
else
  echo "local only — re-run with --deployed --push"
fi
