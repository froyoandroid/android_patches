#!/usr/bin/env bash
#
# Apply local patches to upstream-managed Project Infinity X (AOSP/LineageOS)
# projects. Infinity's own frameworks are used, not our forks.
#
# Run this once after every `repo sync`, before `lunch`/`m`. It is idempotent:
# already-applied patches are skipped, so re-running is safe. A patch that no
# longer applies (upstream moved under it) stops the script with a clear error
# so you can rebase it -- that loud failure is the whole point of preferring
# patches over a silent fork.
#
# Layout: patches live under this script's dir, mirroring the project path they
# target, e.g.  system/core/0001-*.patch  ->  $TOP/system/core
#
set -euo pipefail

PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Default to the Project Infinity X tree (~/Chopin/aosp); after
# `source build/envsetup.sh` ANDROID_BUILD_TOP points there anyway.
TOP="${ANDROID_BUILD_TOP:-$(cd "$PATCHES_DIR/.." && pwd)/aosp}"
if [ ! -d "$TOP/.repo" ]; then
    echo "ANDROID_BUILD_TOP ($TOP) is not a repo checkout" >&2
    exit 1
fi
BRANCH="local-patches"
GIT_NAME="$(git -C "$PATCHES_DIR" config user.name || echo Firenza)"
GIT_EMAIL="$(git -C "$PATCHES_DIR" config user.email || echo 75577700+froyoandroid@users.noreply.github.com)"

apply_one() {
    local proj="$1" patch="$2" dir="$TOP/$1"
    if [ ! -d "$dir/.git" ]; then
        echo "  ! skip: $proj not present (not synced?)"
        return 0
    fi
    # Already applied? A cleanly-reversing diff means the content is present.
    if git -C "$dir" apply --reverse --check "$patch" >/dev/null 2>&1; then
        echo "  = already applied: $(basename "$patch")"
        return 0
    fi
    # Put the commit on a topic branch so `repo sync` rebases it forward.
    # Never force-reset an existing branch: reuse it, or create it.
    ( cd "$dir" && { repo start "$BRANCH" . >/dev/null 2>&1 \
        || git checkout "$BRANCH" >/dev/null 2>&1 \
        || git checkout -b "$BRANCH" >/dev/null 2>&1; } )
    # The upstream checkouts carry no git identity (and global config is off
    # limits), so commit as the identity configured in this patches repo.
    if git -C "$dir" -c user.name="$GIT_NAME" -c user.email="$GIT_EMAIL" \
            am --committer-date-is-author-date "$patch" >/dev/null 2>&1; then
        echo "  + applied: $(basename "$patch")"
    else
        git -C "$dir" -c user.name="$GIT_NAME" -c user.email="$GIT_EMAIL" am --abort >/dev/null 2>&1 || true
        echo "  ! FAILED: $(basename "$patch") no longer applies to $proj -- rebase it" >&2
        return 1
    fi
}

# Optional args: only apply patches for these project paths
# (e.g. `apply-patches.sh packages/apps/Settings`). No args = all.
rc=0
while IFS= read -r -d '' patch; do
    proj="$(dirname "${patch#"$PATCHES_DIR"/}")"
    if [ "$#" -gt 0 ]; then
        want=0; for p in "$@"; do [ "$proj" = "${p%/}" ] && want=1; done
        [ "$want" = 1 ] || continue
    fi
    apply_one "$proj" "$patch" || rc=1
done < <(find "$PATCHES_DIR" -name '*.patch' -print0 | sort -z)

if [ "$rc" -ne 0 ]; then
    echo "One or more patches need attention (see above)." >&2
fi
exit "$rc"
