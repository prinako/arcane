#!/usr/bin/env bash
set -euo pipefail

UPSTREAM_REMOTE="${UPSTREAM_REMOTE:-upstream}"
ORIGIN_REMOTE="${ORIGIN_REMOTE:-origin}"
BASE_BRANCH="${BASE_BRANCH:-main}"
TARGET_BRANCH="${TARGET_BRANCH:-}"

DRY_RUN=false
NO_PUSH=false
PREFER_ORIGIN=false

usage() {
    cat <<EOF
Usage: $(basename "$0") [options]

Creates a new branch from ${ORIGIN_REMOTE}/${BASE_BRANCH}, merges ${UPSTREAM_REMOTE}/${BASE_BRANCH}
into it while keeping all custom fork commits and code intact, and pushes that branch
to ${ORIGIN_REMOTE} so ${ORIGIN_REMOTE}/${BASE_BRANCH} stays untouched until you merge or open a PR.

Options:
  -b, --target-branch <name>
                   Branch name to create and push (default: sync/upstream-<sha>).
                   Pass '${BASE_BRANCH}' to merge directly into ${BASE_BRANCH}.
  --dry-run        Fetch remotes, preview incoming commits, and check for conflicts
                   without creating branches or pushing.
  --no-push        Create and merge the branch locally, but do not push to ${ORIGIN_REMOTE}.
  --prefer-origin  Pass '-X ours' to git merge so conflicting hunks automatically
                   keep ${ORIGIN_REMOTE}/${BASE_BRANCH}'s version (non-conflicting upstream
                   changes are still merged). Use with care on shared files.
  -h, --help       Show this help message.

Environment overrides:
  UPSTREAM_REMOTE  Upstream remote name (default: upstream)
  ORIGIN_REMOTE    Fork remote name (default: origin)
  BASE_BRANCH      Base branch on both remotes (default: main)
  TARGET_BRANCH    Target branch name (default: sync/upstream-<sha>)
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -b | --target-branch)
            if [[ $# -lt 2 || -z "$2" ]]; then
                echo "Error: $1 requires a branch name." >&2
                exit 1
            fi
            TARGET_BRANCH="$2"
            shift 2
            ;;
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --no-push)
            NO_PUSH=true
            shift
            ;;
        --prefer-origin)
            PREFER_ORIGIN=true
            shift
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

repo_root=$(git rev-parse --show-toplevel)
cd "$repo_root"

# Ensure no merge, rebase, or cherry-pick is in progress.
git_dir=$(git rev-parse --git-dir)
if [[ -f "$git_dir/MERGE_HEAD" || -d "$git_dir/rebase-merge" || -d "$git_dir/rebase-apply" || -f "$git_dir/CHERRY_PICK_HEAD" ]]; then
    echo "Error: a git operation (merge/rebase/cherry-pick) is already in progress." >&2
    exit 1
fi

# Require a clean working tree unless running a read-only dry run.
if [[ "$DRY_RUN" == false && -n "$(git status --porcelain)" ]]; then
    echo "Error: working tree is not clean. Commit or stash your changes first." >&2
    exit 1
fi

# Verify remotes exist and point to different repositories.
origin_url=$(git remote get-url "$ORIGIN_REMOTE" 2>/dev/null) || {
    echo "Error: remote '$ORIGIN_REMOTE' does not exist." >&2
    exit 1
}
upstream_url=$(git remote get-url "$UPSTREAM_REMOTE" 2>/dev/null) || {
    echo "Error: remote '$UPSTREAM_REMOTE' does not exist." >&2
    exit 1
}
if [[ "$origin_url" == "$upstream_url" ]]; then
    echo "Error: '$ORIGIN_REMOTE' and '$UPSTREAM_REMOTE' point to the same URL ($origin_url)." >&2
    exit 1
fi

echo "Fetching ${ORIGIN_REMOTE}/${BASE_BRANCH} and ${UPSTREAM_REMOTE}/${BASE_BRANCH}..."
git fetch --quiet "$ORIGIN_REMOTE" "$BASE_BRANCH"
git fetch --quiet "$UPSTREAM_REMOTE" "$BASE_BRANCH"

origin_ref="${ORIGIN_REMOTE}/${BASE_BRANCH}"
upstream_ref="${UPSTREAM_REMOTE}/${BASE_BRANCH}"

origin_sha=$(git rev-parse "$origin_ref")
upstream_sha=$(git rev-parse "$upstream_ref")

if git merge-base --is-ancestor "$upstream_sha" "$origin_sha"; then
    echo "${origin_ref} (${origin_sha:0:9}) already contains ${upstream_ref} (${upstream_sha:0:9}). Nothing to do."
    exit 0
fi

if [[ -z "$TARGET_BRANCH" ]]; then
    TARGET_BRANCH="sync/upstream-${upstream_sha:0:9}"
fi

incoming_count=$(git rev-list --count "${origin_sha}..${upstream_sha}")
fork_count=$(git rev-list --count "${upstream_sha}..${origin_sha}")
echo "Upstream is ${incoming_count} commit(s) ahead of ${origin_ref}."
echo "Fork (${origin_ref}) has ${fork_count} custom commit(s) that will be preserved."
echo "Target branch: ${TARGET_BRANCH} (from ${origin_ref})"

# Check if upstream touches any files customized on the fork.
merge_base=$(git merge-base "$origin_sha" "$upstream_sha")
overlap=$(comm -12 \
    <(git diff --name-only "$merge_base" "$origin_sha" | sort -u) \
    <(git diff --name-only "$merge_base" "$upstream_sha" | sort -u))

