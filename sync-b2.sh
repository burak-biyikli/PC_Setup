#!/bin/bash
# sync-b2.sh — Sync Backblaze B2 bucket to local desktop folder using rclone
#
# Prerequisites:
#   1. rclone installed (run install-software.sh or: sudo apt install rclone)
#   2. rclone configured with a B2 remote:
#        rclone config
#        -> New remote -> name it "b2" -> Storage: "b2" -> enter keyID & applicationKey
#
# No secrets are stored in this script. They live in ~/.config/rclone/rclone.conf
# which is created by `rclone config`.
#
# Usage:
#   ./sync-b2.sh              # Sync with defaults (interactive/dry-run first)
#   ./sync-b2.sh --force      # Skip the dry-run confirmation
#   ./sync-b2.sh --bisync     # Two-way sync (use with caution)

set -euo pipefail

# ─── Configuration ──────────────────────────────────────────────────────────────
REMOTE_NAME="b2"                          # rclone remote name (set during `rclone config`)
BUCKET="burak-storage"                    # B2 bucket name
REMOTE_PATH="Burak Files"                # Top-level folder inside the bucket
LOCAL_DIR="$HOME/Desktop/Burak Files"     # Local destination
# ────────────────────────────────────────────────────────────────────────────────

MODE="sync"
FORCE=false

for arg in "$@"; do
    case "$arg" in
        --force)  FORCE=true ;;
        --bisync) MODE="bisync" ;;
        --help|-h)
            echo "Usage: $0 [--force] [--bisync]"
            echo ""
            echo "  --force    Skip dry-run confirmation and sync immediately"
            echo "  --bisync   Two-way sync (updates flow both directions)"
            echo ""
            echo "Configure REMOTE_NAME, BUCKET, REMOTE_PATH, and LOCAL_DIR at the"
            echo "top of this script if your setup differs from the defaults."
            exit 0
            ;;
        *)
            echo "Unknown option: $arg (try --help)"
            exit 1
            ;;
    esac
done

# ─── Preflight checks ──────────────────────────────────────────────────────────
if ! command -v rclone &>/dev/null; then
    echo "ERROR: rclone is not installed."
    if command -v dnf &>/dev/null; then
        echo "  Install it with:  sudo dnf install rclone"
    else
        echo "  Install it with:  sudo apt install rclone"
    fi
    echo "  Or run:           ./install-software.sh"
    exit 1
fi

if ! rclone listremotes | grep -q "^${REMOTE_NAME}:$"; then
    echo "ERROR: rclone remote '${REMOTE_NAME}' not found."
    echo "  Run 'rclone config' to set up a Backblaze B2 remote named '${REMOTE_NAME}'."
    echo ""
    echo "  Quick setup:"
    echo "    1. rclone config"
    echo "    2. n (new remote)"
    echo "    3. Name: ${REMOTE_NAME}"
    echo "    4. Storage: b2"
    echo "    5. Enter your keyID and applicationKey"
    echo "    6. Accept defaults for the rest"
    exit 1
fi

mkdir -p "$LOCAL_DIR"

SOURCE="${REMOTE_NAME}:${BUCKET}/${REMOTE_PATH}"
export RCLONE_FAST_LIST=true

# ─── Sync ───────────────────────────────────────────────────────────────────────
if [ "$MODE" = "bisync" ]; then
    echo "=== Bi-directional sync ==="
    echo "  Remote: $SOURCE"
    echo "  Local:  $LOCAL_DIR"
    echo ""

    if [ "$FORCE" = false ]; then
        echo "Running dry-run first..."
        rclone bisync "$SOURCE" "$LOCAL_DIR" --dry-run --verbose
        echo ""
        read -rp "Proceed with bisync? [y/N] " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            echo "Aborted."
            exit 0
        fi
    fi

    rclone bisync "$SOURCE" "$LOCAL_DIR" --verbose
else
    echo "=== One-way sync: B2 → Local ==="
    echo "  Remote: $SOURCE"
    echo "  Local:  $LOCAL_DIR"
    echo ""

    if [ "$FORCE" = false ]; then
        echo "Running dry-run first..."
        rclone sync "$SOURCE" "$LOCAL_DIR" --dry-run --verbose
        echo ""
        read -rp "Proceed with sync? (this will make local match remote) [y/N] " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            echo "Aborted."
            exit 0
        fi
    fi

    rclone sync "$SOURCE" "$LOCAL_DIR" --verbose --progress
fi

echo ""
echo "Done! Files synced to: $LOCAL_DIR"
