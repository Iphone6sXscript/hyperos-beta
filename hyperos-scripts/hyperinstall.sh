#!/bin/bash
# HyperOS Installer v0.1

if [ "$EUID" -ne 0 ]; then
    echo "Please run as root"
    exit 1
fi

whiptail --title "HyperOS Installer" --msgbox "Welcome to HyperOS 0.1.0!\n\nMake sure you are connected to the internet." 15 60

DISK=$(whiptail --title "Select Disk" --menu "Choose installation disk:" 20 60 10 \
    "/dev/sda" "$(lsblk -dno SIZE /dev/sda 2>/dev/null || echo 'N/A')" \
    "/dev/sdb" "$(lsblk -dno SIZE /dev/sdb 2>/dev/null || echo 'N/A')" \
    "/dev/nvme0n1" "$(lsblk -dno SIZE /dev/nvme0n1 2>/dev/null || echo 'N/A')" \
    3>&1 1>&2 2>&3)
[ $? -ne 0 ] && exit 0

FS=$(whiptail --title "Filesystem" --menu "Choose filesystem:" 15 60 5 \
    "ext4" "Most compatible (recommended)" \
    "btrfs" "Modern, snapshots support" \
    "xfs" "High performance" \
    3>&1 1>&2 2>&3)
[ $? -ne 0 ] && exit 0

DE=$(whiptail --title "Desktop Environment" --menu "Choose your desktop:" 15 60 5 \
    "kde" "KDE Plasma — Full featured desktop" \
    "gnome" "GNOME — Clean and simple desktop" \
    "hyprland" "Hyprland — Tiling/Modern Wayland" \
    "none" "Server Mode — Terminal + server tools" \
    3>&1 1>&2 2>&3)
[ $? -ne 0 ] && exit 0

HOSTNAME=$(whiptail --title "Hostname" --inputbox "Enter hostname:" 10 60 "hyperos" 3>&1 1>&2 2>&3)
[ $? -ne 0 ] && exit 0

USERNAME=$(whiptail --title "Username" --inputbox "Enter your username:" 10 60 3>&1 1>&2 2>&3)
[ $? -ne 0 ] && exit 0

while true; do
    PASSWORD=$(whiptail --title "Password" --passwordbox "Enter your password:" 10 60 3>&1 1>&2 2>&3)
    [ $? -ne 0 ] && exit 0
    if [ -z "$PASSWORD" ]; then
        whiptail --title "Error" --msgbox "Password cannot be empty!" 10 60
        continue
    fi
    PASSWORD2=$(whiptail --title "Password" --passwordbox "Confirm your password:" 10 60 3>&1 1>&2 2>&3)
    [ $? -ne 0 ] && exit 0
    if [ "$PASSWORD" != "$PASSWORD2" ]; then
        whiptail --title "Error" --msgbox "Passwords do not match!" 10 60
        continue
    fi
    break
done

if [ "$DE" = "none" ]; then
    SERVER_MODE=$(whiptail --title "Server Mode" --menu "Choose server mode:" 15 60 3 \
        "headless" "No desktop — pure terminal" \
        "kde" "With KDE Plasma desktop" \
        "gnome" "With GNOME desktop" \
        3>&1 1>&2 2>&3)
    [ $? -ne 0 ] && exit 0
fi

whiptail --title "Confirm" --yesno "Ready to install HyperOS!\n\nDisk: $DISK\nFilesystem: $FS\nDesktop: $DE\nHostname: $HOSTNAME\nUsername: $USERNAME\n\nWARNING: All data on $DISK will be erased!\n\nProceed?" 20 60
[ $? -ne 0 ] && exit 0

