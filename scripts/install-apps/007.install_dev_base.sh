#!/bin/bash

SCRIPT_DIR="$(dirname "$(readlink -f "$0")")"
source "${SCRIPT_DIR}/shared_functions.sh"

# base apps
sudo apt update && sudo apt install curl flatpak fzf git stow tree zsh htop -y

# delta - diff app for git
install_delta

# zsh
configure_zsh

#dotfiles
configure_dotfiles

## Starship prompt
install_starship

## Install fonts
install_fonts
