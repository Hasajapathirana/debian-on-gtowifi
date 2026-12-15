#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${1:-$ROOT_DIR/out}"

FLAVOR="${FLAVOR:-xfce}"
LK2ND="$OUT_DIR/lk2nd-msm8952.img"
CACHE="$OUT_DIR/debian-boot-cache.img"
USERDATA="$OUT_DIR/debian-rootfs-${FLAVOR}.simg"

for f in "$LK2ND" "$CACHE" "$USERDATA"; do
    [ -f "$f" ] || { echo "Missing image: $f"; exit 1; }
done

echo "[*] Checking for SM-T290 in Samsung Download Mode..."
sudo heimdall detect

echo "[*] Flashing lk2nd (BOOT) and Debian /boot (CACHE) via Download Mode..."
echo "[!] Note: Heimdall hits a ~30 MB Samsung Loke limit on large USERDATA images on SM-T290."
echo "    Use Odin3 on Windows for all-in-one .tar flashing, or flash USERDATA via lk2nd fastboot next."
sudo heimdall flash \
    --BOOT "$LK2ND" \
    --CACHE "$CACHE"

echo "[+] BOOT and CACHE flashed! Now hold Vol- as the tablet reboots to enter lk2nd fastboot,"
echo "    then run: fastboot flash userdata $USERDATA && fastboot reboot"
