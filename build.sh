#!/bin/bash
#
#  nightOS ISO builder.  Needs these files in the same folder:
#  build.sh, nightos-installer, dialogrc, splash.png, grub-bg.png
#  Run on Debian 12/13 or Ubuntu, as root:      sudo bash build.sh
#  Result: nightOS-amd64.iso  (live + installer, boots from USB/DVD, BIOS + UEFI)
#
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

[ "$(id -u)" -eq 0 ] || { echo "Please run as root:  sudo bash build.sh"; exit 1; }
for f in nightos-installer dialogrc splash.png grub-bg.png; do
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

# ---- second safety net: replace live-build's own boot picture and texts (the Debian hard-hat screen)
if [ -d /usr/share/live/build/bootloaders ]; then
    mkdir -p $C/bootloaders
    cp -a /usr/share/live/build/bootloaders/. $C/bootloaders/
    for d in isolinux syslinux syslinux_common grub-pc grub-efi grub; do
        if [ -f "$C/bootloaders/$d/splash.png" ]; then cp "$SRC/splash.png" "$C/bootloaders/$d/splash.png"; fi
    done
    find $C/bootloaders -type f \( -name '*.cfg' -o -name '*.in' \) \
        -exec sed -i 's/Debian GNU\/Linux/nightOS/g; s/Debian Live/nightOS/g; s/Live system/Start nightOS/g' {} + || true
fi

# ---- nightOS boot screens: logo on the left, "Start / Shell / Reboot" on the right
# (BIOS = syslinux menu, UEFI = GRUB theme). A binary hook writes them with the real kernel names.
BOOT=$C/nightos-boot
mkdir -p "$BOOT"
cp "$SRC/splash.png" "$BOOT/splash.png"
cp "$SRC/grub-bg.png" "$BOOT/grub-bg.png"
echo 'iVBORw0KGgoAAAANSUhEUgAAAAYAAAAGCAIAAABvrngfAAAAFElEQVR42mM0sWpgQAVMDBiAmkIAavIA+rRAgsIAAAAASUVORK5CYII=' | base64 -d > "$BOOT/select.png"

w "$BOOT/isolinux.cfg.in" <<'EOF'
UI vesamenu.c32
DEFAULT start
PROMPT 0
TIMEOUT 300
NOESCAPE 0
MENU TITLE nightOS  build @B@
MENU BACKGROUND splash.png
MENU RESOLUTION 800 600
MENU MARGIN 2
MENU WIDTH 30
MENU HSHIFT 20
MENU VSHIFT 12
MENU ROWS 5
MENU TABMSGROW 20
MENU TABMSG Up/Down: move   Enter: select
MENU COLOR screen      0 #ffffffff #00000000 none
MENU COLOR border      0 #00000000 #00000000 none
MENU COLOR title       0 #ffffffff #00000000 none
MENU COLOR unsel       0 #ffaaaacc #00000000 none
MENU COLOR hotkey      0 #ffffffff #00000000 none
MENU COLOR sel         0 #ff000000 #ffffffff all
MENU COLOR hotsel      0 #ff000000 #ffffffff all
MENU COLOR tabmsg      0 #ff888899 #00000000 none
MENU COLOR cmdline     0 #ffffffff #00000000 none
MENU COLOR timeout_msg 0 #ff888899 #00000000 none
MENU COLOR timeout     0 #ffffffff #00000000 none

LABEL start
  MENU LABEL ^Start
  MENU DEFAULT
  LINUX @K@
  INITRD @I@
  APPEND boot=live components quiet loglevel=3 noautologin hostname=nightos-live

LABEL shell
  MENU LABEL S^hell
  LINUX @K@
  INITRD @I@
  APPEND boot=live components quiet loglevel=3 noautologin hostname=nightos-live nightos=shell

LABEL reboot
  MENU LABEL ^Reboot
  COM32 reboot.c32
EOF

w "$BOOT/grub.cfg.in" <<'EOF'
search --no-floppy --set=root --file @K@
set default=0
set timeout=30
insmod all_video
insmod gfxterm
insmod png
set gfxmode=1280x720,1024x768,auto
loadfont /boot/grub/theme/unicode.pf2
terminal_output gfxterm
set theme=/boot/grub/theme/theme.txt

menuentry "Start" {
    linux @K@ boot=live components quiet loglevel=3 noautologin hostname=nightos-live
    initrd @I@
}
menuentry "Shell" {
    linux @K@ boot=live components quiet loglevel=3 noautologin hostname=nightos-live nightos=shell
    initrd @I@
}
menuentry "Reboot" {
    reboot
}
EOF

w "$BOOT/theme.txt" <<'EOF'
desktop-image: "background.png"
desktop-color: "#000000"
title-text: "nightOS  build @B@"
title-font: "Unifont Regular 16"
title-color: "#9aa0c8"
message-font: "Unifont Regular 16"
terminal-font: "Unifont Regular 16"

