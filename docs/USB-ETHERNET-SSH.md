# USB Ethernet, SSH & Networking Guide

Because the SM-T290 uses micro-USB and many users do not have a USB OTG adapter or external keyboard, this port configures **USB CDC-ECM Ethernet + DHCP + SSH** out of the box.

---

## 1. Connecting via USB Ethernet & SSH
1. Connect the tablet to your Linux/macOS host using a standard micro-USB data cable.
2. The tablet's `gtowifi-usb-gadget.service` runs `/usr/local/sbin/gtowifi-usb-gadget.sh`:
   - Creates a USB CDC-ECM gadget on `ci_hdrc.0` (`1d6b:0104`).
   - Assigns static IP **`172.16.42.1/24`** to `usb0`.
   - Runs `udhcpd` on `usb0` (serving `172.16.42.2` – `172.16.42.20` to your PC).
   - NetworkManager ignores `usb0` (`/etc/NetworkManager/conf.d/99-unmanaged-usb0.conf`) so it never tears down the USB link.
3. On your host PC, wait ~2 seconds for the new USB Ethernet interface (e.g. `enx02002534be02`) to receive an IP, then SSH in:
   ```bash
   ssh debian@172.16.42.1
   # or: ssh root@172.16.42.1
   ```
   - **Default password:** `debian` (both `debian` and `root`; `debian` has passwordless `sudo`).

---

## 2. Connecting to Wi-Fi
Wi-Fi (`wcn36xx` → `wlan0`) is managed by NetworkManager.
- **GUI:** Click the NetworkManager tray icon in the top-right XFCE panel and use `onboard` to type your passphrase.
- **CLI (over SSH):**
  ```bash
  nmcli dev wifi list
  nmcli dev wifi connect "YOUR_SSID" password "YOUR_PASSWORD"
  ```
- **Hidden SSID:**
  ```bash
  nmcli con add type wifi ifname wlan0 con-name "YOUR_SSID" ssid "YOUR_SSID" \
    wifi-sec.key-mgmt wpa-psk wifi-sec.psk "YOUR_PASSWORD" \
    802-11-wireless.hidden yes connection.autoconnect yes
  nmcli con up "YOUR_SSID"
  ```
- Power-save is disabled by default in `/etc/NetworkManager/conf.d/99-wifi-powersave-off.conf` (`wifi.powersave = 2`) for stable latency.

---

## 3. Sharing Internet from Host PC over USB (Optional)
If you want the tablet to access the internet through your PC's Wi-Fi/Ethernet without connecting the tablet to Wi-Fi:
On your **host PC**:
```bash
sudo sysctl -w net.ipv4.ip_forward=1
sudo iptables -t nat -A POSTROUTING -s 172.16.42.0/24 -j MASQUERADE
```
On the **tablet**:
```bash
sudo ip route replace default via 172.16.42.5 dev usb0   # replace .5 with your host's usb IP
echo "nameserver 1.1.1.1" | sudo tee /etc/resolv.conf
```
