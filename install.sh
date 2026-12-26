#!/usr/bin/env bash

set -Eeuo pipefail

# ============================================================
# Paths
# ============================================================

# The repo can live in any directory.
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
CONFIG_DIR="$HOME/.config"
PACKAGES_DIR="$REPO_DIR/packages"
SYSTEM_DIR="$REPO_DIR/system"

PACMAN_LIST="$PACKAGES_DIR/pacman.txt"
AUR_LIST="$PACKAGES_DIR/aur.txt"
SYSTEM_LIST="$PACKAGES_DIR/system.txt"

ZSH_CUSTOM="$HOME/.oh-my-zsh/custom"
NVM_DIR="$HOME/.nvm"

# ============================================================
# Helpers
# ============================================================

info() {
    printf '\n\033[1;34m[INFO]\033[0m %s\n' "$1"
}

success() {
    printf '\033[1;32m[ OK ]\033[0m %s\n' "$1"
}

warn() {
    printf '\033[1;33m[WARN]\033[0m %s\n' "$1"
}

error() {
    printf '\033[1;31m[ERROR]\033[0m %s\n' "$1" >&2
}

require_command() {
    command -v "$1" >/dev/null 2>&1 || {
        error "Missing required command: $1"
        exit 1
    }
}

# ============================================================
# Package lists
# ============================================================

read_package_list() {
    local file="$1"

    [[ -f "$file" ]] || {
        error "File not found: $file"
        exit 1
    }

    grep -Ev '^[[:space:]]*(#|$)' "$file" || true
}

# ============================================================
# Backup and symlinks
# ============================================================

backup_path() {
    local target="$1"

    if [[ -e "$target" || -L "$target" ]]; then
        local backup="${target}.backup.$(date +%Y%m%d-%H%M%S)"

        mv "$target" "$backup"
        warn "Backup created: $backup"
    fi
}

create_symlink() {
    local source="$1"
    local target="$2"

    if [[ -L "$target" ]] &&
       [[ "$(readlink -f "$target")" == "$(readlink -f "$source")" ]]; then
        success "Symlink already exists: $target"
        return
    fi

    backup_path "$target"

    ln -s "$source" "$target"
    success "Symlink created: $target"
}

# ============================================================
# Package installation
# ============================================================