+ boot_menu {
  left = 54%
  top = 32%
  width = 38%
  height = 40%
  item_font = "Unifont Regular 16"
  selected_item_font = "Unifont Regular 16"
  item_color = "#9aa0c8"
  selected_item_color = "#ffffff"
  item_height = 36
  item_padding = 12
  item_spacing = 8
  icon_width = 0
  icon_height = 0
  item_icon_space = 0
  selected_item_pixmap_style = "select_*.png"
  scrollbar = false
}
EOF

w $C/hooks/live/0900-nightos-boot.hook.binary <<'EOF'
#!/bin/sh
# nightOS boot screens. Runs on the build host, in the binary stage.
set -e
if [ -d binary/live ]; then cd binary; fi
T=../config/nightos-boot
K=$(ls live/vmlinuz* 2>/dev/null | sort -V | tail -n1 || true)
I=$(ls live/initrd.img* 2>/dev/null | sort -V | tail -n1 || true)
if [ -z "$K" ] || [ -z "$I" ]; then
    echo "nightOS boot: kernel/initrd not found, keeping the default boot menu"
    exit 0
fi
K=/$K; I=/$I
B=${BUILD_ID:-dev}
fill() { sed "s|@K@|$K|g; s|@I@|$I|g; s|@B@|$B|g" "$1" > "$2"; }

# BIOS (syslinux)
if [ -d isolinux ]; then
    fill $T/isolinux.cfg.in isolinux/isolinux.cfg
    cp $T/splash.png isolinux/splash.png
    for m in vesamenu.c32 libcom32.c32 libutil.c32 ldlinux.c32 reboot.c32; do
        if [ ! -f isolinux/$m ] && [ -f /usr/lib/syslinux/modules/bios/$m ]; then
            cp /usr/lib/syslinux/modules/bios/$m isolinux/
        fi
    done
fi

# UEFI (GRUB)
mkdir -p boot/grub/theme
fill $T/grub.cfg.in boot/grub/grub.cfg
cp $T/grub-bg.png boot/grub/theme/background.png
fill $T/theme.txt boot/grub/theme/theme.txt
for p in c n ne e se s sw w nw; do cp $T/select.png boot/grub/theme/select_$p.png; done
if [ -f /usr/share/grub/unicode.pf2 ]; then cp /usr/share/grub/unicode.pf2 boot/grub/theme/unicode.pf2; fi
exit 0
EOF
chmod +x $C/hooks/live/0900-nightos-boot.hook.binary

export BUILD_ID=$(date -u +%Y%m%d-%H%M)
echo "==> Building the ISO (downloads ~1-2 GB, takes 10-40 minutes)..."
lb build 2>&1 | tee ../build.log

ISO=$(ls -1 *.iso | head -n1)
mv "$ISO" ../nightOS-amd64.iso
cd ..

# ---- put the nightOS boot screens directly on the finished ISO.
# This does not depend on live-build internals, so Debian's default screen cannot win.
echo "==> Applying the nightOS boot screens (build $BUILD_ID)..."
ST=$(mktemp -d)
mkdir -p "$ST/binary/live" "$ST/binary/isolinux" "$ST/config"
cp -a build/config/nightos-boot "$ST/config/"
for f in build/binary/live/vmlinuz* build/binary/live/initrd.img*; do
    if [ -e "$f" ]; then touch "$ST/binary/live/$(basename "$f")"; fi
done
(cd "$ST" && BUILD_ID="$BUILD_ID" sh "$SRC/build/config/hooks/live/0900-nightos-boot.hook.binary")
XARGS=(-overwrite on -mkdir /boot/grub/theme)
for f in "$ST"/binary/isolinux/*; do XARGS+=(-map "$f" "/isolinux/$(basename "$f")"); done
XARGS+=(-map "$ST/binary/boot/grub/grub.cfg" /boot/grub/grub.cfg)
for f in "$ST"/binary/boot/grub/theme/*; do XARGS+=(-map "$f" "/boot/grub/theme/$(basename "$f")"); done
if xorriso -indev nightOS-amd64.iso -outdev nightOS-amd64.new.iso -boot_image any replay "${XARGS[@]}" -commit; then
    mv nightOS-amd64.new.iso nightOS-amd64.iso
    echo "Boot screens applied."
else
    rm -f nightOS-amd64.new.iso
    echo "WARNING: could not apply the nightOS boot screens; the ISO keeps the default boot menu."
fi
sha256sum nightOS-amd64.iso | tee nightOS-amd64.iso.sha256
echo
echo "Done: $(pwd)/nightOS-amd64.iso"
echo "USB:  sudo dd if=nightOS-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync   (or Rufus in DD mode)"
