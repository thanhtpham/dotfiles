#!/usr/bin/env bash
# Zed uses ordinary live files. Keep the last agreed content for each managed path.

zed_init() {
    zed_checkout="$1"
    zed_platform="$(uname -s)"
    case "$zed_platform" in
        MINGW*|MSYS*) zed_live="$(cygpath -u "${APPDATA:?APPDATA is required}")/Zed" ;;
        Darwin) zed_live="$HOME/.config/zed" ;;
        Linux) zed_live="${FLATPAK_XDG_CONFIG_HOME:-${XDG_CONFIG_HOME:-$HOME/.config}}/zed" ;;
        *) die 'Unsupported platform for Zed.' ;;
    esac
    if [[ -n "${DOTFILES_ZED_CONFIG_DIR:-}" ]]; then
        zed_live="$DOTFILES_ZED_CONFIG_DIR"
        case "$zed_platform" in
            MINGW*|MSYS*) zed_live="$(cygpath -u "$zed_live")" ;;
        esac
    fi
    zed_live="${zed_live%/}"
    [[ "$zed_live" == /* && "$zed_live/" != */../* && "$zed_live/" != */./* ]] ||
        die 'Use an absolute Zed configuration directory.'
    if [[ -d "${zed_live%/*}" ]]; then
        zed_live="$(cd "${zed_live%/*}" && pwd -P)/${zed_live##*/}"
    fi
    zed_state="$zed_live.dotfiles.local"
    zed_shared="$zed_checkout/configs/zed"
    if [[ "$zed_live/" == "$zed_checkout/"* || "$zed_state/" == "$zed_checkout/"* ]]; then
        die 'Keep the live Zed configuration and its backups outside the checkout.'
    fi
    [[ ! -L "$zed_checkout/configs" ]] || die 'Expected a regular configs directory in the checkout.'
}

zed_display_path() {
    case "$zed_platform" in
        MINGW*|MSYS*) cygpath -wa "$1" ;;
        *) printf '%s\n' "$1" ;;
    esac
}

zed_allowed() {
    case "$1" in
        settings.json|keymap.json|tasks.json|debug.json) return 0 ;;
        *.local.json) return 1 ;;
    esac
    [[ "$1" =~ ^(snippets|themes)/[[:alnum:]_.-][[:alnum:]_.\ -]*\.json$ ]]
}

# Scan complete files, including JSONC comments. Fail closed on a scan error.
zed_review() {
    local result
    local private='-----BEGIN .*PRIVATE KEY-----|github_pat_|gh[pousr]_[[:alnum:]_]{16,}|sk-[[:alnum:]_-]{16,}|AKIA[[:alnum:]]{16}|Bearer[[:space:]]+[[:alnum:]_.-]+|/((home|Users|mnt/[a-z])/|root/)|[a-z]:[\\/]+|[\\/]+\.ssh[\\/]|"(ssh_connections|wsl_connections|context_servers|env|headers|authorization|api[_-]?key|access[_-]?token|token|password|secret|proxy)"[[:space:]]*:'
    if LC_ALL=C grep -Eiq -- "$private" "$2"; then
        die "$1 may contain private settings. Keep those values local before exporting or publishing."
    else
        result=$?
        [[ "$result" == 1 ]] || die "Could not scan $1."
    fi
}

