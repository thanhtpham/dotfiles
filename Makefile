.PHONY: install install-all update link relink unlink lint help zed-link zed-unlink zed-collect status pull push sync test-config

DOTFILES_DIR := $(shell pwd)

## install : Interactive dotfiles setup (select modules)
install:
	@bash setup.sh

## install-all : Install standard modules without prompts
install-all:
	@bash setup.sh --yes

## update : Pull latest changes and re-run setup non-interactively
update:
	@git pull --rebase --autostash
	@bash setup.sh --yes

## link : Only symlink config files (no installs)
link:
	@bash -c '\
		source scripts/utils.sh && \
		create_symlink "$(DOTFILES_DIR)/configs/.zshrc" "$$HOME/.zshrc" && \
		create_symlink "$(DOTFILES_DIR)/configs/.gitconfig" "$$HOME/.gitconfig" && \
		mkdir -p "$$HOME/.config" && \
		create_symlink "$(DOTFILES_DIR)/configs/starship.toml" "$$HOME/.config/starship.toml" && \
		success "All configs linked!"'

## relink : Alias for link
relink: link

## unlink : Remove config symlinks
unlink:
	@bash -c '\
		for path in "$$HOME/.zshrc" "$$HOME/.gitconfig" "$$HOME/.config/starship.toml"; do \
			if [ -L "$$path" ]; then \
				rm -f "$$path" && echo "Removed $$path"; \
			else \
				echo "Skipping $$path (not a symlink)"; \
			fi; \
		done; \
		echo "Done. Symlinks removed."'

## zed-link : Set up Zed or apply reviewed checkout changes
zed-link:
	@bash scripts/config.sh link

## zed-unlink : Stop managing Zed and leave the current files in place
zed-unlink:
	@bash scripts/config.sh unlink

## zed-collect : Copy local Zed edits to the checkout for review
zed-collect:
	@bash scripts/config.sh collect

## status : Show Zed changes and local/upstream Git status
## pull : Fast-forward from upstream and apply shared Zed configuration
## push : Publish reviewed, committed Zed changes
## sync : Apply a fast-forward or publish committed Zed changes
status pull push sync:
	@bash scripts/config.sh $@

## test-config : Test Zed sync in disposable Git checkouts
test-config:
	@bash tests/config-sync.sh

## lint : Run shellcheck on all scripts
lint:
	@shellcheck bootstrap.sh setup.sh install/*.sh scripts/*.sh tests/*.sh

## help : Show available commands
help:
	@echo ""
	@echo "Available commands:"
	@echo ""
	@grep -E '^## ' Makefile | sed 's/## /  /'
	@echo ""
