#!/usr/bin/env bash
# =============================================================================
# install/docker.sh — Install Docker Engine
# =============================================================================

install_docker() {
    if command_exists docker; then
        success "Docker already installed ($(docker --version))"
        _docker_post_install
        return 0
    fi

    case "$OS_TYPE" in
        linux)
            _install_docker_linux
            ;;
        wsl)
            warn "On WSL, Docker Desktop (Windows) with WSL integration is recommended."
            warn "Installing Docker Engine inside WSL anyway..."
            _install_docker_linux
            ;;
        macos)
            info "Installing Docker Desktop via Homebrew..."
            brew install --cask docker
            success "Docker Desktop installed — open it from Applications to start the daemon"
            return 0
            ;;
        *)
            error "Unsupported OS for Docker: ${OS_TYPE}"
            return 1
            ;;
    esac

    _docker_post_install
    success "Docker installed ($(docker --version))"
}

# ---------------------------------------------------------------------------
# Docker Engine installation for Linux/WSL (official method)
# ---------------------------------------------------------------------------
_install_docker_linux() {
    info "Installing Docker Engine via official repository..."

    local distro
    local codename

    distro="$(awk -F= '/^ID=/{gsub(/"/, "", $2); print $2; exit}' /etc/os-release)"
    case "$distro" in
        ubuntu|debian)
            ;;
        *)
            warn "Unsupported Linux distro for Docker repo: ${distro:-unknown}"
            return 1
            ;;
    esac

    codename="$(awk -F= '
        /^VERSION_CODENAME=/{gsub(/"/, "", $2); print $2; exit}
        /^UBUNTU_CODENAME=/{gsub(/"/, "", $2); print $2; exit}
    ' /etc/os-release)"
    if [ -z "$codename" ]; then
        warn "Could not determine distribution codename for Docker repository"
        return 1
    fi

    # Install prerequisites
    sudo apt-get update -y
    sudo apt-get install -y ca-certificates curl

    # Add Docker's GPG key
    sudo install -m 0755 -d /etc/apt/keyrings
    sudo curl -fsSL "https://download.docker.com/linux/${distro}/gpg" -o /etc/apt/keyrings/docker.asc
    sudo chmod a+r /etc/apt/keyrings/docker.asc

    # Add Docker repository
    echo \
        "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/${distro} \
        ${codename} stable" | \
        sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

    # Install Docker packages
    sudo apt-get update -y
    sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
}

# ---------------------------------------------------------------------------
# Post-install: add user to docker group
# ---------------------------------------------------------------------------
_docker_post_install() {
    if [[ "$OS_TYPE" == "macos" ]]; then
        return 0
    fi

    # Add current user to docker group
    if ! groups "$USER" | grep -q '\bdocker\b'; then
        info "Adding ${USER} to docker group..."
        sudo usermod -aG docker "$USER"
        success "Added to docker group — log out and back in for this to take effect"
    else
        success "User already in docker group"
    fi

    # Fix socket permissions
    if [ -S /var/run/docker.sock ]; then
        sudo chown root:docker /var/run/docker.sock
        sudo chmod 660 /var/run/docker.sock
    fi
}
