# Debian 13 (Trixie) + Mainline Linux on Samsung Galaxy Tab A 8.0 (2019) — SM-T290 (`gtowifi`)

> **Türkçe rehber için:** [docs/README.tr.md](docs/README.tr.md)
>
> **Disclaimer:** Unlocking the bootloader and flashing custom bootloaders (`lk2nd`), kernels, or system images carries inherent risk — including permanent data loss, soft/hard bricks, or voided warranty. **Proceed entirely at your own risk.** The authors and contributors are not responsible for any damage to your device.

Pure **Debian GNU/Linux 13 (Trixie) ARM64** with **XFCE 4.20** running on **Mainline Linux 7.2.8** via `lk2nd` + `extlinux.conf` on the **Samsung Galaxy Tab A 8.0 (2019) Wi-Fi** (`SM-T290`, codename `gtowifi`, Qualcomm Snapdragon 429 / `SDM429`).

Includes a custom mainline DRM panel driver for the **`jd9367_wxga_video_txd`** display variant (extracted from stock DTBO), full hardware 3D acceleration, stereo audio via PipeWire + ALSA UCM2, hardware video decode/encode, accelerometer/sensors, USB CDC-ECM Ethernet + SSH out of the box, 4-way touchscreen rotation sync, and true `RPM vmin` deep suspend (`s2idle`).

## Screenshots

| XFCE 4.20 Desktop (1280×800 Landscape) | `fastfetch` & Freedreno OpenGL 3.1 |
| :---: | :---: |
| ![XFCE Desktop on SM-T290](docs/images/xfce-desktop.png) | ![fastfetch and OpenGL on SM-T290](docs/images/fastfetch.png) |
| **KDE Plasma 6.3 (Wayland, 1280×800)** | **KDE `fastfetch` & Freedreno OpenGL 3.1** |
| ![KDE Plasma Desktop on SM-T290](docs/images/kde-desktop.png) | ![KDE fastfetch and OpenGL on SM-T290](docs/images/kde-fastfetch.png) |

---

## Hardware Status

| Component | Status | Implementation / Notes |
|---|---|---|
| **SoC & CPU** | Working | Qualcomm SDM429 (4× Cortex-A53 @ 960 MHz – 2.02 GHz, `schedutil`) |
| **Display (`jd9367_wxga_video_txd`)** | Working | Custom mainline DRM driver [`panel-samsung-gtowifi-jd9367-txd.c`](kernel/patches/panel-samsung-gtowifi-jd9367-txd.c) (800×1280 / 1280×800 @ 60 Hz) + PWM backlight |
| **3D GPU** | Working | Adreno 504 via Mesa **Freedreno (`FD505`)** — OpenGL 3.1 / OpenGL ES 3.1 hardware accelerated |
| **Touchscreen** | Working | FocalTech `ft8201` (`edt-ft5x06`) + [`gtowifi-touch-sync`](overlay/usr/local/bin/gtowifi-touch-sync) 4-way auto-rotation matrix |
| **Wi-Fi (2.4 GHz)** | Working | `wcn36xx` (`wlan0`) + `WCNSS_qcom_wlan_nv.bin`, power-save disabled for low latency |
| **Bluetooth** | Working | `btqcomsmd` (`hci0`, BlueZ) |
| **Audio (Stereo Speakers & Jack)** | Working | QDSP6 ADSP + dual `aw87319` amps + custom [ALSA UCM2](overlay/usr/share/alsa/ucm2/Samsung/gtowifi/HiFi.conf) + PipeWire/WirePlumber |
| **Hardware Video (Venus)** | Working | `qcom-venus` (`/dev/video6` decoder: H.264/HEVC/VP8, `/dev/video7` encoder: H.264) |
| **Sensors (Accelerometer / Prox)** | Working | `qcom_smgr` (`qcom-smgr-accel`, `qcom-smgr-prox`) + `sns.reg` + `iio-sensor-proxy` |
| **Suspend & Power Management** | Working | `s2idle` with `cpuidle` + runtime `2000 µs` CPU QoS (`RPM vmin` deep sleep, short Power press = suspend) |
| **Battery & Charging** | Working | `pmi632-battery` + `pmi632-charger` (USB & AC charging, fuel gauge, thermal) |
| **USB Gadget Networking** | Working | Built-in USB CDC-ECM (`172.16.42.1/24`) + DHCP (`udhcpd`) + SSH — no OTG adapter required |
| **Storage & ZRAM** | Working | eMMC HS400 (~282 MB/s): `/boot` on `cache` (`mmcblk0p66`), `/` on `userdata` (`mmcblk0p69`, ~23 GB auto-resized) + 911 MiB LZ4 ZRAM |
| **Cameras** | Partial | `camss` + `gc8034` (rear) / `gc2375h` (front) capture via `libcamera` (`soft_simple` IPA / `gnome-snapshot`), but show a green tint due to missing sensor tuning files (`gc8034.yaml` / `gc2375h.yaml`) |

