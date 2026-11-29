#!/bin/bash
#
#  nightOS ISO builder.  Needs these files in the same folder: build.sh, nightos-installer, dialogrc
#  Run on Debian 12/13 or Ubuntu, as root:      sudo bash build.sh
#  Result: nightOS-amd64.iso  (live + installer, boots from USB/DVD, BIOS + UEFI)
#
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

[ "$(id -u)" -eq 0 ] || { echo "Please run as root:  sudo bash build.sh"; exit 1; }
for f in nightos-installer dialogrc; do
    [ -f "$f" ] || { echo "Missing file: $f (put it next to build.sh)"; exit 1; }
done

if ! command -v lb >/dev/null 2>&1; then
    echo "==> Installing build tools..."
    apt-get update
    apt-get install -y live-build debootstrap debian-archive-keyring squashfs-tools xorriso \
        mtools dosfstools syslinux syslinux-common isolinux grub-pc-bin grub-efi-amd64-bin
fi

SRC=$(pwd)
rm -rf build
mkdir build
cd build

echo "==> Configuring live-build (Debian trixie, amd64)..."
lb config \
    --distribution trixie \
    --architectures amd64 \
    --linux-flavours amd64 \
    --archive-areas "main contrib non-free non-free-firmware" \
    --binary-images iso-hybrid \
    --bootloaders "syslinux,grub-efi" \
    --debian-installer none \
    --memtest none \
    --apt-recommends false \
    --security true \
    --updates true \
    --image-name nightOS \
    --iso-application "nightOS" \
    --iso-publisher "nightOS" \
    --iso-volume "nightOS" \
    --bootappend-live "boot=live components quiet loglevel=3 noautologin hostname=nightos-live"

C=config
INC=$C/includes.chroot
w() { mkdir -p "$(dirname "$1")"; cat > "$1"; }   # write stdin to a file

# ---- the installer and its black theme
mkdir -p $INC/usr/local/bin $INC/etc/nightos
cp "$SRC/nightos-installer" $INC/usr/local/bin/nightos-installer
cp "$SRC/dialogrc" $INC/etc/nightos/dialogrc
chmod +x $INC/usr/local/bin/nightos-installer

# ---- packages inside the live image
w $C/package-lists/nightos.list.chroot <<'EOF'
dialog
debootstrap
debian-archive-keyring
parted
fdisk
gdisk
dosfstools
e2fsprogs
util-linux
kbd
console-setup
locales
tzdata
wget
curl
ca-certificates
iproute2
iputils-ping
pciutils
usbutils
less
nano
sudo
network-manager
wpasupplicant
iw
rfkill
wireless-regdb
firmware-linux
firmware-iwlwifi
firmware-realtek
firmware-atheros
firmware-brcm80211
firmware-misc-nonfree
xorg
libgl1-mesa-dri
xfce4
xfce4-terminal
xfce4-power-manager
mousepad
thunar-volman
gvfs
udisks2
lightdm
lightdm-gtk-greeter
network-manager-gnome
pipewire-audio
firefox-esr
fonts-dejavu
adwaita-icon-theme
xdg-utils
EOF

# ---- tty1 autologin as root -> starts the installer menu
w $INC/etc/systemd/system/getty@tty1.service.d/nightos.conf <<'EOF'
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin root --noclear %I $TERM
EOF
w $INC/root/.bash_profile <<'EOF'
if [ "$(tty)" = "/dev/tty1" ] && [ -z "$NIGHTOS_SKIP" ]; then
    exec /usr/local/bin/nightos-installer
fi
EOF

