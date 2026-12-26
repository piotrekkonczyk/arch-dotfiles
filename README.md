# Arch dotfiles

My Arch Linux setup with Sway and the Kanagawa theme.

## Contents

- **Desktop:** Sway, Waybar, Rofi, SwayNC, gtklock, greetd
- **Terminal:** Kitty, Zsh, Starship, Zellij
- **Tools:** Neovim, lazygit, btop, superfile, eza

## Installation

Run as a regular user with sudo access on a fresh Arch install.

```bash
sudo pacman -Syu git
git clone https://github.com/piotrekkonczyk/arch-dotfiles ~/.config
cd ~/.config
./install.sh --all
./install.sh --enable-greetd
sudo reboot
```

Configs are symlinked into `~/.config`, so keep the repo after installation.
Existing files are backed up as `*.backup.*`.

## Options

| Option            | Description                           |
| ----------------- | ------------------------------------- |
| `--all`           | Install everything (default)          |
| `--packages`      | Install pacman and AUR packages       |
| `--config`        | Link configs, set up Zsh and Node.js  |
| `--system`        | Install greetd and system services    |
| `--grub`          | Install the GRUB theme                |
| `--enable-greetd` | Enable the login screen               |
| `--help`          | Show help                             |

## Keybindings

| Keys            | Action        |
| --------------- | ------------- |
| `Super+T`       | Terminal      |
| `Super+F`       | Firefox       |
| `Super+N`       | File manager  |
| `Super+Space`   | App launcher  |
| `Super+Q`       | Close window  |
| `Super+Shift+S` | Screenshot    |
| `Ctrl+Shift+L`  | Lock screen   |

## Credits

GRUB theme: [tartarus-grub](https://github.com/AllJavi/tartarus-grub) (MIT)
Chat GPT for generating config files
Claude for generating script
