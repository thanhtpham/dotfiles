#!/usr/bin/env bash
# =============================================================================
# install/packages.sh — Install core system packages
# =============================================================================

install_packages() {
    info "Updating package manager..."
    pkg_update

    local common_packages=(curl wget git unzip)

    case "$OS_TYPE" in
        linux|wsl)
            info "Installing packages via apt..."
            pkg_install "${common_packages[@]}" zsh net-tools build-essential
            ;;
        macos)
            # Ensure Homebrew is installed
            if ! command_exists brew; then
                info "Installing Homebrew..."
                /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

                # Add Homebrew to PATH for Apple Silicon
                if [ -f "/opt/homebrew/bin/brew" ]; then
                    eval "$(/opt/homebrew/bin/brew shellenv)"
                fi
            else
                success "Homebrew already installed"
            fi

            info "Installing packages via brew..."
            pkg_install "${common_packages[@]}" zsh
            ;;
        *)
            error "Unsupported OS: ${OS_TYPE}"
            return 1
            ;;
    esac

    success "Core packages installed"
}
