#!/bin/bash
# install-software.sh — Install common software on a fresh Debian/Ubuntu system
#
# Usage:
#   ./install-software.sh          # Install everything
#   ./install-software.sh --pick   # Interactive: choose what to install
#
# Supports: Discord, Steam, Sublime Text, VS Code, rclone, Python3/venv, gcc/build tools

set -euo pipefail

# ─── Color helpers ──────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

ok()   { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
fail() { echo -e "${RED}[✗]${NC} $1"; }

# ─── Installer functions ────────────────────────────────────────────────────────

install_build_essentials() {
    echo ""
    echo "=== Build Essentials (gcc, g++, make) ==="
    sudo apt-get install -y build-essential
    ok "build-essential installed (gcc $(gcc --version | head -1 | grep -oP '\d+\.\d+\.\d+'))"
}

install_python() {
    echo ""
    echo "=== Python 3 + venv + pip ==="
    sudo apt-get install -y python3 python3-venv python3-pip
    ok "Python $(python3 --version | cut -d' ' -f2) with venv and pip"
}

install_git() {
    echo ""
    echo "=== Git ==="
    sudo apt-get install -y git
    ok "git $(git --version | cut -d' ' -f3)"
}

install_rclone() {
    echo ""
    echo "=== rclone ==="
    sudo apt-get install -y rclone
    ok "rclone installed"
    echo "  Run 'rclone config' to set up your Backblaze B2 remote."
    echo "  Then use ./sync-b2.sh to sync your files."
}

install_discord() {
    echo ""
    echo "=== Discord ==="
    if command -v discord &>/dev/null; then
        warn "Discord is already installed, skipping."
        return
    fi
    local DEB=$(mktemp --suffix=.deb)
    echo "Downloading Discord..."
    wget -q -O "$DEB" "https://discord.com/api/download?platform=linux&format=deb"
    sudo dpkg -i "$DEB" || sudo apt-get install -f -y
    rm -f "$DEB"
    ok "Discord installed"
}

install_steam() {
    echo ""
    echo "=== Steam ==="
    if command -v steam &>/dev/null; then
        warn "Steam is already installed, skipping."
        return
    fi
    # Steam needs i386 architecture on 64-bit systems
    sudo dpkg --add-architecture i386
    sudo apt-get update
    sudo apt-get install -y steam-installer 2>/dev/null || {
        # Fallback: download .deb directly
        local DEB=$(mktemp --suffix=.deb)
        echo "Downloading Steam .deb..."
        wget -q -O "$DEB" "https://cdn.cloudflare.steamstatic.com/client/installer/steam.deb"
        sudo dpkg -i "$DEB" || sudo apt-get install -f -y
        rm -f "$DEB"
    }
    ok "Steam installed"
}

install_sublime_text() {
    echo ""
    echo "=== Sublime Text ==="
    if command -v subl &>/dev/null; then
        warn "Sublime Text is already installed, skipping."
        return
    fi
    # Add Sublime Text GPG key and repo
    wget -qO- https://download.sublimetext.com/sublimehq-pub.gpg | gpg --dearmor | sudo tee /etc/apt/trusted.gpg.d/sublimehq-archive.gpg > /dev/null
    echo "deb https://download.sublimetext.com/ apt/stable/" | sudo tee /etc/apt/sources.list.d/sublime-text.list
    sudo apt-get update
    sudo apt-get install -y sublime-text
    ok "Sublime Text installed"
}

install_vscode() {
    echo ""
    echo "=== Visual Studio Code ==="
    if command -v code &>/dev/null; then
        warn "VS Code is already installed, skipping."
        return
    fi
    wget -qO- https://packages.microsoft.com/keys/microsoft.asc | gpg --dearmor | sudo tee /etc/apt/trusted.gpg.d/packages.microsoft.gpg > /dev/null
    echo "deb [arch=amd64] https://packages.microsoft.com/repos/code stable main" | sudo tee /etc/apt/sources.list.d/vscode.list
    sudo apt-get update
    sudo apt-get install -y code
    ok "VS Code installed"
}

# ─── Available packages ────────────────────────────────────────────────────────
# Order matters: dependencies first
ALL_PACKAGES=(
    "build-essentials:Build Essentials (gcc, g++, make):install_build_essentials"
    "python:Python 3 + venv + pip:install_python"
    "git:Git:install_git"
    "rclone:rclone (Backblaze B2 sync):install_rclone"
    "discord:Discord:install_discord"
    "steam:Steam:install_steam"
    "sublime:Sublime Text:install_sublime_text"
    "vscode:Visual Studio Code:install_vscode"
)

# ─── Interactive picker ─────────────────────────────────────────────────────────
pick_packages() {
    echo ""
    echo "Select software to install (space-separated numbers, or 'all'):"
    echo ""
    local i=1
    for pkg_entry in "${ALL_PACKAGES[@]}"; do
        IFS=':' read -r key name func <<< "$pkg_entry"
        echo "  $i) $name"
        ((i++))
    done
    echo ""
    read -rp "Choice: " choices

    if [ "$choices" = "all" ]; then
        return 0  # install everything
    fi

    SELECTED=()
    for num in $choices; do
        if [[ "$num" =~ ^[0-9]+$ ]] && [ "$num" -ge 1 ] && [ "$num" -le "${#ALL_PACKAGES[@]}" ]; then
            SELECTED+=("${ALL_PACKAGES[$((num-1))]}")
        else
            warn "Ignoring invalid selection: $num"
        fi
    done

    if [ ${#SELECTED[@]} -eq 0 ]; then
        echo "Nothing selected. Exiting."
        exit 0
    fi

    ALL_PACKAGES=("${SELECTED[@]}")
}

# ─── Main ───────────────────────────────────────────────────────────────────────
PICK_MODE=false
for arg in "$@"; do
    case "$arg" in
        --pick) PICK_MODE=true ;;
        --help|-h)
            echo "Usage: $0 [--pick]"
            echo ""
            echo "  --pick   Interactively select which software to install"
            echo "           (default: install everything)"
            exit 0
            ;;
    esac
done

echo "╔══════════════════════════════════════════╗"
echo "║      PC Setup — Software Installer       ║"
echo "╚══════════════════════════════════════════╝"

if [ "$PICK_MODE" = true ]; then
    pick_packages
fi

echo ""
echo "=== Updating package lists ==="
sudo apt-get update

for pkg_entry in "${ALL_PACKAGES[@]}"; do
    IFS=':' read -r key name func <<< "$pkg_entry"
    $func
done

echo ""
echo "════════════════════════════════════════════"
ok "All done! You may need to log out/in for some apps to appear."
echo ""
echo "Next steps:"
echo "  • Run ./install-keyd.sh to set up your mouse macros"
echo "  • Run ./sync-b2.sh to pull files from Backblaze B2"
echo "════════════════════════════════════════════"
