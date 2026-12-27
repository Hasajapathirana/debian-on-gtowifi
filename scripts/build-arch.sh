#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
OUT_DIR="$ROOT_DIR/out"
ROOTFS="$BUILD_DIR/arch-rootfs"
KBUILD_DIR="${KBUILD_DIR:-$BUILD_DIR/kernel-out}"
MOD_DIR="${MOD_DIR:-$BUILD_DIR/kernel-modules}"
FW_DIR="${FW_DIR:-$BUILD_DIR/firmware}"
RELEASE_COMPRESS="${RELEASE_COMPRESS:-0}"
RAW_SIZE=6000M
SUFFIX=-phosh


LK2ND_URL="https://github.com/msm8916-mainline/lk2nd/releases/download/23.1/lk2nd-msm8952.img"
echo "[*] Building Arch ARM64 flavor: Phosh"

[ -f "$KBUILD_DIR/arch/arm64/boot/Image" ] || { echo "Run scripts/build-kernel.sh first"; exit 1; }
if [ ! -d "$FW_DIR/wlan/prima" ]; then
    if [ "${ALLOW_NO_FW:-0}" = "1" ]; then
        echo "[!] WARNING: Building without proprietary Qualcomm firmware (ALLOW_NO_FW=1)"
        mkdir -p "$FW_DIR"
    else
        echo "Run scripts/extract-firmware.sh first (or set ALLOW_NO_FW=1)"
        exit 1
    fi
fi

mkdir -p "$OUT_DIR" "$BUILD_DIR"

if [ ! -f "$OUT_DIR/lk2nd-msm8952.img" ]; then
    echo "[*] Downloading lk2nd-msm8952.img..."
    curl -fL "$LK2ND_URL" -o "$OUT_DIR/lk2nd-msm8952.img"
fi

echo "[*] Bootstrapping Arch ARM64 rootfs..."
sudo rm -rf "$ROOTFS"
sudo mkdir -p "$ROOTFS"
curl -L -o ArchLinuxARM-aarch64-latest.tar.gz http://os.archlinuxarm.org/os/ArchLinuxARM-aarch64-latest.tar.gz
sudo bsdtar --numeric-owner -xpf ArchLinuxARM-aarch64-latest.tar.gz -C "$ROOTFS"
KVER="$(ls "$MOD_DIR/lib/modules/")"
echo "[*] Installing kernel modules ($KVER) & extracted Qualcomm firmware..."
sudo mkdir -p "$ROOTFS/usr/lib/modules" "$ROOTFS/usr/lib/firmware"
sudo cp -a "$MOD_DIR/lib/modules/$KVER" "$ROOTFS/usr/lib/modules/"
sudo rm -rf "$ROOTFS/usr/lib/modules/$KVER/build" "$ROOTFS/usr/lib/modules/$KVER/source"
if [ -n "$(ls -A "$FW_DIR" 2>/dev/null)" ]; then
    sudo cp -a "$FW_DIR/"* "$ROOTFS/usr/lib/firmware/"
fi

echo "[*] Applying gtowifi system overlay..."
sudo cp -rP --no-preserve=ownership "$ROOT_DIR/overlay/"* "$ROOTFS/"
sudo chmod 755 "$ROOTFS/usr/local/sbin/gtowifi-usb-gadget.sh" \
               "$ROOTFS/usr/local/sbin/gtowifi-firstboot-firmware.sh" \
               "$ROOTFS/usr/local/bin/gtowifi-touch-sync" \
               "$ROOTFS/usr/local/bin/rotate-screen" \
               "$ROOTFS/usr/local/bin/gtowifi-vol"
sudo mount --bind "$ROOTFS" "$ROOTFS"
trap 'sudo umount -R "$ROOTFS" 2>/dev/null || true' EXIT
echo "[*] Configuring Arch Linux users, locales, SSH, and systemd services..."
sudo arch-chroot "$ROOTFS" /bin/bash -euxc "
sed -i 's/^#DisableSandboxFilesystem/DisableSandboxFilesystem/; s/^#DisableSandboxSyscalls/DisableSandboxSyscalls/' /etc/pacman.conf
pacman-key --init
pacman-key --populate archlinuxarm
pacman -Syu --noconfirm
pacman -S --needed --noconfirm systemd dbus kmod sudo glibc tzdata ca-certificates openssh networkmanager wpa_supplicant wireless_tools wireless-regdb iw bluez zram-generator e2fsprogs parted iproute2 iputils curl wget nano htop evtest usbutils i2c-tools alsa-utils alsa-ucm-conf pipewire pipewire-pulse pipewire-alsa wireplumber polkit fastfetch
echo 'sm-t290' > /etc/hostname
cat > /etc/hosts << 'EOF'
127.0.0.1 localhost
127.0.1.1 sm-t290
::1       localhost ip6-localhost ip6-loopback
EOF
ln -sf /usr/share/zoneinfo/UTC /etc/localtime
sed -i 's/^#en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
cat > /etc/locale.conf << 'EOF'
LANG=en_US.UTF-8
EOF
echo 'root:arch' | chpasswd
if ! id -u arch >/dev/null 2>&1; then
    useradd -m -s /bin/bash -G wheel,audio,video,render,input arch
