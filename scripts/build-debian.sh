#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
OUT_DIR="$ROOT_DIR/out"
ROOTFS="$BUILD_DIR/debian-rootfs"
KBUILD_DIR="${KBUILD_DIR:-$BUILD_DIR/kernel-out}"
MOD_DIR="${MOD_DIR:-$BUILD_DIR/kernel-modules}"
FW_DIR="${FW_DIR:-$BUILD_DIR/firmware}"
RELEASE_COMPRESS="${RELEASE_COMPRESS:-0}"

LK2ND_URL="https://github.com/msm8916-mainline/lk2nd/releases/download/23.1/lk2nd-msm8952.img"
PACKAGES="systemd,systemd-sysv,dbus,udev,kmod,sudo,locales,tzdata,ca-certificates,openssh-server,network-manager,wpasupplicant,wireless-tools,wireless-regdb,iw,rfkill,bluez,udhcpd,zram-tools,e2fsprogs,parted,iproute2,iputils-ping,curl,wget,nano,htop,evtest,usbutils,i2c-tools,alsa-utils,alsa-ucm-conf,pipewire,pipewire-pulse,pipewire-alsa,wireplumber,firmware-qcom-soc,iio-sensor-proxy,polkitd,systemd-timesyncd,xserver-xorg-core,xserver-xorg-input-libinput,xinit,xinput,x11-xserver-utils,libgl1-mesa-dri,mesa-utils,xfce4-session,xfce4-panel,xfwm4,xfdesktop4,xfce4-settings,xfce4-terminal,xfce4-power-manager,xfce4-pulseaudio-plugin,thunar,lightdm,lightdm-gtk-greeter,network-manager-gnome,onboard,at-spi2-core,fonts-dejavu-core,adwaita-icon-theme,mousepad,fastfetch"

[ -f "$KBUILD_DIR/arch/arm64/boot/Image" ] || { echo "Run scripts/build-kernel.sh first"; exit 1; }
[ -d "$FW_DIR/wlan/prima" ] || { echo "Run scripts/extract-firmware.sh first"; exit 1; }

mkdir -p "$OUT_DIR" "$BUILD_DIR"

if [ ! -f "$OUT_DIR/lk2nd-msm8952.img" ]; then
    echo "[*] Downloading lk2nd-msm8952.img..."
    curl -fL "$LK2ND_URL" -o "$OUT_DIR/lk2nd-msm8952.img"
fi

echo "[*] Bootstrapping Debian 13 (Trixie) ARM64 rootfs..."
sudo rm -rf "$ROOTFS"
sudo mkdir -p "$ROOTFS"
sudo mmdebstrap \
    --architectures=arm64 \
    --components="main contrib non-free non-free-firmware" \
    --include="$PACKAGES" \
    trixie \
    "$ROOTFS" \
    http://deb.debian.org/debian

KVER="$(ls "$MOD_DIR/lib/modules/")"
echo "[*] Installing kernel modules ($KVER) & extracted Qualcomm firmware..."
sudo mkdir -p "$ROOTFS/usr/lib/modules" "$ROOTFS/usr/lib/firmware"
sudo cp -a "$MOD_DIR/lib/modules/$KVER" "$ROOTFS/usr/lib/modules/"
sudo rm -f "$ROOTFS/usr/lib/modules/$KVER/build" "$ROOTFS/usr/lib/modules/$KVER/source"
sudo cp -a "$FW_DIR/"* "$ROOTFS/usr/lib/firmware/"

echo "[*] Applying gtowifi system overlay..."
sudo cp -rP --no-preserve=ownership "$ROOT_DIR/overlay/"* "$ROOTFS/"
sudo chmod 755 "$ROOTFS/usr/local/sbin/gtowifi-usb-gadget.sh" \
               "$ROOTFS/usr/local/bin/gtowifi-touch-sync" \
               "$ROOTFS/usr/local/bin/rotate-screen" \
               "$ROOTFS/usr/local/bin/gtowifi-vol"

echo "[*] Configuring Debian users, locales, SSH, and systemd services..."
sudo chroot "$ROOTFS" /bin/bash -euxc "
echo 'sm-t290' > /etc/hostname
cat > /etc/hosts << 'EOF'
127.0.0.1 localhost
127.0.1.1 sm-t290
::1       localhost ip6-localhost ip6-loopback
EOF
cat > /etc/apt/sources.list << 'EOF'
deb http://deb.debian.org/debian trixie main contrib non-free non-free-firmware
deb http://deb.debian.org/debian trixie-updates main contrib non-free non-free-firmware
deb http://security.debian.org/debian-security trixie-security main contrib non-free non-free-firmware
EOF
ln -sf /usr/share/zoneinfo/UTC /etc/localtime
echo 'UTC' > /etc/timezone
sed -i 's/^# *en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen
update-locale LANG=en_US.UTF-8