install_pacman_packages() {
    info "Installing pacman packages..."

    local packages
    mapfile -t packages < <(read_package_list "$PACMAN_LIST")

    if ((${#packages[@]} == 0)); then
        warn "The pacman package list is empty."
        return
    fi

    sudo pacman -Syu --needed "${packages[@]}"

    success "Pacman packages installed."
}

install_yay() {
    if command -v yay >/dev/null 2>&1; then
        success "yay is already installed."
        return
    fi

    info "Installing yay..."

    sudo pacman -S --needed git base-devel

    local build_dir
    build_dir="$(mktemp -d)"

    git clone https://aur.archlinux.org/yay.git "$build_dir/yay"

    (
        cd "$build_dir/yay"
        makepkg -si --noconfirm
    )

    rm -rf "$build_dir"

    success "yay installed."
}

install_aur_packages() {
    info "Installing AUR packages..."

    local packages
    mapfile -t packages < <(read_package_list "$AUR_LIST")

    if ((${#packages[@]} == 0)); then
        warn "The AUR package list is empty."
        return
    fi

    yay -S --needed "${packages[@]}"

    success "AUR packages installed."
}

install_packages() {
    install_pacman_packages
    install_yay
    install_aur_packages
}

# ============================================================
# System packages
# ============================================================

install_system_packages() {
    info "Installing system packages..."

    local packages
    mapfile -t packages < <(read_package_list "$SYSTEM_LIST")

    if ((${#packages[@]} == 0)); then
        warn "The system package list is empty."
        return
    fi

    sudo pacman -S --needed "${packages[@]}"

    success "System packages installed."
}

# ============================================================
# System configuration
# ============================================================

backup_system_path() {
    local target="$1"

    if sudo test -e "$target" || sudo test -L "$target"; then
        local backup="${target}.backup.$(date +%Y%m%d-%H%M%S)"

        sudo mv "$target" "$backup"
        warn "Backup created: $backup"
    fi
}

install_system_file() {
    local source="$1"
    local target="$2"

    backup_system_path "$target"

    sudo install -D -m 644 "$source" "$target"

    success "Copied: $source -> $target"
}

install_system_config() {
    info "Installing system configuration..."

    # Check all source files before making any changes.
    local files=(
        "$SYSTEM_DIR/etc_greetd_config.toml"
        "$SYSTEM_DIR/etc_greetd_kanagawa-dragon.colors"
        "$SYSTEM_DIR/etc_systemd_system_greetd_service_d_override.conf"
    )

    for file in "${files[@]}"; do
        if [[ ! -f "$file" ]]; then
            error "File not found: $file"
            return 1
        fi
    done

    install_system_file \
        "$SYSTEM_DIR/etc_greetd_config.toml" \
        "/etc/greetd/config.toml"

    install_system_file \
        "$SYSTEM_DIR/etc_greetd_kanagawa-dragon.colors" \
        "/etc/greetd/kanagawa-dragon.colors"

    install_system_file \
        "$SYSTEM_DIR/etc_systemd_system_greetd_service_d_override.conf" \
        "/etc/systemd/system/greetd.service.d/override.conf"

    info "Reloading systemd configuration..."

    sudo systemctl daemon-reload

    success "System configuration installed."
}

install_system() {
    install_system_packages
    install_system_config

    info "Checking available commands..."

    if command -v tuigreet >/dev/null 2>&1; then
        success "tuigreet: $(command -v tuigreet)"
    else
        warn "tuigreet command not found."
    fi

    if command -v setvtrgb >/dev/null 2>&1; then
        success "setvtrgb: $(command -v setvtrgb)"
    else
        warn "setvtrgb command not found."
    fi

    if getent passwd greeter >/dev/null 2>&1; then
        success "The greeter user exists."
    else
        warn "The greeter user was not found."
    fi

    enable_network_manager

    warn "greetd has NOT been enabled. After checking, run: ./install.sh --enable-greetd"
}

enable_network_manager() {
    if systemctl is-enabled --quiet systemd-networkd 2>/dev/null ||
       systemctl is-enabled --quiet dhcpcd 2>/dev/null; then
        warn "Another network manager is enabled, so NetworkManager was not enabled."
        warn "Disable it and run: sudo systemctl enable --now NetworkManager"
        return
    fi

    sudo systemctl enable NetworkManager
    success "NetworkManager enabled (starting from the next boot)."
}

enable_greetd() {
    command -v tuigreet >/dev/null 2>&1 && [[ -f /etc/greetd/config.toml ]] || {
        error "Run this first: ./install.sh --system"
        exit 1
    }

    sudo systemctl enable greetd
    success "greetd enabled. It will start after a reboot."
}

# ============================================================
# GRUB theme
# ============================================================

install_grub_theme() {
    # sudo: the ESP mounted at /boot is often readable by root only.
    local grub_cfg="" candidate
    for candidate in /boot/grub/grub.cfg /efi/grub/grub.cfg /boot/efi/grub/grub.cfg; do
        if sudo test -f "$candidate"; then
            grub_cfg="$candidate"
            break
        fi
    done

    if [[ ! -f /etc/default/grub || -z "$grub_cfg" ]]; then
        warn "GRUB configuration not found, skipping the theme."
        return
    fi

    info "Installing the GRUB theme..."

    local theme_dir="/usr/share/grub/themes/tartarus"

    sudo mkdir -p "$theme_dir"
    sudo cp -r "$REPO_DIR/grub-theme/tartarus/." "$theme_dir/"

    sudo cp /etc/default/grub "/etc/default/grub.backup.$(date +%Y%m%d-%H%M%S)"

    if grep -Eq '^#?GRUB_THEME=' /etc/default/grub; then
        sudo sed -i -E "s|^#?GRUB_THEME=.*|GRUB_THEME=\"$theme_dir/theme.txt\"|" /etc/default/grub
    else
        printf 'GRUB_THEME="%s/theme.txt"\n' "$theme_dir" | sudo tee -a /etc/default/grub >/dev/null
    fi

    sudo grub-mkconfig -o "$grub_cfg"

    success "GRUB theme installed."
}

# ============================================================
# Oh My Zsh
# ============================================================

install_oh_my_zsh() {
    if [[ -d "$HOME/.oh-my-zsh" ]]; then
        success "Oh My Zsh is already installed."
        return
    fi

    info "Installing Oh My Zsh..."

    git clone https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"

    success "Oh My Zsh installed."
}

# ============================================================
# Zsh plugins
# ============================================================

install_zsh_plugins() {
    mkdir -p "$ZSH_CUSTOM/plugins"

    if [[ -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]]; then
        success "zsh-autosuggestions is already installed."
    else
        info "Installing zsh-autosuggestions..."

        git clone \
            https://github.com/zsh-users/zsh-autosuggestions.git \
            "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
    fi

    if [[ -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]]; then
        success "zsh-syntax-highlighting is already installed."
    else
        info "Installing zsh-syntax-highlighting..."

        git clone \
            https://github.com/zsh-users/zsh-syntax-highlighting.git \
            "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
    fi
}

# ============================================================
# NVM
# ============================================================

install_nvm() {
    if [[ -s "$NVM_DIR/nvm.sh" ]]; then
        success "NVM is already installed."
        return
    fi

    info "Installing NVM..."

    if [[ -e "$NVM_DIR" ]]; then
        error "$NVM_DIR exists but does not contain nvm.sh."
        error "Not overwriting the existing directory."
        return 1
    fi

    git clone https://github.com/nvm-sh/nvm.git "$NVM_DIR"

    success "NVM installed."
}

# ============================================================
# User configuration
# ============================================================

install_zsh_config() {
    info "Configuring Zsh..."

    create_symlink "$REPO_DIR/.zshrc" "$HOME/.zshrc"

    install_oh_my_zsh
    install_zsh_plugins
    install_nvm

    local zsh_path
    zsh_path="$(command -v zsh)"

    if [[ "$SHELL" != "$zsh_path" ]]; then
        info "Setting Zsh as the default shell..."

        chsh -s "$zsh_path"

        success "Default shell set to Zsh."
    else
        success "Zsh is already the default shell."
    fi
}

refresh_font_cache() {
    if command -v fc-cache >/dev/null 2>&1; then
        info "Refreshing the font cache..."
        fc-cache -f
        success "Font cache refreshed."
    else
        warn "fc-cache not found."
    fi
}

link_dotfiles() {
    info "Linking configuration into $CONFIG_DIR..."

    # Old layout: repo cloned directly into ~/.config.
    if [[ -d "$CONFIG_DIR" && "$REPO_DIR" -ef "$CONFIG_DIR" ]]; then
        success "The repo is in $CONFIG_DIR, no symlinks needed."
        return
    fi

    mkdir -p "$CONFIG_DIR"

    local items=(
        btop eza fastfetch gtk-3.0 gtk-4.0 gtklock kitty lazygit nvim
        rofi superfile sway swaync waybar xdg-desktop-portal zellij
        starship.toml
    )

    local item
    for item in "${items[@]}"; do
        create_symlink "$REPO_DIR/$item" "$CONFIG_DIR/$item"
    done
}

install_node() {
    if [[ ! -s "$NVM_DIR/nvm.sh" ]]; then
        warn "NVM not found, skipping Node.js installation."
        return
    fi

    info "Installing Node.js LTS (required by Mason in Neovim)..."

    # nvm.sh is not compatible with 'set -eu' mode.
    (
        set +eu
        . "$NVM_DIR/nvm.sh" --no-use
        nvm install --lts && nvm alias default 'lts/*'
    ) || {
        warn "Failed to install Node.js."
        return
    }

    success "Node.js installed."
}

install_config() {
    link_dotfiles
    install_zsh_config
    install_node
    refresh_font_cache
}

# ============================================================
# Main
# ============================================================

show_help() {
    cat <<EOF
Usage: ./install.sh [OPTION]

Options:
  --packages    Install pacman and AUR packages
  --config      Install user configuration and dependencies
  --system      Install system packages and configuration
  --grub        Install GRUB theme
  --enable-greetd  Enable greetd login screen
  --all         Install everything (except enabling greetd)
  --help        Show this help
EOF
}

main() {
    if ((EUID == 0)); then
        error "Run as a regular user with sudo access, not as root."
        exit 1
    fi

    require_command sudo

    case "${1:---all}" in
        --packages)
            install_packages
            ;;
        --config)
            install_config
            ;;
        --system)
            install_system
            ;;
        --grub)
            install_grub_theme
            ;;
        --enable-greetd)
            enable_greetd
            ;;
        --all)
            install_packages
            install_config
            install_system
            install_grub_theme
            ;;
        --help|-h)
            show_help
            ;;
        *)
            error "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac

    success "Installation complete."
}

main "$@"
