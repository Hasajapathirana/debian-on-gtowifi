#!/usr/bin/env bash
set -euo pipefail

# Extract proprietary Qualcomm firmware blobs from your own SM-T290 (gtowifi)
# Supports either:
#   1) A directory containing raw partition images (apnhlos.img, modem.img, persist.img)
#   2) Live device in lk2nd fastboot mode (uses `fastboot fetch`)

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DUMP_DIR="${1:-$ROOT_DIR/build/firmware-dump}"
OUT_DIR="$ROOT_DIR/build/firmware"

mkdir -p "$DUMP_DIR" "$OUT_DIR/wlan/prima" "$OUT_DIR/qcom/venus-4.4" "$OUT_DIR/qcom/sensors"

if [ ! -f "$DUMP_DIR/apnhlos.img" ] || [ ! -f "$DUMP_DIR/modem.img" ] || [ ! -f "$DUMP_DIR/persist.img" ]; then
    echo "[*] Partition dumps not found in $DUMP_DIR. Fetching via lk2nd fastboot..."
    command -v fastboot >/dev/null || { echo "fastboot not found"; exit 1; }
    fastboot devices | grep -q fastboot || { echo "No device in lk2nd fastboot mode"; exit 1; }
    [ -f "$DUMP_DIR/apnhlos.img" ] || fastboot fetch apnhlos "$DUMP_DIR/apnhlos.img"
    [ -f "$DUMP_DIR/modem.img" ]   || fastboot fetch modem   "$DUMP_DIR/modem.img"
    [ -f "$DUMP_DIR/persist.img" ] || fastboot fetch persist "$DUMP_DIR/persist.img"
fi

TMP_EX="$(mktemp -d)"
trap 'rm -rf "$TMP_EX"' EXIT
mkdir -p "$TMP_EX/apnhlos" "$TMP_EX/modem"

echo "[*] Extracting FAT16 apnhlos & modem images..."
LC_ALL=C mcopy -s -n -i "$DUMP_DIR/apnhlos.img" ::/* "$TMP_EX/apnhlos/"
LC_ALL=C mcopy -s -n -i "$DUMP_DIR/modem.img"   ::/* "$TMP_EX/modem/"

echo "[*] Copying WCNSS, ADSP, Venus, and Modem firmware..."
cp -a "$TMP_EX"/apnhlos/image/wcnss.* "$OUT_DIR/"
cp -a "$TMP_EX"/apnhlos/image/adsp.*  "$OUT_DIR/"
cp -a "$TMP_EX"/apnhlos/image/venus.* "$OUT_DIR/"
cp -a "$TMP_EX"/apnhlos/image/venus.* "$OUT_DIR/qcom/venus-4.4/"
cp -a "$TMP_EX"/modem/image/mba.mbn   "$OUT_DIR/"
cp -a "$TMP_EX"/modem/image/modem.*   "$OUT_DIR/"

echo "[*] Extracting WCNSS NV and sensor calibration (sns.reg) from persist..."
DEBUGFS="$(command -v debugfs || echo /usr/sbin/debugfs)"
"$DEBUGFS" -R "dump WCNSS_qcom_wlan_nv.bin $OUT_DIR/wlan/prima/WCNSS_qcom_wlan_nv.bin" "$DUMP_DIR/persist.img" >/dev/null
"$DEBUGFS" -R "dump WCNSS_wlan_dictionary.dat $OUT_DIR/wlan/prima/WCNSS_wlan_dictionary.dat" "$DUMP_DIR/persist.img" >/dev/null
"$DEBUGFS" -R "dump sensors/sns.reg $OUT_DIR/qcom/sensors/sns.reg" "$DUMP_DIR/persist.img" >/dev/null
ln -sf sns.reg "$OUT_DIR/qcom/sensors/sns.reg-samsung,gtowifi"

echo "[+] Firmware extracted cleanly to: $OUT_DIR"
