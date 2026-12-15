#!/bin/sh
set -eu

# Mount configfs if not already mounted
mountpoint -q /sys/kernel/config || mount -t configfs none /sys/kernel/config

# Wait up to 15s for UDC
UDC=""
for _ in $(seq 1 30); do
    UDC=$(ls /sys/class/udc 2>/dev/null | head -n 1 || true)
    [ -n "$UDC" ] && break
    sleep 0.5
done

if [ -z "$UDC" ]; then
    echo "gtowifi-usb-gadget: No UDC found" >&2
    exit 1
fi

G=/sys/kernel/config/usb_gadget/g1
if [ ! -d "$G" ]; then
    mkdir -p "$G"
    echo 0x1d6b > "$G/idVendor"
    echo 0x0104 > "$G/idProduct"
    echo 0x0100 > "$G/bcdDevice"
    echo 0x0200 > "$G/bcdUSB"

    mkdir -p "$G/strings/0x409"
    echo "R9WNC0WQZMJ" > "$G/strings/0x409/serialnumber"
    echo "Samsung" > "$G/strings/0x409/manufacturer"
    echo "SM-T290 Debian Linux" > "$G/strings/0x409/product"

    mkdir -p "$G/configs/c.1/strings/0x409"
    echo "CDC ECM USB Ethernet" > "$G/configs/c.1/strings/0x409/configuration"
    echo 500 > "$G/configs/c.1/MaxPower"

    mkdir -p "$G/functions/ecm.usb0"
    echo "02:00:25:34:be:01" > "$G/functions/ecm.usb0/dev_addr"
    echo "02:00:25:34:be:02" > "$G/functions/ecm.usb0/host_addr"
    ln -s "$G/functions/ecm.usb0" "$G/configs/c.1/"
fi

# Bind UDC if not already bound
if [ -z "$(cat "$G/UDC" 2>/dev/null || true)" ]; then
    echo "$UDC" > "$G/UDC"
fi

# Wait for usb0 netdev
for _ in $(seq 1 20); do
    ip link show usb0 >/dev/null 2>&1 && break
    sleep 0.25
done

ip addr flush dev usb0 2>/dev/null || true
ip addr add 172.16.42.1/24 dev usb0
ip link set usb0 up

mkdir -p /var/lib/misc
touch /var/lib/misc/gtowifi-udhcpd.leases
pkill -f "udhcpd.*gtowifi-udhcpd.conf" 2>/dev/null || true
exec /usr/sbin/udhcpd -f /etc/gtowifi-udhcpd.conf
