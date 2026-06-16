#!/bin/bash
# install-software.sh — Install common software on a fresh Linux system
#
# Usage:
#   ./install-software.sh          # Install everything
#   ./install-software.sh --pick   # Interactive: choose what to install
#
# Supports: Debian/Ubuntu (apt) and Fedora/RHEL (dnf)
# Packages: Discord, Steam, Sublime Text, rclone, Python3/venv, gcc/build tools, git

set -euo pipefail

# ─── Color helpers ──────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

ok()   { echo -e "${GREEN}[✓]${NC} $1"; }
warn() { echo -e "${YELLOW}[!]${NC} $1"; }
fail() { echo -e "${RED}[✗]${NC} $1"; }

# ─── Distro detection ──────────────────────────────────────────────────────────
DISTRO_FAMILY=""

detect_distro() {
    if [ ! -f /etc/os-release ]; then
        fail "Cannot detect distro (no /etc/os-release)"
        exit 1
    fi

    # shellcheck source=/dev/null
    . /etc/os-release

    case "${ID:-}" in
        fedora|rhel|centos|rocky|alma)
            DISTRO_FAMILY="fedora"
            ;;
        debian|ubuntu|linuxmint|pop|elementary|zorin)
            DISTRO_FAMILY="debian"
            ;;
        *)
            # Check ID_LIKE as a fallback
            case "${ID_LIKE:-}" in
                *fedora*|*rhel*)  DISTRO_FAMILY="fedora" ;;
                *debian*|*ubuntu*) DISTRO_FAMILY="debian" ;;
                *)
                    fail "Unsupported distro: ${ID:-unknown} (ID_LIKE=${ID_LIKE:-none})"
                    echo "  This script supports Debian/Ubuntu and Fedora/RHEL families."
                    exit 1
                    ;;
            esac
            ;;
    esac

    ok "Detected distro family: ${DISTRO_FAMILY} (${PRETTY_NAME:-$ID})"
}

# ─── Package manager helpers ───────────────────────────────────────────────────
pkg_update() {
    if [ "$DISTRO_FAMILY" = "debian" ]; then
        sudo apt-get update
    else
        # dnf check-update exits 100 when updates are available — not an error
        sudo dnf check-update || true
    fi
}

pkg_install() {
    if [ "$DISTRO_FAMILY" = "debian" ]; then
        sudo apt-get install -y "$@"
    else
        sudo dnf install -y "$@"
    fi
}

# ─── Installer functions ────────────────────────────────────────────────────────

install_build_essentials() {
    echo ""
    echo "=== Build Essentials (gcc, g++, make) ==="
    if [ "$DISTRO_FAMILY" = "debian" ]; then
        sudo apt-get install -y build-essential
    else
        sudo dnf install -y gcc gcc-c++ make glibc-devel
    fi
    ok "Build tools installed (gcc $(gcc --version | head -1 | grep -oP '\d+\.\d+\.\d+'))"
}

install_python() {
    echo ""
    echo "=== Python 3 + venv + pip ==="
    if [ "$DISTRO_FAMILY" = "debian" ]; then
        # Debian/Ubuntu ship venv as a separate package
        sudo apt-get install -y python3 python3-venv python3-pip
    else
        # Fedora's python3 includes venv out of the box
        sudo dnf install -y python3 python3-pip
    fi
    ok "Python $(python3 --version | cut -d' ' -f2) with venv and pip"
}

install_git() {
    echo ""
    echo "=== Git ==="
    pkg_install git
    git config --global user.name "Burak Biyikli"
    git config --global user.email "burak.biyikli@yahoo.com"
    ok "git $(git --version | cut -d' ' -f3) (configured as Burak Biyikli)"
}

install_rclone() {
    echo ""
    echo "=== rclone ==="
    pkg_install rclone
    ok "rclone installed"
    echo "  Run 'rclone config' to set up your Backblaze B2 remote."
    echo "  Then use ./sync-b2.sh to sync your files."
}

