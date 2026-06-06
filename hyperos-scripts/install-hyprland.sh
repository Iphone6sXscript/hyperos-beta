#!/bin/bash
# HyperOS Hyprland Post-install Script

echo "Setting up HyperOS Hyprland config..."

# Enable SDDM
systemctl enable sddm

# Clone HyperOS Hyprland dotfiles
git clone https://github.com/yourusername/hyperos-dots /tmp/hyperos-dots

# Apply Hyprland configs
cp -r /tmp/hyperos-dots/hyprland/. /home/$USER/.config/

echo "Hyprland setup done!"