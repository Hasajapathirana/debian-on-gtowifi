# Samsung Galaxy Tab A 8.0 (2019) SM-T290 (`gtowifi`) — Saf Debian 13 (Trixie) Rehberi

Bu proje, **Samsung Galaxy Tab A 8.0 (2019) Wi-Fi (SM-T290 / `gtowifi`)** tabletine **Mainline Linux 7.2.8** çekirdeği ile saf **Debian GNU/Linux 13 (Trixie) ARM64 + XFCE 4.20** kurulumunu ve tüm donanım düzeltmelerini içerir.

## Çalışan Özellikler
- **Ekran (`jd9367_wxga_video_txd`):** Stok DTBO'dan çıkarılan 228 komutluk DSI sekansı ile sıfırdan yazılmış mainline DRM panel sürücüsü + PWM parlaklık
- **3D GPU:** Adreno 504 / Freedreno (`FD505`) — **OpenGL 3.1 / OpenGL ES 3.1** donanım hızlandırma
- **Dokunmatik:** `ft5x06` + `gtowifi-touch-sync` (4 yönlü otomatik matris senkronizasyonu) + `onboard` ekran klavyesi
- **Ses:** ADSP + sol/sağ `aw87319` stereo hoparlörler + kulaklık jakı + PipeWire UCM2 + fiziksel ses tuşları
- **Wi-Fi & Bluetooth:** `wcn36xx` (güç tasarrufu kapalı) + `btqcomsmd`
- **Donanım Video:** `qcom-venus` (`/dev/video6` H.264/HEVC/VP8 çözme, `/dev/video7` H.264 kodlama)
- **Sensörler:** `qcom_smgr` ivmeölçer + yakınlık sensörü (`sns.reg` + `iio-sensor-proxy`)
- **Derin Uyku (`s2idle`):** `cpuidle` + `2000 µs` runtime QoS ile uyanıkken reset olmadan, uyku modunda `RPM vmin` derin güç tasarrufu (Güç tuşuna kısa basınca uyku)
- **USB Ethernet & SSH:** OTG kablosu gerekmeden USB'den tak-çalıştır `172.16.42.1` ağ + DHCP + SSH

## Hızlı Kurulum Özeti
1. **Bootloader Kilidini Aç:** Geliştirici seçeneklerinden **OEM Kilit Açma**'yı açın; Download Mode (**Ses Açma + Ses Kısma + USB**) üzerinden **Ses Açma**'ya basılı tutup kilidi açın.
2. **Firmware Çek & Derle:**
   ```bash
   ./scripts/extract-firmware.sh   # lk2nd fastboot üzerinden tabletin kendi firmware'ini çeker
   ./scripts/build-kernel.sh       # Mainline kernel + JD9367 + s2idle yamalarını derler
   ./scripts/build-debian.sh       # Debian Trixie rootfs + Download Mode/Odin/Fastboot imajlarını üretir
   ```
3. **Flashla:**
   - **Samsung Download Mode'dan (Heimdall):** `./scripts/flash-download-mode.sh` (veya Windows'ta `out/gtowifi-debian-odin.tar` dosyasını Odin AP slotundan flashlayın)
   - **`lk2nd` Fastboot'tan:** `./scripts/flash-fastboot.sh`
4. **SSH Bağlantısı:**
   - USB kablosunu PC'ye takın: `ssh debian@172.16.42.1` (şifre: `debian`).
   - Wi-Fi bağlandıktan sonra yerel ağ IP'si üzerinden de bağlanabilirsiniz.

> **Önemli Uyarı:** Linux içinden asla `/dev/mmcblk0p58` (`boot`) bölümüne doğrudan kernel yazmayın; `lk2nd` bu bölümün ilk 512 KB'ında yaşar. Kernel/DTB güncellemeleri `/boot` (`/dev/mmcblk0p66`, `cache`) üzerinden yapılır.