zed_check_path() {
    local root="$1" name="$2" dir
    [[ ! -L "$root" && ( ! -e "$root" || -d "$root" ) ]] ||
        die "Expected a regular directory at $root."
    if [[ "$name" == */* ]]; then
        dir="${name%/*}"
        [[ ! -L "$root/$dir" && ( ! -e "$root/$dir" || -d "$root/$dir" ) ]] ||
            die "Expected a regular directory at $root/$dir."
    fi
    [[ ! -L "$root/$name" && ( ! -e "$root/$name" || -f "$root/$name" ) ]] ||
        die "Expected a regular file at $root/$name."
}

zed_hash() {
    if [[ -f "$1" ]]; then
        git hash-object --no-filters -- "$1"
    else
        printf '%s\n' -
    fi
}

zed_lock() {
    [[ ! -L "$zed_state" ]] || die "Expected a regular directory at $zed_state."
    mkdir -p -- "$zed_state"
    mkdir -- "$zed_state/lock" 2>/dev/null || die "Zed configuration is busy ($zed_state/lock)."
    zed_locked=1
    zed_check_path "$zed_state" checkout
    [[ ! -L "$zed_state/baseline" ]] || die "Expected a regular directory at $zed_state/baseline."
}

zed_unlock() {
    if [[ "${zed_locked:-0}" == 1 ]]; then
        rm -f -- "$zed_state"/lock/{paths,commits,blob,baseline,checkout}
        rmdir -- "$zed_state/lock"
    fi
}

zed_active() {
    [[ -f "$zed_state/checkout" ]] || return 1
    [[ "$(cat "$zed_state/checkout")" == "$zed_checkout" ]] ||
        die "Zed configuration is managed by another checkout. Unlink it there first."
}

zed_paths() {
    git ls-files -z -- configs/zed/ > "$zed_state/lock/paths"
    local path name
    while IFS= read -r -d '' path; do
        name="${path#configs/zed/}"
        zed_allowed "$name" || die "Unsupported tracked Zed path: $path"
        paths+=("$name")
    done < "$zed_state/lock/paths"
    rm -- "$zed_state/lock/paths"

    # Include explicitly adopted files before staging, and files removed upstream.
    local record known
    for record in "$zed_state"/baseline/*.json "$zed_state"/baseline/{snippets,themes}/*.json; do
        [[ -f "$record" ]] || continue
        name="${record#"$zed_state/baseline/"}"
        known=0
        for path in "${paths[@]+"${paths[@]}"}"; do
            [[ "$path" != "$name" ]] || known=1
        done
        if [[ $known == 0 ]]; then
            paths+=("$name")
        fi
    done
}

zed_backup() {
    if [[ -z "$backup" ]]; then
        backup="$(mktemp -d "$zed_state/backup.XXXXXXXX")"
        printf 'Backup saved in %s\n' "$(zed_display_path "$backup")"
    fi
    mkdir -p -- "$(dirname "$backup/$1")"
    cp -p -- "$zed_live/$1" "$backup/$1"
}

# Recheck both sides before writing and remember only the bytes that were agreed.
zed_transfer() {
    local name="$1" source="$2" destination="$3" expected_source="$4" expected_destination="$5"
    local tmp
    [[ "$(zed_hash "$source/$name")" == "$expected_source" &&
       "$(zed_hash "$destination/$name")" == "$expected_destination" ]] ||
        die "$name changed during the operation. Retry after closing Zed."
    if [[ "$destination" == "$zed_live" && "$expected_destination" != - ]]; then
        zed_backup "$name"
        [[ "$(zed_hash "$backup/$name")" == "$expected_destination" ]] ||
            die "$name changed during backup. Retry after closing Zed."
    fi
    if [[ "$expected_source" == - ]]; then
        [[ "$(zed_hash "$destination/$name")" == "$expected_destination" ]] ||
            die "$name changed during backup. Retry after closing Zed."
        rm -- "$destination/$name"
    else
        mkdir -p -- "$(dirname "$destination/$name")"
        tmp="$(mktemp "$destination/$name.dotfiles.XXXXXXXX")"
        if ! cp -- "$source/$name" "$tmp" || [[ "$(zed_hash "$tmp")" != "$expected_source" ||
            "$(zed_hash "$destination/$name")" != "$expected_destination" ]] ||
            ! mv -f -- "$tmp" "$destination/$name"; then
            rm -f -- "$tmp"
            die "Could not update $name safely. Retry after closing Zed."
        fi
    fi
}

zed_reconcile() {
    local action="$1" name base live shared agreed record
    shift
    local paths=() writes=() source_hashes=() destination_hashes=() baselines=() hashes=()
    local backup='' blocked=0 i
    if [[ "$action" == adopt ]]; then
        [[ $# -gt 0 ]] || die 'Specify which Zed files to adopt.'
        paths=("$@")
    else
        zed_paths
    fi
    for name in "${paths[@]+"${paths[@]}"}"; do
        zed_allowed "$name" || die "Unsupported Zed path: $name"
        zed_check_path "$zed_live" "$name"
        zed_check_path "$zed_shared" "$name"
        live="$(zed_hash "$zed_live/$name")"
        shared="$(zed_hash "$zed_shared/$name")"
        record="$zed_state/baseline/$name"
        base=-
        zed_check_path "$zed_state/baseline" "$name"
        if [[ -f "$record" ]]; then
            base="$(cat "$record")"
        fi

        agreed="$shared"
        if [[ "$action" == adopt && "$live" == - ]]; then
            die "No live file to adopt at $name."
        elif [[ "$live" == "$shared" ]]; then
            if [[ "$action" == adopt ]]; then
                zed_review "$name" "$zed_live/$name"
            fi
        elif [[ "$action" == adopt && "$shared" == - ]]; then
            zed_review "$name" "$zed_live/$name"
            writes+=("$name") source_hashes+=("$live") destination_hashes+=("$shared")
            agreed="$live"
        elif [[ "$action" == collect && "$shared" == "$base" ]]; then
            if [[ "$live" != - ]]; then
                zed_review "$name" "$zed_live/$name"
            fi
            writes+=("$name") source_hashes+=("$live") destination_hashes+=("$shared")
            agreed="$live"
        elif [[ ( "$action" == apply || "$action" == provision ) &&
            ( "$live" == "$base" || ( "$action" == provision && ! -f "$record" && "$shared" != - ) ) ]]; then
            writes+=("$name") source_hashes+=("$shared") destination_hashes+=("$live")
        else
            if [[ "$live" == "$base" ]]; then
                printf 'Zed needs apply: %s\n' "$name"
                [[ "$action" != check ]] || continue
            elif [[ "$shared" == "$base" ]]; then
                printf 'Zed needs collect: %s\n' "$name"
            else
                printf 'Zed conflict (live and checkout differ): %s\n' "$name"
            fi
            blocked=1
            continue
        fi

        if [[ "$action" != check && "$action" != status &&
            ( "$base" != "$agreed" || ! -f "$record" ) ]]; then
            baselines+=("$record") hashes+=("$agreed")
        fi
    done
    [[ $blocked == 0 || "$action" == status ]] ||
        die 'Review the Zed changes above. Both copies have been preserved.'

    local source="$zed_shared" destination="$zed_live"
    if [[ "$action" == adopt || "$action" == collect ]]; then
        source="$zed_live" destination="$zed_shared"
    fi
    # Check for conflicts and private content in all files before writing any.
    for i in "${!writes[@]}"; do
        zed_transfer "${writes[i]}" "$source" "$destination" "${source_hashes[i]}" "${destination_hashes[i]}"
        printf 'Zed %s: %s\n' "$action" "${writes[i]}"
    done
    for i in "${!baselines[@]}"; do
        record="${baselines[i]}"
        mkdir -p -- "$(dirname "$record")"
        # The operation lock reserves this temporary path.
        printf '%s\n' "${hashes[i]}" > "$zed_state/lock/baseline"
        mv -f -- "$zed_state/lock/baseline" "$record"
    done
}

zed_link() {
    if ! zed_active; then
        local record
        for record in "$zed_state"/baseline/*.json "$zed_state"/baseline/{snippets,themes}/*.json; do
            [[ ! -f "$record" ]] || rm -- "$record"
        done
        zed_reconcile provision
        printf '%s\n' "$zed_checkout" > "$zed_state/lock/checkout"
        mv -f -- "$zed_state/lock/checkout" "$zed_state/checkout"
    else
        zed_reconcile apply
    fi
}
