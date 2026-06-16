#!/bin/bash
# install-keyd.sh — Build keyd from source and deploy the config from this repo
#
# Usage:
#   ./install-keyd.sh           # Install keyd + deploy config
#   ./install-keyd.sh --config  # Only update the config (keyd already installed)
#
# Supports: Debian/Ubuntu (apt) and Fedora/RHEL (dnf)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_SRC="${SCRIPT_DIR}/configs/keyd/default.conf"
CONFIG_DEST="/etc/keyd/default.conf"

CONFIG_ONLY=false
if [ "${1:-}" = "--config" ]; then
    CONFIG_ONLY=true
fi

# ─── Install keyd from source ──────────────────────────────────────────────────
if [ "$CONFIG_ONLY" = false ]; then
    echo "=== Installing keyd build dependencies ==="
    if [ -f /etc/os-release ]; then
        # shellcheck source=/dev/null
        . /etc/os-release
    fi
    case "${ID:-}:${ID_LIKE:-}" in
        fedora:*|*:*fedora*|rhel:*|centos:*|rocky:*|alma:*)
            sudo dnf install -y git gcc make
            ;;
        debian:*|ubuntu:*|*:*debian*|*:*ubuntu*)
            sudo apt-get update
            sudo apt-get install -y git build-essential
            ;;
        *)
            echo "ERROR: Unsupported distro (${ID:-unknown}). Install git, gcc, and make manually."
            exit 1
            ;;
    esac

    TMPDIR=$(mktemp -d)
    echo "=== Cloning keyd into $TMPDIR ==="
    git clone https://github.com/rvaiya/keyd "$TMPDIR/keyd"
    cd "$TMPDIR/keyd"

    echo "=== Building keyd ==="
    make

    echo "=== Installing keyd ==="
    sudo make install

    echo "=== Enabling keyd service ==="
    sudo systemctl enable --now keyd

    # Clean up
    rm -rf "$TMPDIR"
    echo "keyd installed successfully."
fi

# ─── Deploy config ──────────────────────────────────────────────────────────────
if [ ! -f "$CONFIG_SRC" ]; then
    echo "ERROR: Config file not found at $CONFIG_SRC"
    echo "  Make sure you're running this from the PC_Setup repo."
    exit 1
fi

echo ""
echo "=== Deploying keyd config ==="
echo "  Source: $CONFIG_SRC"
echo "  Dest:   $CONFIG_DEST"

sudo mkdir -p /etc/keyd
sudo cp "$CONFIG_SRC" "$CONFIG_DEST"
sudo keyd reload

echo ""
echo "Done! keyd config deployed and reloaded."
echo ""
echo "TIP: If you add a new device, run 'sudo keyd monitor' to find its ID,"
echo "     add it to configs/keyd/default.conf, then re-run:"
echo "       ./install-keyd.sh --config"
