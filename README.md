# 🛠 Dotfiles

Personal dotfiles and system setup automation for **Linux**, **WSL**, and **macOS**.

One command to set up a new machine:

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/thanhtpham/dotfiles/master/bootstrap.sh)"
```

## What Gets Installed

### Zsh Tools

| Tool | Description |
|------|-------------|
| **Zsh** | Default shell |
| **Oh My Zsh** | Zsh framework |
| **zsh-autosuggestions** | Fish-like autosuggestions |
| **zsh-syntax-highlighting** | Syntax highlighting for commands |
| **you-should-use** | Reminds you of existing aliases |
| **Starship** | Cross-shell prompt (Tokyo Night theme) |

### Dev Tools

| Tool | Description |
|------|-------------|
| **Docker** | Container runtime + Compose. On WSL, Docker Desktop with WSL integration is recommended. |
| **NVM** | Node.js version manager |
| **Node.js LTS** | JavaScript runtime (via NVM) |
| **OpenSSH** | SSH server + key generation (Linux/WSL only) |

## What Gets Configured

- `~/.zshrc` — Zsh config with Oh My Zsh, plugins, Starship, NVM
- `~/.gitconfig` — Git defaults, aliases, and sensible settings
- `~/.config/starship.toml` — Starship prompt theme (Tokyo Night)

All configs are **symlinked** — `git pull` automatically updates them, and `make update` reruns setup non-interactively.

## Usage

### Full Setup

```bash
# From remote (new machine)
bash -c "$(curl -fsSL https://raw.githubusercontent.com/thanhtpham/dotfiles/master/bootstrap.sh)"

# From local clone
make install
```

### Interactive Mode

```bash
bash setup.sh
```

Use the arrow keys or `j`/`k` to move, `Space` to toggle a module, and `Enter` to confirm. On WSL, `docker` starts unchecked by default in the interactive picker.

### Selective Install

```bash
# Only install specific modules
bash setup.sh --only zsh nvm

# Skip specific modules
bash setup.sh --skip docker ssh

# List available modules
bash setup.sh --list
```

### Other Commands

```bash
make link       # Only symlink configs (no installs)
make relink     # Alias for make link
make unlink     # Remove config symlinks only if they are symlinks
make update     # Pull latest + re-run setup with --yes
make lint       # Run shellcheck on all scripts
make help       # Show all commands
```

## Available Modules

| Module | Script | Description |
|--------|--------|-------------|
| `packages` | `install/packages.sh` | Core system packages |
| `zsh` | `install/zsh.sh` | Zsh + Oh My Zsh + plugins + Starship |
| `docker` | `install/docker.sh` | Docker Engine + post-install |
| `nvm` | `install/nvm.sh` | NVM + Node.js LTS |
| `ssh` | `install/ssh.sh` | SSH server + key generation |

## Directory Structure

```
dotfiles/
├── bootstrap.sh        # Remote entry point
├── setup.sh            # Main orchestrator
├── install/            # Modular installers
│   ├── packages.sh
│   ├── zsh.sh
│   ├── docker.sh
│   ├── nvm.sh
│   └── ssh.sh
├── configs/            # Config files (symlinked to ~)
│   ├── .zshrc
│   ├── .gitconfig
│   └── starship.toml
├── scripts/
│   └── utils.sh        # Shared helper functions
├── Makefile
└── README.md
```

## Local Overrides

For machine-specific settings that shouldn't be tracked by git:

- `~/.zshrc.local` — sourced at the end of `.zshrc`
- `~/.gitconfig.local` — included at the end of `.gitconfig`

## Requirements

- **Linux/WSL**: Ubuntu/Debian-based (uses `apt`)
- **macOS**: Homebrew (auto-installed if missing)
- `bash`, `curl`, `git`