if [[ -n "$overlap" ]]; then
    echo ""
    echo "Files modified on both ${origin_ref} and ${upstream_ref}:"
    while IFS= read -r file; do
        echo "  - $file"
    done <<<"$overlap"
fi

if [[ "$DRY_RUN" == true ]]; then
    echo ""
    echo "Checking merge result (dry run)..."
    set +e
    merge_tree_out=$(git merge-tree --write-tree --name-only "$origin_sha" "$upstream_sha" 2>&1)
    merge_tree_rc=$?
    set -e

    if [[ $merge_tree_rc -eq 0 ]]; then
        echo "Dry run passed: ${upstream_ref} merges cleanly into ${origin_ref} with no conflicts."
    else
        echo "Dry run detected merge conflicts:"
        printf '%s\n' "$merge_tree_out" | tail -n +2
        if [[ "$PREFER_ORIGIN" == true ]]; then
            echo ""
            echo "Note: --prefer-origin will auto-resolve conflicting hunks in favor of ${origin_ref}."
        fi
        exit 1
    fi
    exit 0
fi

original_branch=$(git symbolic-ref --quiet --short HEAD || true)
switched_branch=false

if [[ "$TARGET_BRANCH" == "$BASE_BRANCH" ]]; then
    if [[ "$original_branch" != "$BASE_BRANCH" ]]; then
        if git show-ref --verify --quiet "refs/heads/${BASE_BRANCH}"; then
            git checkout --quiet "$BASE_BRANCH"
        else
            git checkout --quiet -b "$BASE_BRANCH" "$origin_ref"
        fi
        switched_branch=true
    fi

    # Ensure local BASE_BRANCH does not have unpushed commits diverging from origin/BASE_BRANCH.
    local_sha=$(git rev-parse HEAD)
    if [[ "$local_sha" != "$origin_sha" ]]; then
        if git merge-base --is-ancestor "$local_sha" "$origin_sha"; then
            git merge --ff-only --quiet "$origin_ref"
        else
            echo "Error: local '${BASE_BRANCH}' (${local_sha:0:9}) has commits not on ${origin_ref} (${origin_sha:0:9})." >&2
            echo "Push or reconcile local '${BASE_BRANCH}' before syncing directly onto it." >&2
            if [[ "$switched_branch" == true && -n "$original_branch" ]]; then
                git checkout --quiet "$original_branch"
            fi
            exit 1
        fi
    fi
else
    if git show-ref --verify --quiet "refs/heads/${TARGET_BRANCH}"; then
        echo "Error: local branch '${TARGET_BRANCH}' already exists." >&2
        echo "Delete it (git branch -D ${TARGET_BRANCH}) or choose another name with --target-branch." >&2
        exit 1
    fi
    git checkout --quiet -b "$TARGET_BRANCH" "$origin_ref"
    switched_branch=true
fi

merge_args=(--no-ff --no-edit -m "Merge ${upstream_ref} into ${TARGET_BRANCH}")
if [[ "$PREFER_ORIGIN" == true ]]; then
    merge_args+=(-X ours)
fi

echo ""
echo "Merging ${upstream_ref} (${upstream_sha:0:9}) into ${TARGET_BRANCH} (${origin_sha:0:9})..."
if ! git merge "${merge_args[@]}" "$upstream_ref"; then
    echo "" >&2
    echo "Merge stopped due to conflicts on '${TARGET_BRANCH}'. Nothing has been pushed to ${ORIGIN_REMOTE}." >&2
    echo "Conflicting files:" >&2
    git diff --name-only --diff-filter=U | sed 's/^/  - /' >&2
    echo "" >&2
    echo "Next steps:" >&2
    echo "  1. Resolve the conflicts, then run:" >&2
    echo "       git add <files> && git commit && git push -u ${ORIGIN_REMOTE} ${TARGET_BRANCH}" >&2
    if [[ "$TARGET_BRANCH" == "$BASE_BRANCH" ]]; then
        echo "  2. Or abort and restore cleanly:" >&2
        echo "       git merge --abort" >&2
    else
        echo "  2. Or abort and remove the sync branch (${BASE_BRANCH} is untouched):" >&2
        echo "       git merge --abort && git checkout ${original_branch:-$BASE_BRANCH} && git branch -D ${TARGET_BRANCH}" >&2
    fi
    echo "  3. Or abort and re-run with --prefer-origin to keep ${origin_ref} on conflicting hunks." >&2
    exit 1
fi

new_sha=$(git rev-parse HEAD)
echo "Merged cleanly on '${TARGET_BRANCH}': ${origin_sha:0:9} -> ${new_sha:0:9}"

if [[ "$NO_PUSH" == true ]]; then
    echo "Skipping push (--no-push). To push manually: git push -u ${ORIGIN_REMOTE} ${TARGET_BRANCH}"
else
    echo "Pushing ${TARGET_BRANCH} to ${ORIGIN_REMOTE}..."
    git push -u "$ORIGIN_REMOTE" "$TARGET_BRANCH"
    echo "Done! ${ORIGIN_REMOTE}/${TARGET_BRANCH} is ready (synced with ${upstream_ref} ${upstream_sha:0:9})."
    if [[ "$TARGET_BRANCH" != "$BASE_BRANCH" ]]; then
        echo ""
        echo "${origin_ref} was NOT modified. Next step — review and merge via PR:"
        echo "  gh pr create --base ${BASE_BRANCH} --head ${TARGET_BRANCH} --title \"chore: sync ${upstream_ref} (${upstream_sha:0:9})\""
    fi
fi

if [[ "$switched_branch" == true && -n "$original_branch" ]]; then
    git checkout --quiet "$original_branch"
fi