---

## Installation (Two Methods)

### Method 1: Prebuilt Release — One-Shot Download Mode (Odin / Heimdall)
No compiling required! Download the ready-to-flash images from the [**GitHub Releases**](https://github.com/Kerem4838/debian-on-gtowifi/releases/latest) page (for `jd9367_wxga_video_txd` units, with all fixes pre-installed):

- **Windows (Odin3 — Single File):**
  1. Download and extract `gtowifi-debian-xfce-odin.tar.xz` (or `-cli` / `-lxqt` / `-kde` / `-phosh` / `-gnome`) → `.tar` (contains `boot.img` [`lk2nd`], `cache.img` [`/boot`], and `userdata.img` [Debian rootfs]).
  2. Boot the unlocked tablet into **Samsung Download Mode** (**Vol+ + Vol-** + USB).
  3. Load `gtowifi-debian-xfce-odin.tar` in Odin3's **AP** slot and click **Start**.
- **Linux (Heimdall + `lk2nd` Fastboot — Recommended on Linux):**
  *(Heimdall hits a ~30 MB Samsung Loke transfer limit on large `USERDATA` images on SM-T290, so flash `BOOT` + `CACHE` in Download Mode, then `USERDATA` in `lk2nd` fastboot:)*
  ```bash
  xz -dk debian-boot-cache.img.xz debian-rootfs-xfce.simg.xz
  sudo heimdall flash --BOOT lk2nd-msm8952.img --CACHE debian-boot-cache.img
  # Hold Vol- while rebooting to enter lk2nd fastboot, then:
  fastboot flash userdata debian-rootfs-xfce.simg
  fastboot reboot
  ```
- **From `lk2nd` Fastboot (if `lk2nd` is already installed):**
  ```bash
  xz -dk debian-boot-cache.img.xz debian-rootfs-xfce.simg.xz
  fastboot flash cache debian-boot-cache.img
  fastboot flash userdata debian-rootfs-xfce.simg
  fastboot reboot
  ```

---

### Method 2: Build from Source

> **Note:** Proprietary Qualcomm firmware blobs (`wcnss.*`, `adsp.*`, `venus.*`, `mba.mbn`, `modem.*`, `WCNSS_qcom_wlan_nv.bin`, `sns.reg`) are **not** committed to this git repository. When building from source, you extract them directly from your own device.

#### 1. Host Prerequisites (Debian/Ubuntu x86_64)
```bash
sudo apt-get update
sudo apt-get install -y \
  gcc-aarch64-linux-gnu device-tree-compiler bc bison flex libssl-dev libelf-dev \
  kmod cpio zstd lz4 xz-utils mmdebstrap arch-test debian-archive-keyring \
  android-sdk-libsparse-utils mkbootimg parted dosfstools e2fsprogs mtools \
  make build-essential heimdall-flash adb fastboot curl git
```

#### 2. Extract Firmware, Build Kernel & Build Debian Images
```bash
git clone https://github.com/Kerem4838/debian-on-gtowifi.git
cd debian-on-gtowifi

# 1) Extract firmware from your tablet (in lk2nd fastboot mode, or pass a folder with apnhlos.img, modem.img, persist.img)
./scripts/extract-firmware.sh

# 2) Clone yarons/linux_msm89x7, apply SM-T290 patches, and compile Image + DTB + modules
./scripts/build-kernel.sh

# 3) Build Debian 13 (Trixie) rootfs, boot image, sparse userdata image, and Odin .tar
#    Optional FLAVOR: xfce (default, tested), cli (tested), lxqt / kde / phosh / gnome (untested)
./scripts/build-debian.sh
# Example: FLAVOR=lxqt ./scripts/build-debian.sh
```

#### 3. Flash to SM-T290
- **From Samsung Download Mode (Heimdall / Odin — flashes `lk2nd` + Debian in one shot):**
  ```bash
  ./scripts/flash-download-mode.sh
  ```
  *(Or flash `out/gtowifi-debian-xfce-odin.tar` in the `AP` slot using Odin on Windows.)*
- **From `lk2nd` Fastboot (if `lk2nd` is already installed):**
  ```bash
  ./scripts/flash-fastboot.sh
  ```

---

### Connect via USB Ethernet & SSH
Plug the tablet into your PC via USB (no OTG adapter needed). Your PC gets an IP in `172.16.42.0/24` automatically:
```bash
ssh debian@172.16.42.1
# Default password (both debian and root): debian
```

---

## Documentation
- **[Full Installation Guide (Bootloader Unlock → lk2nd → Download Mode / Fastboot)](docs/INSTALLATION.md)**
- **[USB Ethernet, SSH & Wi-Fi Guide](docs/USB-ETHERNET-SSH.md)**
- **[Hardware Fixes, Kernel Patches & ramoops Debugging](docs/HARDWARE-AND-FIXES.md)**
- **[Türkçe Kurulum ve Kullanım Rehberi](docs/README.tr.md)**
- **Sister Project (Void Linux / `runit`):** [**`Kerem4838/void-on-gtowifi`**](https://github.com/Kerem4838/void-on-gtowifi)

## Credits & Acknowledgments
- **Kerem ([`Kerem4838`](https://github.com/Kerem4838))** — Maintainer, hardware testing on SM-T290, `jd9367_wxga_video_txd` panel driver integration, userspace/hardware fixes (4-way touch sync, ALSA UCM2, PipeWire QDSP6, USB gadget, volume keys, `s2idle`), and automated release builds
- **Yaron Shahrabani ([`yarons`](https://github.com/yarons))** — [`linux_msm89x7`](https://github.com/yarons/linux_msm89x7) (`gtowifi/android-7.2.8-r21`) mainline kernel base, `sdm429-samsung-gtowifi.dts`, MDP5, and `s2idle` / `RPM vmin` fixes
- **[`msm8916-mainline`](https://github.com/msm8916-mainline) & [`msm89x7-mainline`](https://github.com/msm89x7-mainline)** — [`lk2nd`](https://github.com/msm8916-mainline/lk2nd) secondary bootloader and Qualcomm MSM89x7 / SDM429 mainline SoC bring-up
- **postmarketOS Community** — [Samsung Galaxy Tab A 8.0 2019 (`samsung-gtowifi`) wiki](https://wiki.postmarketos.org/wiki/Samsung_Galaxy_Tab_A_8.0_2019_(samsung-gtowifi)) and mainline mobile Linux reference
- **Mesa / Freedreno Developers** — Open-source Adreno 504 (`FD505`) OpenGL 3.1 / OpenGL ES 3.1 GPU driver
- **Debian Project** — Debian 13 (Trixie) ARM64 distribution, `mmdebstrap`, and desktop/system packages
- **Heimdall ([Henrik Grimler](https://github.com/Grimler91/Heimdall) / Benjamin Dobell)** — Open-source Samsung Download Mode flashing tool
