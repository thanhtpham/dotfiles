#!/usr/bin/env bash
# =============================================================================
# setup.sh — Main orchestrator for dotfiles installation
#
# Usage:
#   bash setup.sh              # Interactive mode — select modules with TUI
#   bash setup.sh --yes        # Install everything without prompts
#   bash setup.sh --skip docker ssh   # Skip docker and ssh
#   bash setup.sh --only zsh nvm      # Only install zsh and nvm
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/scripts/utils.sh"
source "${SCRIPT_DIR}/install/packages.sh"
source "${SCRIPT_DIR}/install/zsh.sh"
source "${SCRIPT_DIR}/install/docker.sh"
source "${SCRIPT_DIR}/install/nvm.sh"
source "${SCRIPT_DIR}/install/ssh.sh"
source "${SCRIPT_DIR}/install/zed.sh"

# -----------------------------------------------------------------------------
# Available modules (name:description)
# -----------------------------------------------------------------------------
ALL_MODULES=(packages zsh docker nvm ssh)
AVAILABLE_MODULES=("${ALL_MODULES[@]}" zed)

declare -A MODULE_DESC=(
    [packages]="Core packages (curl, wget, git, build-essential)"
    [zsh]="Zsh, Oh My Zsh, plugins & Starship prompt"
    [docker]="Docker Engine & Docker Compose"
    [nvm]="NVM & Node.js LTS"
    [ssh]="OpenSSH server & SSH key generation"
    [zed]="Zed user configuration (opt-in)"
)

is_valid_module() {
    local module="$1"

    for known_module in "${AVAILABLE_MODULES[@]}"; do
        if [[ "$known_module" == "$module" ]]; then
            return 0
        fi
    done

    return 1
}

list_modules() {
    echo "Available modules:"
    for module in "${AVAILABLE_MODULES[@]}"; do
        echo "  - ${module}: ${MODULE_DESC[$module]}"
    done
}

validate_module_list() {
    local label="$1"
    shift

    local module
    for module in "$@"; do
        if ! is_valid_module "$module"; then
            error "Unknown module in ${label}: ${module}"
            list_modules
            exit 1
        fi
    done
}

# -----------------------------------------------------------------------------
# Interactive module selector (TUI)
# -----------------------------------------------------------------------------
interactive_select() {
    local default_docker_selected="${1:-1}"

    # Zed is opt-in.
    declare -A selected
    for mod in "${AVAILABLE_MODULES[@]}"; do
        selected[$mod]=1
    done
    selected[zed]=0

    if [[ "$default_docker_selected" -eq 0 ]]; then
        selected[docker]=0
    fi

    local cursor=0
    local total=${#AVAILABLE_MODULES[@]}

    # Hide cursor
    tput civis 2>/dev/null || true

    # Restore cursor on exit
    trap 'tput cnorm 2>/dev/null || true' RETURN

    while true; do
        # Clear and draw menu
        # Move cursor up to redraw (first iteration has nothing to clear)
        if [[ ${_drawn:-0} -eq 1 ]]; then
            # Move up: total lines + 2 (header + blank line)
            tput cuu $((total + 3)) 2>/dev/null || printf '\033[%dA' $((total + 3))
        fi
        _drawn=1

        echo -e "${BOLD}${CYAN}  Select modules to install:${NC}"
        echo -e "  \033[2m(↑/↓ navigate, SPACE toggle, ENTER confirm, A select all, N deselect all)${NC}"
        echo ""

        for i in "${!AVAILABLE_MODULES[@]}"; do
            local mod="${AVAILABLE_MODULES[$i]}"
            local checkbox
            local desc="${MODULE_DESC[$mod]}"

            if [[ "${selected[$mod]}" -eq 1 ]]; then
                checkbox="${GREEN}◉${NC}"
            else
                checkbox="${RED}○${NC}"
            fi

            if [[ $i -eq $cursor ]]; then
                echo -e "  ${BOLD}${PURPLE}▸${NC} ${checkbox}  ${BOLD}${mod}${NC}  ${BLUE}— ${desc}${NC}"
            else
                echo -e "    ${checkbox}  ${mod}  ${BLUE}— ${desc}${NC}"
            fi
        done

        # Read a single keypress
        local key
        IFS= read -rsn1 key

        case "$key" in
            # Arrow key sequences: ESC [ A/B
            $'\x1b')
                read -rsn2 -t 0.1 key2 || true
                case "$key2" in
                    '[A'|'OA') # Up
                        ((cursor > 0)) && cursor=$((cursor - 1))
                        ;;
                    '[B'|'OB') # Down
                        ((cursor < total - 1)) && cursor=$((cursor + 1))
                        ;;
                esac
                ;;
            ' ') # Space — toggle selection
                local mod="${AVAILABLE_MODULES[$cursor]}"
                if [[ "${selected[$mod]}" -eq 1 ]]; then
                    selected[$mod]=0
                else
                    selected[$mod]=1
                fi
                ;;
            'a'|'A') # Select all
                for mod in "${AVAILABLE_MODULES[@]}"; do
                    selected[$mod]=1
                done
                ;;
            'n'|'N') # Deselect all
                for mod in "${AVAILABLE_MODULES[@]}"; do
                    selected[$mod]=0
                done
                ;;
            'j') # vim-style down
                ((cursor < total - 1)) && cursor=$((cursor + 1))
                ;;
            'k') # vim-style up
                ((cursor > 0)) && cursor=$((cursor - 1))
                ;;
            '') # Enter — confirm
                break
                ;;
        esac
    done

    # Build SELECTED_MODULES from selection
    SELECTED_MODULES=()
    for mod in "${AVAILABLE_MODULES[@]}"; do
        if [[ "${selected[$mod]}" -eq 1 ]]; then
            SELECTED_MODULES+=("$mod")
        fi
    done

    echo ""
    if [[ ${#SELECTED_MODULES[@]} -eq 0 ]]; then
        warn "No modules selected."
    else
        info "Selected modules: ${BOLD}${SELECTED_MODULES[*]}${NC}"
    fi
}

# -----------------------------------------------------------------------------
# Parse arguments
# -----------------------------------------------------------------------------
SELECTED_MODULES=()
SKIP_LIST=()
MODE="interactive"
SHOW_LIST=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --yes|-y)
            MODE="all"
            shift
            ;;
        --skip)
            MODE="skip"
            shift
            while [[ $# -gt 0 && ! "$1" =~ ^-- ]]; do
                SKIP_LIST+=("$1")
                shift
            done
            ;;
        --only)
            MODE="only"
            shift
            while [[ $# -gt 0 && ! "$1" =~ ^-- ]]; do
                SELECTED_MODULES+=("$1")
                shift
            done
            ;;
        --list)
            SHOW_LIST=1
            shift
            ;;
        --help|-h)
            echo "Usage: bash setup.sh [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  (no args)              Interactive mode — select modules with TUI"
            echo "  --yes, -y              Install standard modules without prompts"
            echo "  --skip <modules...>    Skip specific modules"
            echo "  --only <modules...>    Only run specific modules"
            echo "  --list                 Show available modules"
            echo "  --help, -h             Show this help message"
            echo ""
            list_modules
            exit 0
            ;;
        *)
            error "Unknown option: $1"
            exit 1
            ;;
    esac
