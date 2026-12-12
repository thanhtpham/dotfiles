#!/usr/bin/env bash
set -euo pipefail
umask 077

die() {
    printf '[ERROR] %s\n' "$*" >&2
    exit 1
}

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$repo"
# shellcheck source=scripts/zed.sh
source "$repo/scripts/zed.sh"

unlock() {
    if ! zed_unlock; then
        printf 'Could not remove the Zed operation lock.\n' >&2
    fi
    rmdir -- "$repo_lock"
}

require_clean() {
    local changes
    changes="$(git status --porcelain --untracked-files=normal)"
    [[ -z "$changes" ]] || die 'Checkout has changes. Review and commit or set them aside before syncing.'
}

require_ready() {
    require_clean
    local marker
    for marker in MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD rebase-merge rebase-apply sequencer; do
        [[ ! -e "$(git rev-parse --git-path "$marker")" ]] || die 'Finish the current Git operation first.'
    done
    if zed_active; then
        zed_reconcile check
    fi
}

find_upstream() {
    branch="$(git symbolic-ref --quiet --short HEAD)" &&
        remote="$(git config --get "branch.$branch.remote")" &&
        merge_ref="$(git config --get "branch.$branch.merge")" &&
        upstream="$(git rev-parse --symbolic-full-name '@{upstream}')" &&
        [[ "$remote" != . && "$merge_ref" == refs/heads/* && "$upstream" == refs/remotes/* ]]
}

fetch_upstream() {
    git fetch --no-tags "$remote" "$merge_ref"
}

review_outgoing() {
    local commit path entry mode type object
    git rev-list "$1..HEAD" > "$zed_state/lock/commits"
    while IFS= read -r commit; do
        git diff-tree --root -m -r --no-commit-id --name-only --no-renames -z "$commit" > "$zed_state/lock/paths"
        while IFS= read -r -d '' path; do
            if [[ "$path" != configs/zed/* ]] || ! zed_allowed "${path#configs/zed/}"; then
                die "Outgoing commit $commit includes an unrelated path: $path"
            fi
            entry="$(git ls-tree "$commit" -- "$path")"
            [[ -n "$entry" ]] || continue  # Deleted in this commit.
            read -r mode type object _ <<< "$entry"
            [[ "$mode" == 100644 || "$mode" == 100755 ]] ||
                die "Outgoing commit $commit does not store $path as a regular file."
            [[ "$type" == blob ]] || die "Could not read $path in $commit."
            git cat-file blob "$object" > "$zed_state/lock/blob"
            zed_review "$path ($commit)" "$zed_state/lock/blob"
        done < "$zed_state/lock/paths"
    done < "$zed_state/lock/commits"
}

show_status() {
    if find_upstream; then
        if ! fetch_upstream; then
            printf 'Upstream unavailable. Git status uses the last fetched state.\n' >&2
        fi
    else
        printf 'No remote upstream is configured for this branch.\n' >&2
    fi
    git status --short --branch
    if zed_active; then
        printf 'Zed configuration: %s\n' "$(zed_display_path "$zed_live")"
        zed_reconcile status
    else
        printf 'Zed configuration is unlinked.\n'
    fi
}

sync_git() {
    local action="$1" local_head remote_head
    require_ready
    find_upstream || die 'Configure a remote upstream for the current branch first.'
    fetch_upstream || die 'Could not fetch upstream. Checkout and live files are unchanged.'
    require_ready
    local_head="$(git rev-parse HEAD)"
    remote_head="$(git rev-parse --verify 'FETCH_HEAD^{commit}')"

    if [[ "$local_head" == "$remote_head" ]]; then
        printf 'Git is up to date.\n'
    elif git merge-base --is-ancestor "$local_head" "$remote_head"; then
        [[ "$action" != push ]] || die 'Branch is behind upstream. Pull before pushing.'
        git -c merge.autostash=false merge --ff-only "$remote_head"
    elif git merge-base --is-ancestor "$remote_head" "$local_head"; then
        if [[ "$action" != pull ]]; then
            review_outgoing "$remote_head"
            # Push the exact reviewed commit to the exact upstream branch.
            [[ "$(git rev-parse HEAD)" == "$local_head" ]] || die 'HEAD changed during review.'
            git push --no-follow-tags --recurse-submodules=no "$remote" "$local_head:$merge_ref"
        else
            printf 'Branch is ahead of upstream. No incoming changes.\n'
        fi
    else
        die 'Local and upstream commits diverged. Reconcile them explicitly before retrying.'
    fi
    if [[ "$action" != push ]] && zed_active; then
        zed_reconcile apply
    fi
}

case "${1:-}" in
    link|unlink|adopt|collect|status|pull|push|sync) action="$1"; shift ;;
    *) die 'Usage: bash scripts/config.sh {link|unlink|adopt FILE...|collect|status|pull|push|sync}' ;;
esac
[[ "$action" == adopt || $# == 0 ]] || die "$action does not take file arguments."
zed_init "$repo"
repo_lock="$(git rev-parse --git-path dotfiles-config.lock)"
mkdir -- "$repo_lock" 2>/dev/null || die "Checkout is busy ($repo_lock)."
trap unlock EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
zed_lock

case "$action" in
    link) zed_link ;;
    unlink)
        if zed_active; then
            rm -- "$zed_state/checkout"
            printf 'Zed unlinked. Live files and backups are still on this machine.\n'
        fi
        ;;
    adopt|collect)
        zed_active || die 'Link the Zed configuration before collecting or adopting.'
        zed_reconcile "$action" "$@"
        ;;
    status) show_status ;;
    pull|push|sync) sync_git "$action" ;;
esac
