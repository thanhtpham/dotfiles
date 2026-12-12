#!/usr/bin/env bash
# Exercise config synchronization in disposable clones (Bash and Git only).
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
temp_parent="$(cd "${TMPDIR:-/tmp}" && pwd -P)"
root="$(mktemp -d "$temp_parent/dotfiles-test.XXXXXXXX")"
trap '[[ "$root" == "$temp_parent"/dotfiles-test.???????? ]] && rm -rf -- "$root"' EXIT
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$root/gitconfig"
git config --global user.name 'Dotfiles test'
git config --global user.email 'dotfiles@example.invalid'

git -c init.defaultBranch=main init -q --bare "$root/upstream"
git -c init.defaultBranch=main init -q "$root/first"
first="$root/first"
second="$root/second"
mkdir "$first/scripts" "$root/first-live" "$root/second-live"
cp "$repo/scripts/"{config,zed}.sh "$first/scripts/"
cp "$repo/"{.gitattributes,.gitignore} "$first/"
git -C "$first" add .
git -C "$first" commit -qm 'Add configuration commands'
git -C "$first" remote add origin "$root/upstream"
git -C "$first" push -qu origin HEAD

config() {
    local machine="$1"
    shift
    DOTFILES_ZED_CONFIG_DIR="$root/$machine-live" bash "$root/$machine/scripts/config.sh" "$@"
}

expect_failure() {
    if "$@" >"$root/error" 2>&1; then
        printf 'Expected failure from %s\n' "$*" >&2
        exit 1
    fi
}

assert_output() {
    if ! grep -Fq -- "$1" "$root/error"; then
        cat "$root/error" >&2
        printf 'Missing expected message: %s\n' "$1" >&2
        exit 1
    fi
}

live="$root/first-live"
mkdir "$live/snippets"
printf '{"ui_font_size":14,"auto_install_extensions":{"toml":true}}\n' > "$live/settings.json"
printf '{}\n' > "$live/snippets/shell script.json"
printf 'runtime\n' > "$live/database.sqlite"
printf '{"context_servers":{"private":{}}}\n' > "$live/tasks.json"
config first link
mkdir "$first/.git/dotfiles-config.lock"
expect_failure config first adopt settings.json
assert_output 'Checkout is busy'
rmdir "$first/.git/dotfiles-config.lock"
expect_failure config first adopt settings.json tasks.json
assert_output 'may contain private settings'
[[ ! -e "$first/configs/zed/settings.json" ]]
expect_failure config first adopt database.sqlite
assert_output 'Unsupported Zed path'
config first adopt settings.json 'snippets/shell script.json'
config first link
cmp "$live/settings.json" "$first/configs/zed/settings.json"
git -C "$first" add -- configs/zed
git -C "$first" commit -qm 'Share settings and snippets'
config first push

git clone -q "$root/upstream" "$second"
other="$root/second-live"
printf '{}\n' > "$other/settings.json"
cp "$other/settings.json" "$root/original"
printf 'local only\n' > "$other/global_settings.json"
config second link
cmp "$live/settings.json" "$other/settings.json"
cmp "$live/snippets/shell script.json" "$other/snippets/shell script.json"
cmp "$root/original" "$other".dotfiles.local/backup.*/settings.json
[[ "$(cat "$other/global_settings.json")" == 'local only' ]]
[[ ! -e "$other/database.sqlite" ]]
config second link
set -- "$other".dotfiles.local/backup.*
[[ $# == 1 ]]

# Simulate the rename used by an atomic Settings UI save.
printf '{"ui_font_size":16}\n' > "$live/replacement"
mv "$live/replacement" "$live/settings.json"
config first status > "$root/error"
assert_output 'Zed needs collect: settings.json'
expect_failure config first pull
assert_output 'Zed needs collect: settings.json'
config first collect
cmp "$live/settings.json" "$first/configs/zed/settings.json"
expect_failure config first sync
assert_output 'Checkout has changes'
git -C "$first" commit -qam 'Change font size'
config first sync
config second sync
cmp "$live/settings.json" "$other/settings.json"

# A conflict on either side of the copy keeps both files intact.
printf '{"ui_font_size":18}\n' > "$other/settings.json"
printf '{"ui_font_size":20}\n' > "$second/configs/zed/settings.json"
expect_failure config second collect
assert_output 'Zed conflict'
[[ "$(cat "$other/settings.json")" == '{"ui_font_size":18}' ]]
[[ "$(cat "$second/configs/zed/settings.json")" == '{"ui_font_size":20}' ]]
cp "$other/settings.json" "$second/configs/zed/settings.json"
config second link
git -C "$second" commit -qam 'Change font on second machine'
second_head="$(git -C "$second" rev-parse HEAD)"

rm "$live/snippets/shell script.json"
config first collect
git -C "$first" commit -qam 'Remove snippet'
config first push
expect_failure config second sync
assert_output 'commits diverged'
[[ "$(git -C "$second" rev-parse HEAD)" == "$second_head" ]]
git -C "$second" rebase --quiet '@{upstream}'
config second link
[[ ! -e "$other/snippets/shell script.json" ]]
config second sync
config first pull
cmp "$live/settings.json" "$other/settings.json"

# Scan each outgoing commit, even when a following commit removed the secret.
printf '{"api_key":"redacted-test-value"}\n' > "$first/configs/zed/debug.json"
git -C "$first" add configs/zed/debug.json
git -C "$first" commit -qm 'Add unsafe debug config'
git -C "$first" rm -q configs/zed/debug.json
git -C "$first" commit -qm 'Remove unsafe debug config'
expect_failure config first push
assert_output 'may contain private settings'
printf 'unrelated\n' > "$second/unrelated"
git -C "$second" add unrelated
git -C "$second" commit -qm 'Unrelated change'
expect_failure config second push
assert_output 'includes an unrelated path'

git -C "$first" remote set-url origin "$root/missing-upstream"
config first status > "$root/error" 2>&1
assert_output 'Upstream unavailable'
expect_failure config first sync
assert_output 'Could not fetch upstream'
config first unlink
config first unlink
[[ -f "$live/settings.json" && -f "$live/database.sqlite" ]]
printf 'Configuration sync tests passed.\n'
