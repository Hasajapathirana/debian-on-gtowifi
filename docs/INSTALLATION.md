# Installation Guide — SM-T290 (`gtowifi`)

This guide covers everything from a **stock Samsung Galaxy Tab A 8.0 (2019) Wi-Fi (SM-T290)** to a full **Debian 13 (Trixie) ARM64** installation.

---

## Prerequisites & Warnings
- **Device:** Samsung Galaxy Tab A 8.0 (2019) Wi-Fi (`SM-T290`, `gtowifi`). Do **not** flash `SM-T295` (LTE) images with this guide without checking partition layout.
- **Data loss:** Unlocking the bootloader and flashing `userdata` erases all Android data on the tablet. Back up anything important first.
- **Panel variant check:** This repo targets the **`jd9367_wxga_video_txd`** panel. If your unit has the `ili9881c_wxga_video_ld` panel, change `compatible = "samsung,gtowifi-jd9367-txd";` back to `"samsung,gtowifi-ili9881c-ld"` in `sdm429-samsung-gtowifi.dts` and enable `CONFIG_DRM_PANEL_SAMSUNG_GTOWIFI_ILI9881C_LD=y`. You can check your panel string in `lk2nd` via:
  ```bash
  fastboot getvar lk2nd:panel
  ```

---

## Step 1: Unlock the Bootloader (OEM Unlock)
1. Boot into Android, go to **Settings → About tablet → Software information**, and tap **Build number** 7 times to enable Developer Options.
2. Open **Settings → Developer options** and enable **OEM unlocking**.
3. Power off the tablet completely.
4. Hold **Volume Up + Volume Down** together and plug in the USB cable to enter **Samsung Download Mode**.
5. Long-press **Volume Up** to enter **Device Unlock Mode**, then press **Volume Up** again to confirm unlocking the bootloader (this factory resets the device).
6. Let it boot once or go straight back to Download Mode.

---

## Step 2: Partition Layout Used by Debian
`lk2nd` lives in the first 512 KiB of the `boot` partition and boots Linux via `extlinux.conf` from `cache`:

| Partition | `lk2nd` Name | Linux Device | Size | Usage in Debian |
|---|---|---|---|---|
| `boot` | `wrp0p57` | `/dev/mmcblk0p58` | 63 MiB | **`lk2nd-msm8952.img`** (bootloader only — never overwrite with a raw kernel!) |
| `cache` | `wrp0p65` | `/dev/mmcblk0p66` | 312 MiB | **`/boot`** (`ext2`, contains `/Image`, `/dtbs/sdm429-samsung-gtowifi.dtb`, `/extlinux/extlinux.conf`) |
| `userdata` | `wrp0p68` | `/dev/mmcblk0p69` | 23.4 GiB | **`/`** (`ext4`, auto-resized on first boot by `gtowifi-resize-root.service`) |
| `recovery` | `wrp0p56` | `/dev/mmcblk0p57` | 64 MiB | Optional TWRP recovery (untouched) |

> **Critical Note on Partition Numbers:** `lk2nd` indexes partitions starting from `0` (`wrp0p68` = `userdata`), whereas the Linux kernel indexes starting from `1` (`/dev/mmcblk0p69` = `userdata`, `/dev/mmcblk0p66` = `cache`).

---

## Step 3: Choose Your Installation Method

---

