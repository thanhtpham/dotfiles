#!/usr/bin/env bash
# =============================================================================
# install/zsh.sh — Install Zsh, Oh My Zsh, plugins, and Starship
# =============================================================================

install_zsh() {
    # -------------------------------------------------------------------------
    # Oh My Zsh
    # -------------------------------------------------------------------------
    if [ ! -d "$HOME/.oh-my-zsh" ]; then
        info "Installing Oh My Zsh..."
        sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
        success "Oh My Zsh installed"
    else
        success "Oh My Zsh already installed"
    fi

    # -------------------------------------------------------------------------
    # Plugins
    # -------------------------------------------------------------------------
    local ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"

    local -A plugins=(
        [zsh-autosuggestions]="https://github.com/zsh-users/zsh-autosuggestions"
        [zsh-syntax-highlighting]="https://github.com/zsh-users/zsh-syntax-highlighting.git"
        [you-should-use]="https://github.com/MichaelAquilina/zsh-you-should-use.git"
    )

    for plugin in "${!plugins[@]}"; do
        local plugin_dir="${ZSH_CUSTOM}/plugins/${plugin}"
        if [ ! -d "$plugin_dir" ]; then
            info "Installing plugin: ${plugin}..."
            git clone "${plugins[$plugin]}" "$plugin_dir"
            success "Plugin ${plugin} installed"
        else
            success "Plugin ${plugin} already installed"
        fi
    done

    # -------------------------------------------------------------------------
    # Starship prompt
    # -------------------------------------------------------------------------
    if ! command_exists starship; then
        info "Installing Starship prompt..."
        curl -sS https://starship.rs/install.sh | sh -s -- -y
        success "Starship installed"
    else
        success "Starship already installed"
    fi
}
