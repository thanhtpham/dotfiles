#!/usr/bin/env bash
# =============================================================================
# utils.sh — Shared helper functions for dotfiles setup
# =============================================================================

set -euo pipefail

# -----------------------------------------------------------------------------
# Colors & Logging
# -----------------------------------------------------------------------------
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[0;33m'
readonly BLUE='\033[0;34m'
readonly PURPLE='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly BOLD='\033[1m'
readonly NC='\033[0m' # No Color

info()    { echo -e "${BLUE}[INFO]${NC}    $*"; }
success() { echo -e "${GREEN}[OK]${NC}      $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC}    $*"; }
error()   { echo -e "${RED}[ERROR]${NC}   $*"; }
step()    { echo -e "\n${PURPLE}${BOLD}▶ $*${NC}"; }
prompt()  { printf '%b%s%b ' "${CYAN}" "$*" "${NC}"; }

# -----------------------------------------------------------------------------
# OS Detection
# -----------------------------------------------------------------------------
detect_os() {
    local os
    os="$(uname -s)"
    case "${os}" in
        Darwin*)
            OS_TYPE="macos"
            ;;
        Linux*)
            if grep -qEi "(microsoft|wsl)" /proc/version 2>/dev/null; then
                OS_TYPE="wsl"
            else
                OS_TYPE="linux"
            fi
            ;;
        *)
            OS_TYPE="unknown"
            ;;
    esac
    export OS_TYPE
    info "Detected OS: ${BOLD}${OS_TYPE}${NC}"
}

# -----------------------------------------------------------------------------
# Guard Functions
# -----------------------------------------------------------------------------
command_exists() {
    command -v "$1" &>/dev/null
}

is_apt() {
    command_exists apt
}

is_brew() {
    command_exists brew
}

# -----------------------------------------------------------------------------
# Package Manager Abstraction
# -----------------------------------------------------------------------------
pkg_update() {
    if is_apt; then
        sudo apt update -y
    elif is_brew; then
        brew update
    fi
}

pkg_install() {
    local packages=("$@")
    if is_apt; then
        sudo apt install -y "${packages[@]}"
    elif is_brew; then
        brew install "${packages[@]}"
    else
        error "No supported package manager found (apt or brew)"
        return 1
    fi
}

# -----------------------------------------------------------------------------
# Symlink Helper
# -----------------------------------------------------------------------------
create_symlink() {
    local src="$1"
    local dest="$2"

    if [ -L "$dest" ]; then
        # Already a symlink — update it
        rm -f "$dest"
    elif [ -e "$dest" ]; then
        # Existing file or directory — back it up first
        local backup
        backup="${dest}.backup.$(date +%Y%m%d%H%M%S)"
        warn "Backing up existing ${dest} → ${backup}"
        mv "$dest" "$backup"
    fi

    ln -sf "$src" "$dest"
    success "Linked ${src} → ${dest}"
}

# -----------------------------------------------------------------------------
# Dotfiles Directory
# -----------------------------------------------------------------------------
get_dotfiles_dir() {
    # Resolve the directory where this script lives
    local script_dir
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    # Go up one level from scripts/ to get the dotfiles root
    cd "${script_dir}/.." && pwd
}

DOTFILES_DIR="$(get_dotfiles_dir)"
export DOTFILES_DIR


# -----------------------------------------------------------------------------
# Terminal Functions
# -----------------------------------------------------------------------------
restart_terminal() {
    prompt "Restart your terminal now? [Y/n]"
    read -r restart_shell

    case "${restart_shell:-Y}" in
        [Nn]*)
            info "You can restart later with: ${BOLD}exec zsh${NC}"
            return 0
            ;;
        *)
            info "Restarting your shell now..."
            exec zsh
            ;;
    esac
}