install_discord() {
    echo ""
    echo "=== Discord ==="
    # Check for existing install (native or Flatpak)
    if command -v discord &>/dev/null; then
        warn "Discord is already installed (native), skipping."
        return
    fi
    if command -v flatpak &>/dev/null && flatpak list 2>/dev/null | grep -q com.discordapp.Discord; then
        warn "Discord is already installed (Flatpak), skipping."
        return
    fi

    if [ "$DISTRO_FAMILY" = "debian" ]; then
        local DEB
        DEB=$(mktemp --suffix=.deb)
        echo "Downloading Discord .deb..."
        wget -q -O "$DEB" "https://discord.com/api/download?platform=linux&format=deb"
        sudo dpkg -i "$DEB" || sudo apt-get install -f -y
        rm -f "$DEB"
    else
        # Flatpak avoids the forced-update loop that plagues the RPM version.
        # Discord's Squirrel updater detects new versions before RPM Fusion
        # mirrors them, causing a "please update" block on every launch.
        echo "Installing Discord via Flatpak (recommended on Fedora)..."
        if ! command -v flatpak &>/dev/null; then
            sudo dnf install -y flatpak
        fi
        flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
        flatpak install -y flathub com.discordapp.Discord
    fi
    ok "Discord installed"
}

install_steam() {
    echo ""
    echo "=== Steam ==="
    if command -v steam &>/dev/null; then
        warn "Steam is already installed, skipping."
        return
    fi

    if [ "$DISTRO_FAMILY" = "debian" ]; then
        # Steam needs i386 architecture on 64-bit Debian/Ubuntu systems
        sudo dpkg --add-architecture i386
        sudo apt-get update
        sudo apt-get install -y steam-installer 2>/dev/null || {
            # Fallback: download .deb directly
            local DEB
            DEB=$(mktemp --suffix=.deb)
            echo "Downloading Steam .deb..."
            wget -q -O "$DEB" "https://cdn.cloudflare.steamstatic.com/client/installer/steam.deb"
            sudo dpkg -i "$DEB" || sudo apt-get install -f -y
            rm -f "$DEB"
        }
    else
        # Enable RPM Fusion (free + nonfree) if not already present
        if ! dnf repolist | grep -q rpmfusion-nonfree; then
            echo "Enabling RPM Fusion repositories..."
            sudo dnf install -y \
                "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" \
                "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm"
        fi
        sudo dnf install -y steam
    fi
    ok "Steam installed"
}

install_sublime_text() {
    echo ""
    echo "=== Sublime Text ==="
    if command -v subl &>/dev/null; then
        warn "Sublime Text is already installed, skipping."
        return
    fi

    if [ "$DISTRO_FAMILY" = "debian" ]; then
        wget -qO- https://download.sublimetext.com/sublimehq-pub.gpg | gpg --dearmor | sudo tee /etc/apt/trusted.gpg.d/sublimehq-archive.gpg > /dev/null
        echo "deb https://download.sublimetext.com/ apt/stable/" | sudo tee /etc/apt/sources.list.d/sublime-text.list
        sudo apt-get update
        sudo apt-get install -y sublime-text
    else
        sudo rpm -v --import https://download.sublimetext.com/sublimehq-rpm-pub.gpg
        # Write repo file directly (works with both dnf4 and dnf5)
        sudo tee /etc/yum.repos.d/sublime-text.repo > /dev/null <<'REPO'
[sublime-text]
name=Sublime Text - x86_64 - Stable
baseurl=https://download.sublimetext.com/rpm/stable/x86_64
gpgcheck=1
gpgkey=https://download.sublimetext.com/sublimehq-rpm-pub.gpg
enabled=1
REPO
        sudo dnf install -y sublime-text
    fi
    ok "Sublime Text installed"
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

detect_distro

if [ "$PICK_MODE" = true ]; then
    pick_packages
fi

echo ""
echo "=== Updating package lists ==="
pkg_update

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
