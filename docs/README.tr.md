# Samsung Galaxy Tab A 8.0 (2019) SM-T290 (`gtowifi`) — Saf Debian 13 (Trixie) Rehberi

> **Sorumluluk Reddi:** Bootloader kilidini açmak ve cihaza özel bootloader (`lk2nd`), çekirdek (kernel) veya sistem imajları flashlamak veri kaybı, cihazın açılmaması (brick) veya garanti dışı kalması gibi riskler içerir. **Tüm işlemlerin sorumluluğu tamamen kullanıcıya aittir.** Proje geliştiricileri cihazınızda oluşabilecek herhangi bir hasardan sorumlu tutulamaz.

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
- **Kameralar (Kısmi / Partial):** `camss` + arka `gc8034` ve ön `gc2375h` `libcamera` (`soft_simple` IPA / `gnome-snapshot`) ile görüntü veriyor; ancak `gc8034.yaml` / `gc2375h.yaml` renk kalibrasyon dosyaları eksik olduğu için görüntü yeşil tonlu çıkıyor.
- **USB Ethernet & SSH:** OTG kablosu gerekmeden USB'den tak-çalıştır `172.16.42.1` ağ + DHCP + SSH

## Kurulum Yöntemleri

Öncelikle Geliştirici Seçenekleri'nden **OEM Kilit Açma**'yı açın ve Download Mode (**Ses Açma + Ses Kısma + USB**) üzerinden **Ses Açma**'ya basılı tutup bootloader kilidini açın.

### Yöntem 1 (En Kolay): Hazır Release Dosyaları ile Tek Seferde Download Mode Kurulumu
Derleme yapmadan [**GitHub Releases**](https://github.com/Kerem4838/debian-on-gtowifi/releases/latest) sayfasından hazır dosyaları indirip tüm sistemi (`lk2nd` + `/boot` + Debian 13) tek seferde flashlayabilirsiniz:

- **Windows (Odin3 — Tek Dosya):**
  1. `gtowifi-debian-xfce-odin.tar.xz` (veya `-cli` / `-lxqt` / `-kde` / `-phosh` / `-gnome`) dosyasını indirip ayıklayın.
  2. Tableti **Download Mode**'a alın (**Ses Açma + Ses Kısma + USB**).
  3. Odin3'te **AP** slotuna `gtowifi-debian-xfce-odin.tar` dosyasını seçip **Start**'a basın.
- **Linux (Heimdall + `lk2nd` Fastboot):**
  *(Heimdall SM-T290'da büyük `USERDATA` imajlarında ~30 MB Loke sınırına takıldığı için `BOOT + CACHE` Heimdall ile, `USERDATA` ise `lk2nd` fastboot ile yazılır:)*
  ```bash
  xz -dk debian-boot-cache.img.xz debian-rootfs-xfce.simg.xz
  sudo heimdall flash --BOOT lk2nd-msm8952.img --CACHE debian-boot-cache.img
  # Yeniden başlarken Ses Kısma'ya basılı tutup lk2nd fastboot'a girin:
  fastboot flash userdata debian-rootfs-xfce.simg
  fastboot reboot
  ```
- **`lk2nd` Fastboot üzerinden (lk2nd zaten kuruluysa):**
  ```bash
  xz -dk debian-boot-cache.img.xz debian-rootfs-xfce.simg.xz
  fastboot flash cache debian-boot-cache.img
  fastboot flash userdata debian-rootfs-xfce.simg
  fastboot reboot
  ```

### Yöntem 2: Kaynaktan Kendin Derleme
1. **Firmware Çek & Derle:**
   ```bash
   ./scripts/extract-firmware.sh   # lk2nd fastboot üzerinden tabletin kendi firmware'ini çeker
   ./scripts/build-kernel.sh       # Mainline kernel + JD9367 + s2idle yamalarını derler
   ./scripts/build-debian.sh       # Debian Trixie rootfs + Download Mode/Odin/Fastboot imajlarını üretir
                                   # İsteğe bağlı FLAVOR=xfce (varsayılan, test edildi), cli (test edildi), lxqt / kde / phosh / gnome (untested)
   ```
2. **Flashla:**
   - **Samsung Download Mode'dan (Heimdall):** `./scripts/flash-download-mode.sh` (veya Windows'ta `out/gtowifi-debian-xfce-odin.tar` dosyasını Odin AP slotundan flashlayın)
   - **`lk2nd` Fastboot'tan:** `./scripts/flash-fastboot.sh`

### SSH ve USB Ethernet Bağlantısı
- USB kablosunu PC'ye takın: `ssh debian@172.16.42.1` (varsayılan şifre: `debian`).
- Wi-Fi bağlandıktan sonra yerel ağ IP'si üzerinden de bağlanabilirsiniz.

> **Önemli Uyarı:** Linux içinden asla `/dev/mmcblk0p58` (`boot`) bölümüne doğrudan kernel yazmayın; `lk2nd` bu bölümün ilk 512 KB'ında yaşar. Kernel/DTB güncellemeleri `/boot` (`/dev/mmcblk0p66`, `cache`) üzerinden yapılır.
>
> **Kardeş Proje (Void Linux / `runit`):** [**`Kerem4838/void-on-gtowifi`**](https://github.com/Kerem4838/void-on-gtowifi)

## Teşekkürler (Credits)
- **Kerem ([`Kerem4838`](https://github.com/Kerem4838))** — Proje geliştiricisi, SM-T290 gerçek cihaz testleri, `jd9367_wxga_video_txd` panel sürücü entegrasyonu, donanım düzeltmeleri (4 yönlü dokunmatik senkronizasyonu, ALSA UCM2, PipeWire QDSP6, USB gadget, ses tuşları, `s2idle`) ve otomatik release derlemeleri
- **Yaron Shahrabani ([`yarons`](https://github.com/yarons))** — [`linux_msm89x7`](https://github.com/yarons/linux_msm89x7) (`gtowifi/android-7.2.8-r21`) mainline çekirdek tabanı, `sdm429-samsung-gtowifi.dts`, MDP5 ve `s2idle` / `RPM vmin` düzeltmeleri
- **[`msm8916-mainline`](https://github.com/msm8916-mainline) & [`msm89x7-mainline`](https://github.com/msm89x7-mainline)** — [`lk2nd`](https://github.com/msm8916-mainline/lk2nd) ikincil önyükleyici ve Qualcomm MSM89x7 / SDM429 mainline desteği
- **postmarketOS Topluluğu** — [Samsung Galaxy Tab A 8.0 2019 (`samsung-gtowifi`) wiki](https://wiki.postmarketos.org/wiki/Samsung_Galaxy_Tab_A_8.0_2019_(samsung-gtowifi)) ve mainline mobil Linux referansı
- **Mesa / Freedreno Geliştiricileri** — Açık kaynak Adreno 504 (`FD505`) OpenGL 3.1 / OpenGL ES 3.1 GPU sürücüsü
- **Debian Projesi** — Debian 13 (Trixie) ARM64 dağıtımı, `mmdebstrap` ve paket ekosistemi
- **Heimdall ([Henrik Grimler](https://github.com/Grimler91/Heimdall) / Benjamin Dobell)** — Açık kaynak Samsung Download Mode flashlama aracı
