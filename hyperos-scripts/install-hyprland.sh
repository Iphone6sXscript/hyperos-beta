#!/bin/bash
# HyperOS Hyprland Post-install Script
# Invoked by Calamares postinstall (runs as root, inside the target chroot).

set -euo pipefail

DOTS_REPO="https://github.com/ilyamiro/imperative-dots.git"
DOTS_DIR="/tmp/hyperos-imperative-dots"

echo "Setting up HyperOS Hyprland config..."

# Determine the real user Calamares just created. $USER is root here (this
# script runs as root), so it can't be used to find the target home dir.
TARGET_USER=$(awk -F: '$3>=1000 && $3<60000 {print $1; exit}' /etc/passwd)
if [ -z "$TARGET_USER" ]; then
    echo "install-hyprland.sh: could not find a target user, aborting." >&2
    exit 1
fi
echo "Target user: $TARGET_USER"

# Enable SDDM (safe as root)
systemctl enable sddm

# Fetch the real upstream dotfiles (imperative-dots by ilyamiro)
rm -rf "$DOTS_DIR"
git clone --depth 1 "$DOTS_REPO" "$DOTS_DIR"

# ilyamiro's installer checks /etc/os-release's ID= field against a fixed
# allow-list (arch, endeavouros, manjaro, cachyos, parch, garuda) rather than
# ID_LIKE=, so it doesn't recognize HyperOS's own ID=hyperos and exits with
# "Unsupported OS". Patch just that one line on our fetched copy instead of
# maintaining a permanent fork of the whole installer.
sed -i 's/arch|endeavouros|manjaro|cachyos|parch|garuda)/arch|endeavouros|manjaro|cachyos|parch|garuda|hyperos)/' \
    "$DOTS_DIR/install.sh"
chmod +x "$DOTS_DIR/install.sh"
chown -R "$TARGET_USER":"$TARGET_USER" "$DOTS_DIR"

# The installer manages its own sudo elevation internally and writes into
# $HOME (config, fonts, state) -- it must NOT be run as root, or everything
# lands in /root instead of the real user's home.
runuser -u "$TARGET_USER" -- bash "$DOTS_DIR/install.sh"

echo "Hyprland setup done!"