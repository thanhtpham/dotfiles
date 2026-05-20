.PHONY: install install-all update link unlink lint help

DOTFILES_DIR := $(shell pwd)

## install : Interactive dotfiles setup (select modules)
install:
	@bash setup.sh

## install-all : Install everything without prompts
install-all:
	@bash setup.sh --yes

## update : Pull latest changes and re-link configs
update:
	@git pull --rebase --autostash
	@bash setup.sh

## link : Only symlink config files (no installs)
link:
	@bash -c '\
		source scripts/utils.sh && \
		create_symlink "$(DOTFILES_DIR)/configs/.zshrc" "$$HOME/.zshrc" && \
		create_symlink "$(DOTFILES_DIR)/configs/.gitconfig" "$$HOME/.gitconfig" && \
		mkdir -p "$$HOME/.config" && \
		create_symlink "$(DOTFILES_DIR)/configs/starship.toml" "$$HOME/.config/starship.toml" && \
		success "All configs linked!"'

## unlink : Remove config symlinks
unlink:
	@rm -f "$(HOME)/.zshrc" && echo "Removed ~/.zshrc"
	@rm -f "$(HOME)/.gitconfig" && echo "Removed ~/.gitconfig"
	@rm -f "$(HOME)/.config/starship.toml" && echo "Removed ~/.config/starship.toml"
	@echo "Done. Symlinks removed."

## lint : Run shellcheck on all scripts
lint:
	@shellcheck bootstrap.sh setup.sh install/*.sh scripts/*.sh

## help : Show available commands
help:
	@echo ""
	@echo "Available commands:"
	@echo ""
	@grep -E '^## ' Makefile | sed 's/## /  /'
	@echo ""
