#!/bin/bash
# Usage: ./install-appimage.sh MyApp.AppImage "My App" myapp

if [ "$#" -ne 3 ]; then
  echo "Usage: $0 <AppImage> <Display Name> <command-name>"
  exit 1
fi

APPIMAGE="$1"
DISPLAY_NAME="$2"
CMD_NAME="$3"
ICON_PATH="$HOME/.local/share/icons/${CMD_NAME}.png"

# Ensure target directories exist
mkdir -p "$HOME/.local/bin"
mkdir -p "$HOME/.local/share/icons"
mkdir -p "$HOME/.local/share/applications"

chmod +x "$APPIMAGE"
cp "$APPIMAGE" "$HOME/.local/bin/${CMD_NAME}"

# Extract icon
./"$APPIMAGE" --appimage-extract >/dev/null 2>&1
find squashfs-root -name "*.png" | head -1 | xargs -I{} cp {} "$ICON_PATH"
rm -rf squashfs-root/

# Create desktop entry
cat > "$HOME/.local/share/applications/${CMD_NAME}.desktop" <<EOF
[Desktop Entry]
Name=${DISPLAY_NAME}
Exec=$HOME/.local/bin/${CMD_NAME}
Icon=${ICON_PATH}
Terminal=false
Type=Application
Categories=Utility;
EOF

update-desktop-database "$HOME/.local/share/applications/"
echo "Done! '$DISPLAY_NAME' installed as '$CMD_NAME'."