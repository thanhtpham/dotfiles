# 🛠 Dotfiles

Personal dotfiles and system setup automation for **Linux**, **WSL**, and **macOS**, with **native Windows** support for Zed configuration.

To set up Linux, WSL, or macOS:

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

These three configs are **symlinked**. `git pull` updates them in place, and `make update` reruns the standard setup non-interactively. Zed is opt-in and has its own configuration-only commands.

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
| `zed` | `install/zed.sh` | Shared Zed user configuration (opt-in) |

## Directory Structure

```
dotfiles/
├── bootstrap.sh        # Remote entry point
├── setup.sh            # Main orchestrator
├── bootstrap.ps1       # Clone and set up on Windows
├── setup.ps1           # Windows configuration commands
├── install/            # Modular installers
│   ├── packages.sh
│   ├── zsh.sh
│   ├── docker.sh
│   ├── nvm.sh
│   └── ssh.sh
├── configs/            # Shell config and reviewed Zed files
│   ├── .zshrc
│   ├── .gitconfig
│   └── starship.toml
├── scripts/
│   ├── utils.sh        # Shared helper functions
│   ├── config.sh       # Configuration-only Git workflow
│   └── zed.sh          # Zed file reconciliation
├── Makefile
└── README.md
```

## Local Overrides

For machine-specific settings that shouldn't be tracked by git:

- `~/.zshrc.local` — sourced at the end of `.zshrc`
- `~/.gitconfig.local` — included at the end of `.gitconfig`

## Zed Configuration

Close Zed before linking, collecting, or applying changes. Zed writes to ordinary local files. The script compares them with the checkout and remembers the last agreed version of each file, so an atomic save in Zed is visible to `status` and can be brought into the checkout with `collect`.

| Zed session | User config directory | Setup command |
|---|---|---|
| Windows, including Windows Zed with WSL Remote | `%APPDATA%\Zed` | `./setup.ps1 setup -Only zed` |
| Linux or Linux Zed running inside WSL | `${XDG_CONFIG_HOME:-$HOME/.config}/zed` | `bash setup.sh --only zed` |
| macOS | `~/.config/zed` | `bash scripts/config.sh link` |

Set `DOTFILES_ZED_CONFIG_DIR` to an absolute path for a custom profile. For example, use the `config` subdirectory of the directory passed to Zed's `--user-data-dir`. When using Windows Zed with WSL Remote, keep server-specific settings in the distro's Zed settings. [Zed paths](https://github.com/zed-industries/zed/blob/main/crates/paths/src/paths.rs) · [Remote development](https://zed.dev/docs/remote-development#zed-settings)

### Windows Bootstrap

Install Git for Windows and Zed, then run in PowerShell 5.1 or newer. The PowerShell entry point uses the Bash bundled with Git for Windows.

```powershell
git clone https://github.com/thanhtpham/dotfiles.git "$HOME/.dotfiles"
Set-Location "$HOME/.dotfiles"
.\setup.ps1 setup -Only zed
```

From a downloaded copy of `bootstrap.ps1`, `./bootstrap.ps1 -Only zed` combines clone and setup. Pass `-Repository` to use your own fork. An existing checkout is reused as-is.

### Adopt or Reproduce a Configuration

On the first machine, link Zed and explicitly adopt the existing files you want to share. Choose from `settings.json`, `keymap.json`, `tasks.json`, `debug.json`, and individual JSON files directly under `snippets/` or `themes/`. Put extension IDs in `auto_install_extensions` in the shared settings. Zed installs the extensions. [Zed settings](https://zed.dev/docs/reference/all-settings#auto-install-extensions) · [Snippets](https://zed.dev/docs/snippets) · [Themes](https://zed.dev/docs/themes)

```bash
bash scripts/config.sh adopt settings.json 'snippets/shell script.json'
# PowerShell: .\setup.ps1 adopt -Files 'settings.json','snippets/shell script.json'
git add -- configs/zed/settings.json 'configs/zed/snippets/shell script.json'
git diff --cached
git commit -m "Share Zed configuration"
make push
# PowerShell: .\setup.ps1 push
```

Publish to your fork's configured upstream. On another machine, clone that fork and run the setup command for the platform. First-time linking applies the tracked files and backs up any differing live files. Future runs compare both copies before writing. On Unix, `make zed-link` reapplies checkout changes. Use `make zed-unlink` or `./setup.ps1 unlink` to leave the current files in place and end management.

### Sync

| Make | PowerShell | Effect |
|---|---|---|
| `make status` | `./setup.ps1 status` | Fetch upstream status and report live/checkout differences. Uses cached Git state if offline. |
| `make zed-collect` | `./setup.ps1 collect` | Copy live edits or deletions of managed files to the checkout for review. Works offline. |
| `make pull` | `./setup.ps1 pull` | Fast-forward a clean checkout and apply the shared files. |
| `make push` | `./setup.ps1 push` | Publish committed Zed changes to the configured upstream. |
| `make sync` | `./setup.ps1 sync` | Pull when behind or publish when ahead. |

The Git commands require a clean checkout and stop on uncollected live changes, divergence, or an unavailable upstream. Review `git diff` after collecting, stage specific paths, review `git diff --cached`, and commit before pushing. Push checks every outgoing commit for unrelated paths and common private values. To recover from divergent commits, fetch and rebase onto `@{upstream}`, resolve conflicts and continue, or use `git rebase --abort` to return to the starting point. If live and checkout files both changed, merge their contents by hand, leave the same reviewed result on both sides, then run `link` again to record agreement. A pull can complete in Git and then report a file conflict, such as a newly shared file with the same name as a local file.

### Local Settings and Backups

- Keep portable OS-specific settings in Zed's `linux`, `macos`, and `windows` blocks. On versions with `global_settings.json` support, use that live-only file for machine defaults. User settings take precedence for overlapping keys. Use the OS credential store, environment, or SSH config for secrets, and leave private tasks, snippets or themes outside the managed set. [Platform overrides](https://zed.dev/docs/reference/all-settings#platform-and-release-channel-overrides) · [Settings precedence in Zed](https://github.com/zed-industries/zed/blob/main/crates/settings/src/settings_store.rs)
- The export and push checks are conservative. Review for tokens, MCP credentials, private servers, personal paths, and secrets in commands and comments before committing. As with the existing `*.local` convention, machine state and backups stay outside the checkout in the sibling `zed.dotfiles.local` directory (named `Zed.dotfiles.local` on Windows). Keep runtime files, authentication data, and `*.local.json` snippets and themes local.
- To restore a backup, close Zed, unlink, and copy the desired files from the printed `backup.*` directory back to the Zed config directory. To resume management, link again after reconciling the restored files with the checkout.

## Requirements

- **Linux/WSL**: Ubuntu/Debian-based (uses `apt`)
- **macOS**: Homebrew (auto-installed if missing)
- **Windows**: PowerShell 5.1+ and Git for Windows
- **Unix setup**: `bash`, `curl`, `git`
