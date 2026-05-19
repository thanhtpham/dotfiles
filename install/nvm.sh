#!/usr/bin/env bash
# =============================================================================
# install/nvm.sh — Install NVM and Node.js LTS
# =============================================================================

NVM_VERSION="v0.40.3"

install_nvm() {
    export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"

    if [ -d "$NVM_DIR" ]; then
        success "NVM already installed at ${NVM_DIR}"
    else
        info "Installing NVM ${NVM_VERSION}..."
        curl -o- "https://raw.githubusercontent.com/nvm-sh/nvm/${NVM_VERSION}/install.sh" | bash
        success "NVM installed"
    fi

    # Load NVM into current session
    export NVM_DIR="$HOME/.nvm"
    # shellcheck source=/dev/null
    [ -s "$NVM_DIR/nvm.sh" ] && source "$NVM_DIR/nvm.sh"

    if command_exists nvm; then
        # Install latest LTS if no Node version is installed
        if ! command_exists node; then
            info "Installing Node.js LTS..."
            nvm install --lts
            nvm alias default lts/*
            success "Node.js LTS installed ($(node --version))"
        else
            success "Node.js already installed ($(node --version))"
        fi
    else
        warn "NVM installed but not loaded in current session. Restart terminal to use."
    fi
}
