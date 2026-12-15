# Hardware Fixes, Kernel Patches & Debugging

This document explains every hardware-specific fix included in this port and how to debug boot/kernel issues using `lk2nd` `ramoops`.

---

## 1. Display Panel (`jd9367_wxga_video_txd`)
The upstream/community `sdm429-samsung-gtowifi.dts` tree targets the `ili9881c_wxga_video_ld` panel variant. Many SM-T290 units ship with the **`qcom,mdss_dsi_jd9367_wxga_video_txd`** panel instead.
- Extracted all 228 MIPI-DSI init commands, off commands, reset timings, and porch parameters (`800×1280`, `hfp=178`, `hpw=20`, `hbp=179`, `vfp=30`, `vpw=4`, `vbp=10`, 108×173 mm) from the stock `dtbo.img`.
- Implemented [`panel-samsung-gtowifi-jd9367-txd.c`](../kernel/patches/panel-samsung-gtowifi-jd9367-txd.c) and wired it in `sdm429-samsung-gtowifi.dts` with `CONFIG_DRM_PANEL_SAMSUNG_GTOWIFI_JD9367_TXD=y`.

## 2. 4-Way Touchscreen Rotation Sync (`ft5x06`)
In X11/Xorg, rotating the display (`xrandr --rotate left/right/inverted/normal`) does not automatically rotate `libinput` touchscreen coordinates.
- `/etc/X11/xorg.conf.d/99-gtowifi-landscape.conf` sets the default boot orientation to `left` (1280×800 landscape).
- `/usr/local/bin/gtowifi-touch-sync` (autostarted in XFCE) polls `xrandr` every 0.5s and updates `Coordinate Transformation Matrix` on `generic ft5x06 (f0)` dynamically for all 4 orientations.
- A helper CLI `/usr/local/bin/rotate-screen <normal|left|right|inverted>` is also included.

## 3. Stereo Audio (`AW87319` + QDSP6 + PipeWire UCM2)
- Stock `adsp.*` firmware is loaded via `qcom_q6v5_pas`.
- Custom ALSA UCM2 profile (`/usr/share/alsa/ucm2/Samsung/gtowifi/HiFi.conf`) routes `PRI_MI2S_RX Audio Mixer MultiMedia1` → `RX1/RX2` → `HPHL/HPHR` → dual `aw87319` speaker amplifiers (and switches cleanly to `Headphones` when a 3.5 mm jack is inserted).
- WirePlumber rule (`/etc/wireplumber/wireplumber.conf.d/51-gtowifi-alsa.conf`) enforces `S16LE` @ `48000 Hz` with `period-size = 1024`, `headroom = 2048`, and `api.alsa.disable-batch = true` so PipeWire/Firefox/YouTube audio plays cleanly without xruns.
- Physical Volume Up / Volume Down keys are bound to `/usr/local/bin/gtowifi-vol` (`wpctl set-volume`).

## 4. Hardware Video (`qcom-venus`) & Sensors (`qcom_smgr`)
- Enabled `&venus_mem` in `sdm429-samsung-gtowifi.dts`, unlocking `/dev/video6` (`qcom-venus-decoder`: H.264, HEVC, VP8) and `/dev/video7` (`qcom-venus-encoder`: H.264).
- Enabled `CONFIG_IIO_QCOM_SMGR*` modules and extracted `sns.reg` from `persist`, enabling `qcom-smgr-accel` and `qcom-smgr-prox` via `iio-sensor-proxy`.

## 5. Deep Suspend (`s2idle` / `RPM vmin`) & Power Button
- On SDM429 (`gtowifi`), entering `system-power-collapse` from runtime `cpuidle` can shut down the XO clock while DMA masters are active, causing a hard reset during boot/idle.
- [`0003-PM-QoS-gtowifi-hold-2000us-runtime-cpu-latency.patch`](../kernel/patches/0003-PM-QoS-gtowifi-hold-2000us-runtime-cpu-latency.patch) holds a `2000 µs` runtime `cpu_latency_qos` request on `samsung,gtowifi` while awake (allowing safe WFI + CPU power collapse), while `s2idle` ignores the runtime QoS limit and lets the SoC enter full **`RPM vmin`** deep sleep.
- `systemd-logind` (`/etc/systemd/logind.conf.d/99-gtowifi-power.conf`) maps short Power button press to `suspend` (`s2idle`) and long press to `poweroff`.

## 6. Debugging with `lk2nd` `ramoops`
`lk2nd` reserves `0xbff80000` (512 KiB: `record-size = 0x2000`, `console-size = 0x40000`) for persistent kernel logs across reboots/panics.
If a kernel fails to boot or panics, hold **Power + Vol-** (releasing Power when the screen goes black) to re-enter `lk2nd` fastboot and pull the last kernel console log:
```bash
fastboot oem ramoops console
fastboot get_staged ramoops-console.txt
```
