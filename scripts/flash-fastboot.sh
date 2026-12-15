#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${1:-$ROOT_DIR/out}"

FLAVOR="${FLAVOR:-xfce}"
CACHE="$OUT_DIR/debian-boot-cache.img"
USERDATA="$OUT_DIR/debian-rootfs-${FLAVOR}.simg"

for f in "$CACHE" "$USERDATA"; do
    [ -f "$f" ] || { echo "Missing image: $f"; exit 1; }
done

echo "[*] Checking for SM-T290 in lk2nd fastboot mode..."
fastboot devices | grep -q fastboot || { echo "No device in lk2nd fastboot mode"; exit 1; }

echo "[*] Flashing Debian /boot (cache) and Debian / (userdata)..."
fastboot flash cache "$CACHE"
fastboot flash userdata "$USERDATA"

echo "[*] Rebooting into Debian 13 (Trixie)..."
fastboot reboot
