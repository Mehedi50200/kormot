#!/usr/bin/env bash
# Bump the version of one surface. Only edits files; commit them yourself.
#
#   ./scripts/update-version.sh --web --patch
#
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# Project config. Source is a VERSION file, package.json, or pubspec.yaml.
MOBILE_SRC=""
ADMIN_SRC=""
WEB_SRC="web/VERSION"
BACKEND_SRC=""

usage() {
  cat <<'USAGE'
Usage: update-version.sh --web <--major|--minor|--patch>

  --web    web/VERSION

  --major  1.2.3 -> 2.0.0
  --minor  1.2.3 -> 1.3.0
  --patch  1.2.3 -> 1.2.4
USAGE
}

die() { echo "error: $*" >&2; exit 1; }

SURFACE=""
KIND=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --mobile|--admin|--web|--backend)
      [[ -z "$SURFACE" ]] || die "choose one surface"
      SURFACE="${1#--}"; shift ;;
    --major|--minor|--patch)
      [[ -z "$KIND" ]] || die "choose one of --major, --minor, --patch"
      KIND="${1#--}"; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "error: unknown arg: $1" >&2; usage >&2; exit 2 ;;
  esac
done
[[ -n "$SURFACE" && -n "$KIND" ]] || { usage >&2; exit 2; }

case "$SURFACE" in
  mobile) SRC="$MOBILE_SRC" ;;
  admin) SRC="$ADMIN_SRC" ;;
  web) SRC="$WEB_SRC" ;;
  backend) SRC="$BACKEND_SRC" ;;
esac
[[ -n "$SRC" ]] || die "this project has no $SURFACE to version"
[[ -f "$SRC" ]] || die "missing $SRC"

# Every edit goes to a staging dir first, so a failure leaves files untouched.
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
FILES=()

staged() {
  if [[ ! -f "$STAGE/$1" ]]; then
    [[ -f "$1" ]] || die "missing $1"
    mkdir -p "$STAGE/$(dirname "$1")"
    cp -p "$1" "$STAGE/$1"
  fi
}

# edit <file> <perl substitution>  ($ENV{NEW} and $ENV{OLD} are available)
edit() {
  staged "$1"
  FILES+=("$1")
  perl -0pi -e "($2) or die qq{error: no version found in $1\\n}" "$STAGE/$1"
}

case "$SRC" in
  *pubspec.yaml) current="$(perl -ne 'print $1 and exit if /^version:\s*(\S+)/' "$SRC")" ;;
  *package.json) current="$(perl -ne 'print $1 and exit if /^  "version":\s*"([^"]*)"/' "$SRC")" ;;
  *) current="$(tr -d '[:space:]' < "$SRC")" ;;
esac

old="${current%%+*}"
if [[ "$SURFACE" == mobile ]]; then
  [[ "$current" =~ ^[0-9]+\.[0-9]+\.[0-9]+\+[0-9]+$ ]] || die "$SRC version must be X.Y.Z+code (got: ${current:-empty})"
else
  [[ "$current" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "$SRC version must be X.Y.Z (got: ${current:-empty})"
fi

IFS=. read -r major minor patch <<< "$old"
major=$((10#$major)); minor=$((10#$minor)); patch=$((10#$patch))
case "$KIND" in
  major) major=$((major + 1)); minor=0; patch=0 ;;
  minor) minor=$((minor + 1)); patch=0 ;;
  patch) patch=$((patch + 1)) ;;
esac
new="${major}.${minor}.${patch}"
next="$new"
[[ "$SURFACE" == mobile ]] && next="${new}+$((10#${current#*+} + 1))"
export OLD="$old" NEW="$new" NEXT="$next"

case "$SURFACE" in
  mobile) tag="android/v$next" ;;
  backend) tag="" ;;
  *) tag="$SURFACE/v$new" ;;
esac
if [[ -n "$tag" ]] && git rev-parse -q --verify "refs/tags/$tag" >/dev/null 2>&1; then
  die "tag $tag already exists"
fi

case "$SRC" in
  *pubspec.yaml) edit "$SRC" 's/^(version:\s*)\S+/$1$ENV{NEXT}/m' ;;
  *package.json)
    edit "$SRC" 's/^(  "version":\s*")[^"]*/$1$ENV{NEW}/m'
    lock="${SRC%package.json}package-lock.json"
    if [[ -f "$lock" ]]; then
      edit "$lock" 's/^(  "version":\s*")[^"]*/$1$ENV{NEW}/m and s/(""\s*:\s*\{[^}]*?"version":\s*")[^"]*/$1$ENV{NEW}/'
    fi
    ;;
  *) edit "$SRC" 's/\S+/$ENV{NEW}/' ;;
esac

for f in "${FILES[@]}"; do
  cp "$STAGE/$f" "$f"
done

echo "$SURFACE: $current -> $next"
printf '  updated %s\n' "${FILES[@]}"
case "$SURFACE" in
  mobile)
    echo "Next: add release-docs/${new//./_}_mobile.md, commit, merge into prod, then ./scripts/build-aab.sh"
    ;;
  backend) echo "Next: commit and promote. Backend is not tagged." ;;
  *) echo "Next: commit and merge into prod. $tag is created after a successful deploy." ;;
esac
