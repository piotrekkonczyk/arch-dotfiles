#!/usr/bin/env bash

set -Eeuo pipefail

# ============================================================
# Paths
# ============================================================

CONFIG_DIR="$HOME/.config"
PACKAGES_DIR="$CONFIG_DIR/packages"
SYSTEM_DIR="$CONFIG_DIR/system"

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
        error "Brakuje wymaganego polecenia: $1"
        exit 1
    }
}

# ============================================================
# Package lists
# ============================================================

read_package_list() {
    local file="$1"

    [[ -f "$file" ]] || {
        error "Nie znaleziono pliku: $file"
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
        warn "Utworzono kopię: $backup"
    fi
}

create_symlink() {
    local source="$1"
    local target="$2"

    if [[ -L "$target" ]] &&
       [[ "$(readlink -f "$target")" == "$(readlink -f "$source")" ]]; then
        success "Symlink już istnieje: $target"
        return
    fi

    backup_path "$target"

    ln -s "$source" "$target"
    success "Utworzono symlink: $target"
}

# ============================================================
# Package installation
# ============================================================

install_pacman_packages() {
    info "Instalowanie pakietów z pacman..."

    local packages
    mapfile -t packages < <(read_package_list "$PACMAN_LIST")

    if ((${#packages[@]} == 0)); then
        warn "Lista pacmana jest pusta."
        return
    fi

    sudo pacman -S --needed "${packages[@]}"

    success "Pakiety pacman zainstalowane."
}

install_yay() {
    if command -v yay >/dev/null 2>&1; then
        success "yay jest już zainstalowany."
        return
    fi

    info "Instalowanie yay..."

    sudo pacman -S --needed git base-devel

    local build_dir
    build_dir="$(mktemp -d)"

    git clone https://aur.archlinux.org/yay.git "$build_dir/yay"

    (
        cd "$build_dir/yay"
        makepkg -si --noconfirm
    )

    rm -rf "$build_dir"

    success "yay zainstalowany."
}

install_aur_packages() {
    info "Instalowanie pakietów AUR..."

    local packages
    mapfile -t packages < <(read_package_list "$AUR_LIST")

    if ((${#packages[@]} == 0)); then
        warn "Lista AUR jest pusta."
        return
    fi

    yay -S --needed "${packages[@]}"

    success "Pakiety AUR zainstalowane."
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
    info "Instalowanie pakietów systemowych..."

    local packages
    mapfile -t packages < <(read_package_list "$SYSTEM_LIST")

    if ((${#packages[@]} == 0)); then
        warn "Lista pakietów systemowych jest pusta."
        return
    fi

    sudo pacman -S --needed "${packages[@]}"

    success "Pakiety systemowe zainstalowane."
}

# ============================================================
# System configuration
# ============================================================

backup_system_path() {
    local target="$1"

    if sudo test -e "$target" || sudo test -L "$target"; then
        local backup="${target}.backup.$(date +%Y%m%d-%H%M%S)"

        sudo mv "$target" "$backup"
        warn "Utworzono kopię: $backup"
    fi
}

install_system_file() {
    local source="$1"
    local target="$2"

    backup_system_path "$target"

    sudo install -D -m 644 "$source" "$target"

    success "Skopiowano: $source -> $target"
}

install_system_config() {
    info "Instalowanie konfiguracji systemowej..."

    # Check all source files before making any changes.
    local files=(
        "$SYSTEM_DIR/etc_greetd_config.toml"
        "$SYSTEM_DIR/etc_greetd_kanagawa-dragon.colors"
        "$SYSTEM_DIR/etc_systemd_system_greetd_service_d_override.conf"
    )

    for file in "${files[@]}"; do
        if [[ ! -f "$file" ]]; then
            error "Nie znaleziono pliku: $file"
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

    info "Przeładowywanie konfiguracji systemd..."

    sudo systemctl daemon-reload

    success "Konfiguracja systemowa zainstalowana."
}

install_system() {
    install_system_packages
    install_system_config

    info "Weryfikacja dostępnych poleceń..."

    if command -v tuigreet >/dev/null 2>&1; then
        success "tuigreet: $(command -v tuigreet)"
    else
        warn "Nie znaleziono polecenia tuigreet."
    fi

    if command -v setvtrgb >/dev/null 2>&1; then
        success "setvtrgb: $(command -v setvtrgb)"
    else
        warn "Nie znaleziono polecenia setvtrgb."
    fi

    if getent passwd greeter >/dev/null 2>&1; then
        success "Użytkownik greeter istnieje."
    else
        warn "Nie znaleziono użytkownika greeter."
    fi

    warn "greetd NIE został włączony. Wymaga ręcznej weryfikacji."
}

# ============================================================
# Oh My Zsh
# ============================================================

install_oh_my_zsh() {
    if [[ -d "$HOME/.oh-my-zsh" ]]; then
        success "Oh My Zsh jest już zainstalowane."
        return
    fi

    info "Instalowanie Oh My Zsh..."

    git clone https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"

    success "Oh My Zsh zainstalowane."
}

# ============================================================
# Zsh plugins
# ============================================================

install_zsh_plugins() {
    mkdir -p "$ZSH_CUSTOM/plugins"

    if [[ -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]]; then
        success "zsh-autosuggestions jest już zainstalowane."
    else
        info "Instalowanie zsh-autosuggestions..."

        git clone \
            https://github.com/zsh-users/zsh-autosuggestions.git \
            "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
    fi

    if [[ -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]]; then
        success "zsh-syntax-highlighting jest już zainstalowane."
    else
        info "Instalowanie zsh-syntax-highlighting..."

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
        success "NVM jest już zainstalowany."
        return
    fi

    info "Instalowanie NVM..."

    if [[ -e "$NVM_DIR" ]]; then
        error "$NVM_DIR istnieje, ale nie zawiera nvm.sh."
        error "Nie nadpisuję istniejącego katalogu."
        return 1
    fi

    git clone https://github.com/nvm-sh/nvm.git "$NVM_DIR"

    success "NVM zainstalowany."
}

# ============================================================
# User configuration
# ============================================================

install_zsh_config() {
    info "Konfiguracja Zsh..."

    create_symlink "$CONFIG_DIR/.zshrc" "$HOME/.zshrc"

    install_oh_my_zsh
    install_zsh_plugins
    install_nvm

    local zsh_path
    zsh_path="$(command -v zsh)"

    if [[ "$SHELL" != "$zsh_path" ]]; then
        info "Ustawianie Zsh jako domyślnej powłoki..."

        chsh -s "$zsh_path"

        success "Domyślna powłoka ustawiona na Zsh."
    else
        success "Zsh jest już domyślną powłoką."
    fi
}

refresh_font_cache() {
    if command -v fc-cache >/dev/null 2>&1; then
        info "Odświeżanie cache fontów..."
        fc-cache -f
        success "Cache fontów odświeżony."
    else
        warn "Nie znaleziono fc-cache."
    fi
}

install_config() {
    install_zsh_config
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
  --all         Install everything
  --help        Show this help
EOF
}

main() {
    require_command git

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
        --all)
            install_packages
            install_config
            install_system
            ;;
        --help|-h)
            show_help
            ;;
        *)
            error "Nieznana opcja: $1"
            show_help
            exit 1
            ;;
    esac

    success "Instalacja zakończona."
}

main "$@"