done

# =============================================================================
# Main
# =============================================================================
echo -e "\n${BOLD}${PURPLE}╔══════════════════════════════════════╗${NC}"
echo -e "${BOLD}${PURPLE}║       🛠  Dotfiles Setup              ║${NC}"
echo -e "${BOLD}${PURPLE}╚══════════════════════════════════════╝${NC}\n"

detect_os

if [[ "$SHOW_LIST" -eq 1 ]]; then
    list_modules
    exit 0
fi

validate_module_list "--only" "${SELECTED_MODULES[@]}"
validate_module_list "--skip" "${SKIP_LIST[@]}"

# Build final module list based on mode
case "$MODE" in
    interactive)
        if [[ "$OS_TYPE" == "wsl" ]]; then
            interactive_select 0
        else
            interactive_select
        fi
        ;;
    all)
        SELECTED_MODULES=("${ALL_MODULES[@]}")
        ;;
    skip)
        SELECTED_MODULES=()
        for mod in "${ALL_MODULES[@]}"; do
            local_skip=0
            for s in "${SKIP_LIST[@]}"; do
                [[ "$s" == "$mod" ]] && local_skip=1 && break
            done
            [[ $local_skip -eq 0 ]] && SELECTED_MODULES+=("$mod")
        done
        ;;
    only)
        if [[ ${#SELECTED_MODULES[@]} -eq 0 ]]; then
            error "--only requires at least one module"
            list_modules
            exit 1
        fi
        # SELECTED_MODULES is already set from --only parsing
        ;;
esac

should_run() {
    local module="$1"
    for m in "${SELECTED_MODULES[@]}"; do
        [[ "$m" == "$module" ]] && return 0
    done
    return 1
}

# A configuration-only setup leaves shell, identity and packages alone.
if [[ ${#SELECTED_MODULES[@]} -eq 1 && "${SELECTED_MODULES[0]}" == zed ]]; then
    install_zed
    exit 0
fi

# Run modules
for module in "${AVAILABLE_MODULES[@]}"; do
    if should_run "$module"; then
        step "Installing: ${module}"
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
        prompt "Enter your Git name:"
        read -r git_name
        git config --global user.name "$git_name"
    fi

    if [ -z "$current_email" ]; then
        prompt "Enter your Git email:"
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
        case "$OS_TYPE" in
            macos)
                chsh -s "$ZSH_PATH" || warn "Could not change default shell. Run manually: chsh -s ${ZSH_PATH}"
                ;;
            *)
                # Ensure zsh is in /etc/shells
                if ! grep -qF "$ZSH_PATH" /etc/shells 2>/dev/null; then
                    echo "$ZSH_PATH" | sudo tee -a /etc/shells >/dev/null
                fi
                chsh -s "$ZSH_PATH" || warn "Could not change default shell. Run manually: chsh -s ${ZSH_PATH}"
                ;;
        esac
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
echo -e "${BOLD}${GREEN}║       ✅ Setup Complete!             ║${NC}"
echo -e "${BOLD}${GREEN}╚══════════════════════════════════════╝${NC}"
echo ""
info "Dotfiles location: ${BOLD}${DOTFILES_DIR}${NC}"

restart_terminal
