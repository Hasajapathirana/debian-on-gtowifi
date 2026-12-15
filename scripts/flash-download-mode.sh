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

echo "[*] Flashing lk2nd (BOOT), Debian /boot (CACHE), and Debian / (USERDATA) via Download Mode..."
sudo heimdall flash \
    --BOOT "$LK2ND" \
    --CACHE "$CACHE" \
    --USERDATA "$USERDATA"

echo "[+] Done! Tablet will reboot directly into lk2nd -> Debian 13 (Trixie)."