fi
echo 'arch:arch' | chpasswd
chown -R arch:arch /home/arch
mkdir -p /etc/sudoers.d
echo 'arch ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/90-arch-nopasswd
chmod 440 /etc/sudoers.d/90-arch-nopasswd
sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers
[ -f /etc/ssh/ssh_host_ed25519_key ] || ssh-keygen -A
pacman -R --noconfirm linux-aarch64
systemctl enable gtowifi-usb-gadget.service
systemctl enable gtowifi-firstboot-firmware.service
systemctl enable gtowifi-resize-root.service
systemctl enable sshd.service
systemctl enable NetworkManager.service
systemctl enable bluetooth.service
systemctl enable systemd-timesyncd.service
systemctl enable zramswap.service 2>/dev/null || true
pacman -S --needed phosh phoc squeekboard mesa mesa-utils ttf-dejavu gnome-console kbd linux-firmware-qcom gnome-control-center gdm --noconfirm
systemctl enable gdm"
sudo umount -R "$ROOTFS"
trap - EXIT
sudo ln -sf /run/NetworkManager/resolv.conf "$ROOTFS/etc/resolv.conf"
echo "[*] Building /boot (ext2 cache image for lk2nd extlinux)..."
BOOT_TREE="$BUILD_DIR/boot-tree"
rm -rf "$BOOT_TREE"
mkdir -p "$BOOT_TREE/extlinux" "$BOOT_TREE/dtbs"
cp "$KBUILD_DIR/arch/arm64/boot/Image" "$BOOT_TREE/Image"
cp "$KBUILD_DIR/arch/arm64/boot/dts/qcom/sdm429-samsung-gtowifi.dtb" "$BOOT_TREE/dtbs/sdm429-samsung-gtowifi.dtb"
cat > "$BOOT_TREE/extlinux/extlinux.conf" << 'EOF'
TIMEOUT 10
DEFAULT arch

LABEL arch
    MENU LABEL Arch Mainline Linux 7.2.8-gtowifi
    LINUX /Image
    FDT /dtbs/sdm429-samsung-gtowifi.dtb
    APPEND root=/dev/mmcblk0p69 rootfstype=ext4 rw rootwait console=tty0 loglevel=4 systemd.show_status=true clk_ignore_unused pd_ignore_unused
EOF

ROOTFS_SIMG="$OUT_DIR/arch-rootfs${SUFFIX}.simg"
ODIN_TAR="$OUT_DIR/gtowifi-arch${SUFFIX}-odin.tar"

rm -f "$OUT_DIR/arch-boot-cache.img" "$ROOTFS_SIMG" "$ODIN_TAR"
RAW_BOOT="$BUILD_DIR/arch-boot-cache.raw"
rm -f "$RAW_BOOT"
truncate -s 128M "$RAW_BOOT"
/usr/sbin/mkfs.ext2 -q -L arch-boot -d "$BOOT_TREE" "$RAW_BOOT"
img2simg "$RAW_BOOT" "$OUT_DIR/arch-boot-cache.img"
rm -f "$RAW_BOOT"

echo "[*] Building sparse ext4 rootfs image (Phosh, $RAW_SIZE)..."
RAW_IMG="$BUILD_DIR/arch-rootfs.raw"
rm -f "$RAW_IMG"
truncate -s "$RAW_SIZE" "$RAW_IMG"
sudo /usr/sbin/mkfs.ext4 -q -L arch-root -O ^metadata_csum_seed -d "$ROOTFS" "$RAW_IMG"
img2simg "$RAW_IMG" "$ROOTFS_SIMG"
rm -f "$RAW_IMG"

echo "[*] Creating Odin-compatible tar archive (boot.img + cache.img + userdata.img)..."
ODIN_STAGE="$BUILD_DIR/odin-stage"
rm -rf "$ODIN_STAGE"
mkdir -p "$ODIN_STAGE"
ln -f "$OUT_DIR/lk2nd-msm8952.img" "$ODIN_STAGE/boot.img"
ln -f "$OUT_DIR/arch-boot-cache.img" "$ODIN_STAGE/cache.img"
ln -f "$ROOTFS_SIMG" "$ODIN_STAGE/userdata.img"
tar -cf "$ODIN_TAR" -C "$ODIN_STAGE" boot.img cache.img userdata.img
rm -rf "$ODIN_STAGE"

if [ "$RELEASE_COMPRESS" = "1" ]; then
    echo "[*] Compressing release artifacts with xz -T0..."
    xz -T0 -k -f "$OUT_DIR/arch-boot-cache.img"
    xz -T0 -9e -v -k -f "$ROOTFS_SIMG"
    xz -T0 -k -f "$ODIN_TAR"
    (
        cd "$OUT_DIR"
        sha256sum lk2nd-msm8952.img \
                  arch-boot-cache.img.xz \
                  "$(basename "$ROOTFS_SIMG").xz" \
                  "$(basename "$ODIN_TAR").xz" > "SHA256SUMS${SUFFIX}.txt"
    )
fi

ls -lh "$OUT_DIR"
