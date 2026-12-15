#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
LINUX_DIR="${LINUX_DIR:-$BUILD_DIR/linux}"
KBUILD_DIR="$BUILD_DIR/kernel-out"
MOD_DIR="$BUILD_DIR/kernel-modules"
BRANCH="gtowifi/android-7.2.8-r21"
JOBS="${JOBS:-$(nproc)}"

mkdir -p "$BUILD_DIR"

if [ ! -d "$LINUX_DIR/.git" ]; then
    echo "[*] Cloning yarons/linux_msm89x7 ($BRANCH)..."
    git clone --depth 50 --single-branch -b "$BRANCH" https://github.com/yarons/linux_msm89x7.git "$LINUX_DIR"
fi

cd "$LINUX_DIR"
if [ ! -f ".gtowifi_patched" ]; then
    echo "[*] Applying SM-T290 (JD9367 TXD + ramoops + venus + s2idle QoS) patches..."
    cp "$ROOT_DIR/kernel/patches/panel-samsung-gtowifi-jd9367-txd.c" \
       drivers/gpu/drm/panel/msm89x7-generated/panel-samsung-gtowifi-jd9367-txd.c
    git apply "$ROOT_DIR/kernel/patches/0001-drm-panel-add-samsung-gtowifi-jd9367-txd.patch"
    git apply "$ROOT_DIR/kernel/patches/0002-arm64-dts-qcom-sdm429-samsung-gtowifi-jd9367-ramoops-venus.patch"
    git apply "$ROOT_DIR/kernel/patches/0003-PM-QoS-gtowifi-hold-2000us-runtime-cpu-latency.patch"
    cp "$ROOT_DIR/kernel/configs/gtowifi_debian.config" arch/arm64/configs/gtowifi_debian.config
    touch .gtowifi_patched
fi

echo "[*] Configuring kernel..."
mkdir -p "$KBUILD_DIR"
make -C "$LINUX_DIR" O="$KBUILD_DIR" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
    msm8916_defconfig pmos.config gtowifi_debian.config

echo "[*] Building Image, DTB, and modules (-j$JOBS)..."
make -C "$LINUX_DIR" O="$KBUILD_DIR" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
    -j"$JOBS" Image Image.gz qcom/sdm429-samsung-gtowifi.dtb modules

rm -rf "$MOD_DIR"
mkdir -p "$MOD_DIR"
make -C "$LINUX_DIR" O="$KBUILD_DIR" ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
    INSTALL_MOD_PATH="$MOD_DIR" INSTALL_MOD_STRIP=1 modules_install

echo "[+] Kernel build complete:"
echo "    Image: $KBUILD_DIR/arch/arm64/boot/Image"
echo "    DTB:   $KBUILD_DIR/arch/arm64/boot/dts/qcom/sdm429-samsung-gtowifi.dtb"
echo "    Mods:  $MOD_DIR/lib/modules"
