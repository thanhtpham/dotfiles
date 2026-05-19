#!/usr/bin/env bash
# =============================================================================
# setup.sh — Main orchestrator for dotfiles installation
#
# Usage:
#   bash setup.sh              # Install everything
#   bash setup.sh --skip docker ssh   # Skip docker and ssh
#   bash setup.sh --only zsh nvm      # Only install zsh and nvm
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/scripts/utils.sh"

# -----------------------------------------------------------------------------
# Available modules
# -----------------------------------------------------------------------------
ALL_MODULES=(packages zsh docker nvm ssh)

# -----------------------------------------------------------------------------
# Parse arguments
# -----------------------------------------------------------------------------
MODULES=()
MODE="all"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --skip)
            MODE="skip"
            shift
            while [[ $# -gt 0 && ! "$1" =~ ^-- ]]; do
                MODULES+=("$1")
                shift
            done
            ;;
        --only)
            MODE="only"
            shift
            while [[ $# -gt 0 && ! "$1" =~ ^-- ]]; do
                MODULES+=("$1")
                shift
            done
            ;;
        --help|-h)
            echo "Usage: bash setup.sh [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  --skip <modules...>   Skip specific modules"
            echo "  --only <modules...>   Only run specific modules"
            echo "  --help, -h            Show this help message"
            echo ""
            echo "Available modules: ${ALL_MODULES[*]}"
            exit 0
            ;;
        *)
            error "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Build the final module list
should_run() {
    local module="$1"
    case "$MODE" in
        all)  return 0 ;;
        skip) 
            for m in "${MODULES[@]}"; do
                [[ "$m" == "$module" ]] && return 1
            done
            return 0
            ;;
        only)
            for m in "${MODULES[@]}"; do
                [[ "$m" == "$module" ]] && return 0
            done
            return 1
            ;;
    esac
}

# =============================================================================
# Main
# =============================================================================
echo -e "\n${BOLD}${PURPLE}╔══════════════════════════════════════╗${NC}"
echo -e "${BOLD}${PURPLE}║       🛠  Dotfiles Setup             ║${NC}"
echo -e "${BOLD}${PURPLE}╚══════════════════════════════════════╝${NC}\n"

detect_os

# Run modules
for module in "${ALL_MODULES[@]}"; do
    if should_run "$module"; then
        step "Installing: ${module}"
        source "${SCRIPT_DIR}/install/${module}.sh"
        install_"${module}"
    else
        info "Skipping: ${module}"
    fi
done

# ---------------------------------------------------------------------------
# Symlink config files
# ---------------------------------------------------------------------------
step "Linking config files"

create_symlink "${DOTFILES_DIR}/configs/.zshrc" "$HOME/.zshrc"
create_symlink "${DOTFILES_DIR}/configs/.gitconfig" "$HOME/.gitconfig"

# Starship config
mkdir -p "$HOME/.config"
create_symlink "${DOTFILES_DIR}/configs/starship.toml" "$HOME/.config/starship.toml"

# ---------------------------------------------------------------------------
# Git identity setup
# ---------------------------------------------------------------------------
step "Configuring Git identity"

current_name="$(git config --global user.name 2>/dev/null || true)"
current_email="$(git config --global user.email 2>/dev/null || true)"

if [ -z "$current_name" ] || [ -z "$current_email" ]; then
    info "Git identity not configured yet."

    if [ -z "$current_name" ]; then
        printf "${CYAN}  Enter your Git name: ${NC}"
        read -r git_name
        git config --global user.name "$git_name"
    fi

    if [ -z "$current_email" ]; then
        printf "${CYAN}  Enter your Git email: ${NC}"
        read -r git_email
        git config --global user.email "$git_email"
    fi

    success "Git identity configured: $(git config --global user.name) <$(git config --global user.email)>"
else
    success "Git identity already set: ${current_name} <${current_email}>"
fi

# ---------------------------------------------------------------------------
# Set Zsh as default shell
# ---------------------------------------------------------------------------
step "Setting Zsh as default shell"

ZSH_PATH="$(command -v zsh || true)"
if [ -n "$ZSH_PATH" ]; then
    if [ "$SHELL" != "$ZSH_PATH" ]; then
        # Ensure zsh is in /etc/shells
        if ! grep -qF "$ZSH_PATH" /etc/shells 2>/dev/null; then
            echo "$ZSH_PATH" | sudo tee -a /etc/shells >/dev/null
        fi
        chsh -s "$ZSH_PATH" || warn "Could not change default shell. Run manually: chsh -s ${ZSH_PATH}"
        success "Default shell changed to Zsh"
    else
        success "Zsh is already the default shell"
    fi
else
    warn "Zsh not found — skipping default shell change"
fi

# ---------------------------------------------------------------------------
# Done!
# ---------------------------------------------------------------------------
echo ""
echo -e "${BOLD}${GREEN}╔══════════════════════════════════════╗${NC}"
echo -e "${BOLD}${GREEN}║       ✅ Setup Complete!              ║${NC}"
echo -e "${BOLD}${GREEN}╚══════════════════════════════════════╝${NC}"
echo ""
info "Restart your terminal or run: ${BOLD}exec zsh${NC}"
info "Dotfiles location: ${BOLD}${DOTFILES_DIR}${NC}"