{
echo "10"; sleep 1
echo "# Partitioning disk..."
parted -s $DISK mklabel gpt
parted -s $DISK mkpart ESP fat32 1MiB 513MiB
parted -s $DISK set 1 esp on
parted -s $DISK mkpart primary $FS 513MiB 100%

echo "20"; sleep 1
echo "# Formatting partitions..."
mkfs.fat -F32 ${DISK}1 2>/dev/null || mkfs.fat -F32 ${DISK}p1
if [ "$FS" = "btrfs" ]; then
    mkfs.btrfs -f ${DISK}2 2>/dev/null || mkfs.btrfs -f ${DISK}p2
elif [ "$FS" = "xfs" ]; then
    mkfs.xfs -f ${DISK}2 2>/dev/null || mkfs.xfs -f ${DISK}p2
else
    mkfs.ext4 -F ${DISK}2 2>/dev/null || mkfs.ext4 -F ${DISK}p2
fi

echo "30"; sleep 1
echo "# Mounting partitions..."
mount ${DISK}2 /mnt 2>/dev/null || mount ${DISK}p2 /mnt
mkdir -p /mnt/boot/efi
mount ${DISK}1 /mnt/boot/efi 2>/dev/null || mount ${DISK}p1 /mnt/boot/efi

echo "40"; sleep 1
echo "# Installing base system..."
pacstrap /mnt base base-devel linux-zen linux-zen-headers linux-firmware networkmanager sudo nano vim git zsh

echo "60"; sleep 1
echo "# Configuring system..."
genfstab -U /mnt >> /mnt/etc/fstab
arch-chroot /mnt ln -sf /usr/share/zoneinfo/UTC /etc/localtime
arch-chroot /mnt hwclock --systohc
echo "en_US.UTF-8 UTF-8" >> /mnt/etc/locale.gen
arch-chroot /mnt locale-gen
echo "LANG=en_US.UTF-8" > /mnt/etc/locale.conf
echo "$HOSTNAME" > /mnt/etc/hostname
arch-chroot /mnt useradd -m -G wheel -s /bin/zsh $USERNAME
echo "$USERNAME:$PASSWORD" | arch-chroot /mnt chpasswd
echo "%wheel ALL=(ALL:ALL) ALL" >> /mnt/etc/sudoers

echo "70"; sleep 1
echo "# Installing desktop environment..."
if [ "$DE" = "kde" ]; then
    arch-chroot /mnt pacman -S --noconfirm plasma-meta sddm
    arch-chroot /mnt systemctl enable sddm
elif [ "$DE" = "gnome" ]; then
    arch-chroot /mnt pacman -S --noconfirm gnome gdm
    arch-chroot /mnt systemctl enable gdm
elif [ "$DE" = "hyprland" ]; then
    arch-chroot /mnt pacman -S --noconfirm \
        hyprland sddm kitty waybar wofi dunst \
        pipewire pipewire-pulse wireplumber \
        xdg-desktop-portal-hyprland xdg-desktop-portal-gtk \
        polkit-kde-agent qt5-wayland qt6-wayland hyprpolkitagent
    arch-chroot /mnt mkdir -p /usr/share/wayland-sessions
    cat > /mnt/usr/share/wayland-sessions/hyprland.desktop << HEOF
[Desktop Entry]
Name=Hyprland
Comment=An intelligent dynamic tiling Wayland compositor
Exec=Hyprland
Type=Application
HEOF
    arch-chroot /mnt systemctl enable sddm
elif [ "$DE" = "none" ]; then
    arch-chroot /mnt pacman -S --noconfirm \
        openssh ufw fail2ban nginx docker docker-compose \
        btop tmux fastfetch wget curl rsync htop neovim
    arch-chroot /mnt systemctl enable sshd ufw docker nginx
    if [ "$SERVER_MODE" = "kde" ]; then
        arch-chroot /mnt pacman -S --noconfirm plasma-meta sddm
        arch-chroot /mnt systemctl enable sddm
    elif [ "$SERVER_MODE" = "gnome" ]; then
        arch-chroot /mnt pacman -S --noconfirm gnome gdm
        arch-chroot /mnt systemctl enable gdm
    fi
fi

echo "85"; sleep 1
echo "# Installing bootloader..."
arch-chroot /mnt pacman -S --noconfirm grub efibootmgr
arch-chroot /mnt grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=HyperOS
arch-chroot /mnt grub-mkconfig -o /boot/grub/grub.cfg

echo "90"; sleep 1
echo "# Setting up HyperOS identity..."
cat > /mnt/etc/os-release << OEOF
NAME="HyperOS"
PRETTY_NAME="HyperOS 0.1.0"
ID=hyperos
ID_LIKE=arch
BUILD_ID=rolling
HOME_URL="https://github.com/Iphone6sXscript/hyperos"
OEOF

arch-chroot /mnt systemctl enable NetworkManager

echo "100"; sleep 1
echo "# Done!"

} | whiptail --title "Installing HyperOS" --gauge "Starting installation..." 10 60 0

whiptail --title "Done!" --msgbox "HyperOS installed!\n\nEject the ISO and reboot." 12 60

whiptail --title "Reboot" --yesno "Reboot now?" 10 60
[ $? -eq 0 ] && reboot
EOF

chmod +x /root/hyperos-build/hyperisoconf/airootfs/usr/local/bin/hyperinstall
grep "SERVER_MODE" /root/hyperos-build/hyperisoconf/airootfs/usr/local/bin/hyperinstall
