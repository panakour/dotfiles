.PHONY: default
default: switch

OS := $(shell uname -s)

.PHONY: switch
switch:
ifeq ($(OS),Darwin)
	sudo darwin-rebuild switch --flake .#panamac
	# nix run nix-darwin -- switch --flake .#panamac
else
	sudo nixos-rebuild switch --flake .#pananix
endif

.PHONY: update
update: update-nix update-mise

.PHONY: update-nix
update-nix:
	nix flake update

.PHONY: update-mise
update-mise:
	mise self-update --yes
	mise upgrade