### Method A (Fastest): Prebuilt Release — One-Shot Download Mode / Odin / Heimdall Flash
If your SM-T290 uses the **`jd9367_wxga_video_txd`** panel, you can skip compiling completely and flash the prebuilt images from [**GitHub Releases**](https://github.com/Kerem4838/debian-on-gtowifi/releases/latest):

1. Download the release files and verify checksums (`sha256sum -c SHA256SUMS.txt`).
2. Boot the unlocked tablet into **Samsung Download Mode** (Power off → hold **Vol+ + Vol-** + plug USB).
3. Flash all three partitions (`BOOT` = `lk2nd`, `CACHE` = `/boot`, `USERDATA` = Debian 13 rootfs) in one shot:
   - **Linux (Heimdall + `lk2nd` Fastboot):**
     *(Heimdall hits a ~30 MB Samsung Loke transfer limit on large `USERDATA` images on SM-T290, so flash `BOOT` + `CACHE` via Heimdall, then `USERDATA` via `lk2nd` fastboot:)*
     ```bash
     xz -dk debian-boot-cache.img.xz debian-rootfs-xfce.simg.xz
     sudo heimdall flash --BOOT lk2nd-msm8952.img --CACHE debian-boot-cache.img
     # Hold Vol- while rebooting to enter lk2nd fastboot, then:
     fastboot flash userdata debian-rootfs-xfce.simg
     fastboot reboot
     ```
   - **Windows (Odin3):**
     Extract `gtowifi-debian-xfce-odin.tar.xz` (e.g. with 7-Zip) to get `gtowifi-debian-xfce-odin.tar`, load it into the **AP** slot in Odin3, and click **Start**.
   - **If `lk2nd` is already installed (`lk2nd` Fastboot):**
     ```bash
     xz -dk debian-boot-cache.img.xz debian-rootfs-xfce.simg.xz
     fastboot flash cache debian-boot-cache.img
     fastboot flash userdata debian-rootfs-xfce.simg
     fastboot reboot
     ```

> **Troubleshooting `boot` / AVB footer:** If you are coming directly from stock Android and the tablet bounces back to Download Mode or Recovery after flashing `lk2nd`, a stale `AVBf` footer may remain at the end of the 64 MiB `boot` partition. Zeroing `boot` from TWRP (`dd if=/dev/zero of=/dev/block/by-name/boot bs=1M`) before writing `lk2nd-msm8952.img` clears it cleanly.

---

### Method B: Build Everything from Source

#### B.1. Flash `lk2nd` & Extract Your Device Firmware
If you haven't installed `lk2nd` yet:
1. Download [`lk2nd-msm8952.img`](https://github.com/msm8916-mainline/lk2nd/releases/download/23.1/lk2nd-msm8952.img) (v23.1+ includes `samsung,gtowifi`).
2. Boot the tablet into **Samsung Download Mode** (Power off → hold **Vol+ + Vol-** + plug USB).
3. Flash `lk2nd` to `BOOT`:
   ```bash
   sudo heimdall flash --BOOT lk2nd-msm8952.img
   ```
4. To enter **`lk2nd` fastboot mode**: hold **Power + Vol-** until the screen turns black, then release **Power** while keeping **Vol-** held until the `lk2nd` fastboot menu appears.
5. Extract your tablet's proprietary Qualcomm firmware (`apnhlos`, `modem`, `persist`):
   ```bash
   ./scripts/extract-firmware.sh
   ```
   *(If you already have `apnhlos.img`, `modem.img`, and `persist.img`, place them in `build/firmware-dump/` and run `./scripts/extract-firmware.sh`.)*

#### B.2. Build Kernel & Debian Images
```bash
./scripts/build-kernel.sh
./scripts/build-debian.sh
```
This produces all flashable images in `out/`:
- `out/lk2nd-msm8952.img` — `lk2nd` bootloader (`BOOT`)
- `out/debian-boot-cache.img` — Sparse `ext2` `/boot` image (`CACHE`)
- `out/debian-rootfs-xfce.simg` — Android sparse `ext4` Debian rootfs (`USERDATA`, or `-cli` / `-lxqt` / `-kde` / `-phosh` / `-gnome`)
- `out/gtowifi-debian-xfce-odin.tar` — Odin-compatible `.tar` containing `boot.img`, `cache.img`, and `userdata.img`

#### B.3. Flash Your Built Images
- **From Samsung Download Mode (Heimdall / Odin — flashes `lk2nd` + Debian):**
  ```bash
  ./scripts/flash-download-mode.sh
  ```
  *(On Windows, load `out/gtowifi-debian-xfce-odin.tar` into the **AP** slot of Odin3 and flash.)*
- **From `lk2nd` Fastboot Mode:**
  ```bash
  ./scripts/flash-fastboot.sh
  ```

---

## Step 4: First Boot
- `lk2nd` reads `/extlinux/extlinux.conf` from `cache` (`/dev/mmcblk0p66`) and boots Mainline Linux 7.2.8.
- On first boot, `gtowifi-resize-root.service` automatically expands `/dev/mmcblk0p69` to fill the full 23.4 GiB `userdata` partition.
- LightDM automatically logs into **XFCE 4.20** as user `debian` with `onboard` on-screen keyboard ready.
- **Note:** Never write a kernel image directly to `mmcblk0p58` (`boot`) from inside Linux — that overwrites `lk2nd`! To update the kernel or DTB later, simply copy files into `/boot` (`mmcblk0p66`).
