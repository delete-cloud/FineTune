#!/bin/bash
# Run from a trusted machine after reviewing the Grok Build result.
set -euo pipefail
export GH_REPO=delete-cloud/FineTune
tag=${1:?vX.Y.Z-fork.N}
source_sha=${2:?Grok Build source commit}
archive=${3:?path to FineTune-N.zip}
digest=${4:?Grok Build SHA-256}
[[ "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+-fork\.([1-9][0-9]{0,8})$ ]]
build=${BASH_REMATCH[1]}
[[ "$source_sha" =~ ^[0-9a-f]{40}$ && "$digest" =~ ^[0-9a-f]{64}$ ]]
[[ "${archive##*/}" == "FineTune-$build.zip" ]]
test "$(shasum -a 256 "$archive" | cut -d' ' -f1)" = "$digest"
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
ditto -xk "$archive" "$work"
codesign --verify --deep --strict "$work/FineTune.app"
tip=$(gh api "repos/$GH_REPO/branches/maintained" --jq .commit.sha)
if [[ "$tip" != "$source_sha" ]]; then
  # A publisher-only change may land while a build is running.
  gh api "repos/$GH_REPO/compare/$source_sha...$tip" | python3 -c '
import json, sys
d = json.load(sys.stdin)
allowed = {".github/workflows/maintained.yml", "scripts/stage-maintained.sh", "scripts/sign-maintained.py", "updates/README.md"}
if d["status"] != "ahead" or len(d["files"]) >= 300 or any(
    f["filename"] not in allowed or f.get("previous_filename") for f in d["files"]
):
    raise SystemExit("Source changed, rebuild the maintained tip")
'
fi
gh release create "$tag" "$archive" --target "$tip" --draft --prerelease \
  --title "FineTune $tag (Apple silicon)" --notes "Personal Grok Build macOS build. Ad hoc signed, without notarization. Audio capture permission may be requested again.

Source: $source_sha
SHA256: $digest"
gh api --method POST "repos/$GH_REPO/git/refs" -f ref="refs/tags/$tag" -f sha="$tip" --jq .ref
gh workflow run maintained.yml --ref "$tag" -f sha256="$digest"
