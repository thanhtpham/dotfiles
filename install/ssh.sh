#!/usr/bin/env bash
# =============================================================================
# install/ssh.sh — Install and configure SSH server
# =============================================================================

install_ssh() {
    case "$OS_TYPE" in
        linux|wsl)
            if command_exists sshd; then
                success "OpenSSH server already installed"
            else
                info "Installing OpenSSH server..."
                sudo apt install -y openssh-server
                success "OpenSSH server installed"
            fi

            # Enable and start SSH service
            if command_exists systemctl; then
                sudo systemctl enable ssh 2>/dev/null || true
                sudo systemctl start ssh 2>/dev/null || true
                success "SSH service enabled and started"
            fi
            ;;
        macos)
            success "SSH is built-in on macOS — no installation needed"
            ;;
        *)
            warn "Unsupported OS for SSH setup: ${OS_TYPE}"
            ;;
    esac

    # Generate SSH key if none exists
    if [ ! -f "$HOME/.ssh/id_ed25519" ]; then
        info "No SSH key found. Generating ed25519 key..."
        mkdir -p "$HOME/.ssh"
        chmod 700 "$HOME/.ssh"
        ssh-keygen -t ed25519 -f "$HOME/.ssh/id_ed25519" -N "" -q
        success "SSH key generated at ~/.ssh/id_ed25519"
        info "Public key:"
        cat "$HOME/.ssh/id_ed25519.pub"
    else
        success "SSH key already exists"
    fi
}