echo 'root:debian' | chpasswd
if ! id -u debian >/dev/null 2>&1; then
    useradd -m -s /bin/bash -G sudo,audio,video,render,input,netdev,plugdev,bluetooth debian
fi
echo 'debian:debian' | chpasswd
chown -R debian:debian /home/debian
echo 'debian ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/90-debian-nopasswd
chmod 440 /etc/sudoers.d/90-debian-nopasswd
ln -sf /run/NetworkManager/resolv.conf /etc/resolv.conf

[ -f /etc/ssh/ssh_host_ed25519_key ] || ssh-keygen -A
depmod -a $KVER

systemctl enable gtowifi-usb-gadget.service
systemctl enable gtowifi-resize-root.service
systemctl enable ssh.service
systemctl enable NetworkManager.service
systemctl enable lightdm.service
systemctl enable zramswap.service
systemctl enable bluetooth.service
systemctl enable systemd-timesyncd.service
systemctl disable udhcpd.service || true
"

echo "[*] Building /boot (ext2 cache image for lk2nd extlinux)..."
BOOT_TREE="$BUILD_DIR/boot-tree"
rm -rf "$BOOT_TREE"
mkdir -p "$BOOT_TREE/extlinux" "$BOOT_TREE/dtbs"
cp "$KBUILD_DIR/arch/arm64/boot/Image" "$BOOT_TREE/Image"
cp "$KBUILD_DIR/arch/arm64/boot/dts/qcom/sdm429-samsung-gtowifi.dtb" "$BOOT_TREE/dtbs/sdm429-samsung-gtowifi.dtb"
cat > "$BOOT_TREE/extlinux/extlinux.conf" << 'EOF'
TIMEOUT 10
DEFAULT debian

LABEL debian
    MENU LABEL Debian 13 (Trixie) Mainline Linux 7.2.8-gtowifi
    LINUX /Image
    FDT /dtbs/sdm429-samsung-gtowifi.dtb
    APPEND root=/dev/mmcblk0p69 rootfstype=ext4 rw rootwait console=tty0 loglevel=4 systemd.show_status=true clk_ignore_unused pd_ignore_unused
EOF

rm -f "$OUT_DIR/debian-boot-cache.img" "$OUT_DIR/debian-rootfs.simg" "$OUT_DIR/gtowifi-debian-odin.tar"
truncate -s 128M "$OUT_DIR/debian-boot-cache.img"
/usr/sbin/mkfs.ext2 -q -L debian-boot -d "$BOOT_TREE" "$OUT_DIR/debian-boot-cache.img"

echo "[*] Building sparse ext4 rootfs image (for Fastboot & Heimdall/Odin)..."
RAW_IMG="$BUILD_DIR/debian-rootfs.raw"
rm -f "$RAW_IMG"
truncate -s 2300M "$RAW_IMG"
sudo /usr/sbin/mkfs.ext4 -q -L debian-root -O ^metadata_csum_seed -d "$ROOTFS" "$RAW_IMG"
img2simg "$RAW_IMG" "$OUT_DIR/debian-rootfs.simg"
rm -f "$RAW_IMG"

echo "[*] Creating Odin-compatible tar archive (boot.img + cache.img + userdata.img)..."
ODIN_STAGE="$BUILD_DIR/odin-stage"
rm -rf "$ODIN_STAGE"
mkdir -p "$ODIN_STAGE"
ln -f "$OUT_DIR/lk2nd-msm8952.img" "$ODIN_STAGE/boot.img"
ln -f "$OUT_DIR/debian-boot-cache.img" "$ODIN_STAGE/cache.img"
ln -f "$OUT_DIR/debian-rootfs.simg" "$ODIN_STAGE/userdata.img"
tar -cf "$OUT_DIR/gtowifi-debian-odin.tar" -C "$ODIN_STAGE" boot.img cache.img userdata.img
rm -rf "$ODIN_STAGE"

if [ "$RELEASE_COMPRESS" = "1" ]; then
    echo "[*] Compressing release artifacts with xz -T0..."
    xz -T0 -k -f "$OUT_DIR/debian-boot-cache.img"
    xz -T0 -k -f "$OUT_DIR/debian-rootfs.simg"
    xz -T0 -k -f "$OUT_DIR/gtowifi-debian-odin.tar"
    (
        cd "$OUT_DIR"
        sha256sum lk2nd-msm8952.img \
                  debian-boot-cache.img.xz \
                  debian-rootfs.simg.xz \
                  gtowifi-debian-odin.tar.xz > SHA256SUMS.txt
    )
fi

ls -lh "$OUT_DIR"