# ---- live desktop session
w $INC/etc/lightdm/lightdm.conf.d/50-nightos-live.conf <<'EOF'
[Seat:*]
autologin-user=user
autologin-user-timeout=0
autologin-session=xfce
user-session=xfce
EOF
w $INC/etc/live/config.conf.d/nightos.conf <<'EOF'
LIVE_USER_DEFAULT_GROUPS="audio cdrom dip floppy video plugdev netdev sudo bluetooth lpadmin autologin nopasswdlogin"
EOF
w $INC/etc/sudoers.d/nightos-live <<'EOF'
user ALL=(ALL) NOPASSWD: ALL
EOF
chmod 440 $INC/etc/sudoers.d/nightos-live
w $INC/usr/share/applications/nightos-installer.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Install nightOS
Comment=Install nightOS to this computer
Exec=xfce4-terminal --maximize --title="Install nightOS" -e "sudo /usr/local/bin/nightos-installer"
Icon=system-software-install
Terminal=false
Categories=System;
EOF
mkdir -p $INC/etc/skel/Desktop
cp $INC/usr/share/applications/nightos-installer.desktop $INC/etc/skel/Desktop/
chmod +x $INC/etc/skel/Desktop/nightos-installer.desktop

w $C/hooks/live/0010-nightos.hook.chroot <<'EOF'
#!/bin/sh
set -e
printf 'nightOS live installer \\n \\l\n\n' > /etc/issue
systemctl enable NetworkManager.service || true
groupadd -f autologin
groupadd -f nopasswdlogin
systemctl disable lightdm.service || true
exit 0
EOF
chmod +x $C/hooks/live/0010-nightos.hook.chroot

# ---- best-effort: black "nightOS" boot menu (BIOS/syslinux)
if [ -d /usr/share/live/build/bootloaders ]; then
    mkdir -p $C/bootloaders
    cp -a /usr/share/live/build/bootloaders/. $C/bootloaders/
    find $C/bootloaders -type f \( -name '*.cfg' -o -name '*.in' \) \
        -exec sed -i 's/Debian GNU\/Linux/nightOS/g; s/Debian Live/nightOS Live/g; s/Live system/nightOS live \/ install/g' {} + || true
    for dir in $C/bootloaders/isolinux $C/bootloaders/syslinux_common; do
        [ -d "$dir" ] || continue
        cat > "$dir/stdmenu.cfg" <<'MENU'
menu background
menu title nightOS
menu color screen   37;40 #00000000 #00000000 none
menu color border   37;40 #00ffffff #00000000 none
menu color title    1;37;40 #00ffffff #00000000 none
menu color unsel    37;40 #ffffffff #00000000 none
menu color hotkey   1;37;40 #ffffffff #00000000 none
menu color sel      7;37;40 #ff000000 #ffffffff all
menu color hotsel   1;7;37;40 #ff000000 #ffffffff all
menu color disabled 1;30;40 #60cccccc #00000000 none
menu color scrollbar 30;40 #40000000 #00000000 none
menu color tabmsg   37;40 #90ffffff #00000000 none
menu color cmdmark  1;37;40 #ffffffff #00000000 none
menu color cmdline  37;40 #ffffffff #00000000 none
menu color timeout_msg 37;40 #80ffffff #00000000 none
menu color timeout  1;37;40 #c0ffffff #00000000 none
menu color help     37;40 #c0ffffff #00000000 none
menu vshift 8
menu rows 12
menu helpmsgrow 15
menu cmdlinerow 16
menu timeoutrow 16
menu tabmsgrow 18
menu tabmsg Press ENTER to boot or TAB to edit a menu entry
MENU
        rm -f "$dir/splash.png"
    done
fi

echo "==> Building the ISO (downloads ~1-2 GB, takes 10-40 minutes)..."
lb build 2>&1 | tee ../build.log

ISO=$(ls -1 *.iso | head -n1)
mv "$ISO" ../nightOS-amd64.iso
cd ..
sha256sum nightOS-amd64.iso | tee nightOS-amd64.iso.sha256
echo
echo "Done: $(pwd)/nightOS-amd64.iso"
echo "USB:  sudo dd if=nightOS-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync   (or Rufus in DD mode)"
