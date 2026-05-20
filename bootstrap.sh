#!/usr/bin/env bash
# =============================================================================
# bootstrap.sh — One-line entry point for dotfiles setup
#
# Usage:
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/<user>/dotfiles/master/bootstrap.sh)"
# =============================================================================

set -euo pipefail

DOTFILES_REPO="https://github.com/thanhtpham/dotfiles.git"
DOTFILES_DIR="$HOME/.dotfiles"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

info()    { echo -e "${BLUE}[INFO]${NC}    $*"; }
success() { echo -e "${GREEN}[OK]${NC}      $*"; }
error()   { echo -e "${RED}[ERROR]${NC}   $*"; }

echo -e "\n${BOLD}🚀 Dotfiles Bootstrap${NC}\n"

# ---------------------------------------------------------------------------
# 1. Ensure git is available
# ---------------------------------------------------------------------------
if ! command -v git &>/dev/null; then
    info "Git not found. Installing..."
    if command -v apt &>/dev/null; then
        sudo apt update -y && sudo apt install -y git
    elif command -v brew &>/dev/null; then
        brew install git
    else
        error "Cannot install git — no supported package manager found."
        exit 1
    fi
fi

# ---------------------------------------------------------------------------
# 2. Clone or update the dotfiles repository
# ---------------------------------------------------------------------------
if [ -d "$DOTFILES_DIR" ]; then
    info "Dotfiles directory already exists at ${DOTFILES_DIR}"
    info "Pulling latest changes..."
    git -C "$DOTFILES_DIR" pull --rebase --autostash
else
    info "Cloning dotfiles into ${DOTFILES_DIR}..."
    git clone "$DOTFILES_REPO" "$DOTFILES_DIR"
fi

# ---------------------------------------------------------------------------
# 3. Run the setup script
# ---------------------------------------------------------------------------
success "Dotfiles cloned. Starting setup..."
cd "$DOTFILES_DIR"
bash setup.sh "$@"
