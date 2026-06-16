# PC_Setup

Scripts and configs to rebuild my personal Linux desktop from scratch.
Supports **Debian/Ubuntu** (apt) and **Fedora/RHEL** (dnf) based distros.

## Quick Start (Fresh Install)

```bash
# 1. Clone this repo
git clone https://github.com/burak-biyikli/PC_Setup ~/Desktop/PC_Setup
cd ~/Desktop/PC_Setup

# 2. Install common software (or use --pick to choose)
./install-software.sh          # installs everything
./install-software.sh --pick   # interactive menu

# 3. Set up keyd mouse macros (Razer Naga V2)
./install-keyd.sh

# 4. Sync files from Backblaze B2
#    First: run `rclone config` to set up a remote named "b2"
#    with your B2 keyID and applicationKey
./sync-b2.sh
```

## What's Included

| Script / File | Purpose |
|---|---|
| `install-software.sh` | Installs Discord, Steam, Sublime Text, rclone, Python3/venv, gcc/build tools, git |
| `install-keyd.sh` | Builds [keyd](https://github.com/rvaiya/keyd) from source and deploys the config |
| `install-keyd.sh --config` | Updates keyd config only (no rebuild) |
| `install-appimage.sh` | Installs any `.AppImage` with a desktop entry |
| `sync-b2.sh` | Syncs Backblaze B2 bucket → `~/Desktop/Burak Files` |
| `sync-b2.sh --bisync` | Two-way sync (use with caution) |
| `configs/keyd/default.conf` | Razer Naga V2 key remapping config |

## Distro Notes

| Feature | Debian/Ubuntu | Fedora/RHEL |
|---|---|---|
| Package manager | `apt-get` | `dnf` |
| Build tools | `build-essential` | `"Development Tools"` group + `gcc-c++` |
| Discord | `.deb` download | **Flatpak** via Flathub (avoids forced-update loop) |
| Steam | `steam-installer` / `.deb` | RPM Fusion + `dnf install steam` |
| Sublime Text | sublimehq apt repo | sublimehq RPM repo |

## Backblaze B2 Setup

No secrets are stored in this repo. After installing rclone, configure it once:

```bash
rclone config
# → New remote → name: b2 → type: b2 → enter keyID + applicationKey
```

The credentials are stored in `~/.config/rclone/rclone.conf` (local only).

## keyd Config

The keyd config remaps the Razer Naga V2 side buttons (F1–F12 keys) to
more useful keys (Q/W/E, A/S/D, etc.) plus Ctrl+C / Ctrl+V macros.
Numpad ± keys act as layer modifiers for F12 (enter/backspace/space).

To find device IDs for new hardware: `sudo keyd monitor`

Edit `configs/keyd/default.conf`, then apply:
```bash
./install-keyd.sh --config
```
