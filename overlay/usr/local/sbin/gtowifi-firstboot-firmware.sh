#!/bin/sh
# Automatically extract proprietary Qualcomm firmware from this tablet's own
# eMMC partitions (apnhlos, modem, persist) on first boot.
set -e

FW="/usr/lib/firmware"
[ -f "$FW/wcnss.mdt" ] && [ -f "$FW/adsp.mdt" ] && [ -f "$FW/wlan/prima/WCNSS_qcom_wlan_nv.bin" ] && exit 0

find_part() {
    name="$1"
    for p in /dev/disk/by-partlabel/*; do
        base="$(basename "$p" | tr '[:upper:]' '[:lower:]')"
        if [ "$base" = "$name" ]; then
            echo "$p"
            return 0
        fi
    done
    return 1
}

mkdir -p "$FW/wlan/prima" "$FW/qcom/venus-4.4" "$FW/qcom/sensors"
MNT="$(mktemp -d)"
cleanup() {
    umount "$MNT" 2>/dev/null || true
    rmdir "$MNT" 2>/dev/null || true
}
trap cleanup EXIT

if PART="$(find_part apnhlos)"; then
    mount -o ro "$PART" "$MNT"
    for f in "$MNT"/image/wcnss.* "$MNT"/image/adsp.* "$MNT"/image/venus.*; do
        [ -e "$f" ] && cp -a "$f" "$FW/"
    done
    for f in "$MNT"/image/venus.*; do
        [ -e "$f" ] && cp -a "$f" "$FW/qcom/venus-4.4/"
    done
    umount "$MNT"
fi

if PART="$(find_part modem)"; then
    mount -o ro "$PART" "$MNT"
    for f in "$MNT"/image/mba.mbn "$MNT"/image/modem.*; do
        [ -e "$f" ] && cp -a "$f" "$FW/"
    done
    umount "$MNT"
fi

if PART="$(find_part persist)"; then
    mount -o ro "$PART" "$MNT"
    [ -f "$MNT/WCNSS_qcom_wlan_nv.bin" ] && cp -a "$MNT/WCNSS_qcom_wlan_nv.bin" "$FW/wlan/prima/"
    [ -f "$MNT/WCNSS_wlan_dictionary.dat" ] && cp -a "$MNT/WCNSS_wlan_dictionary.dat" "$FW/wlan/prima/"
    if [ -f "$MNT/sensors/sns.reg" ]; then
        cp -a "$MNT/sensors/sns.reg" "$FW/qcom/sensors/sns.reg"
        ln -sf sns.reg "$FW/qcom/sensors/sns.reg-samsung,gtowifi"
    fi
    umount "$MNT"
fi

# Start any remoteprocs that failed to load before firmware was extracted
for rp in /sys/class/remoteproc/remoteproc*; do
    [ -e "$rp/state" ] || continue
    if [ "$(cat "$rp/state" 2>/dev/null)" = "offline" ]; then
        echo start > "$rp/state" 2>/dev/null || true
    fi
done
udevadm trigger --action=add --subsystem-match=platform --subsystem-match=rpmsg 2>/dev/null || true
