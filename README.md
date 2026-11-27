# Samsung Galaxy A2 Core (`SM-A260F` / `a2corelte`) — Deneysel Ubuntu Touch Portu

> **Durum:** Deneysel / Proof-of-Concept (Katkıya Açık)  
> **İşlemci (SoC):** Samsung Exynos 7870 (`universal7870_go`, `aarch64`, Cortex-A53, Mali-T830 MP2)  
> **Kernel:** `3.18.91` (Android 8.1/9 vendor, TWRP recovery ramdisk üzerinden chroot/Halium bringup)

Bu depo, **Samsung Galaxy A2 Core (`SM-A260F`)** cihazında **Ubuntu Touch (Unity8 / Mir)** çalıştırmak için hazırlanan bringup scriptlerini, PulseAudio ALSA yapılandırmasını ve teknik bulguları içerir.

---

## Donanım ve Özellik Durumu

| Özellik | Durum | Notlar |
|---|---|---|
| Ekran ve GPU (`Unity8` / `Mir`) | ✅ Çalışıyor | ~35 ms/frame render, `ABGR_8888` |
| Dokunmatik ve Ekran Klavyesi (`maliit-server`) | ✅ Çalışıyor | Türkçe ve İngilizce klavye eklentileri ayarlı |
| Wi-Fi (`wlan0` / `bcmdhd`) | ✅ Çalışıyor | `/vendor/etc/wifi` firmware'leri, NetworkManager + `wpa_supplicant` |
| Güç Tuşu / Ekran Yönetimi (`repowerd`) | ✅ Çalışıyor | Stage 2 içinde başlatılıyor |
| Hoparlör Sesi (`PulseAudio` + ALSA) | ✅ Çalışıyor | Vendor `audio.primary.universal7870_go.so` yalnızca 32-bit olduğu için ALSA `hw:0,7` (`pcmC0D7p`) + `cod3026x` `amixer` yönlendirmesiyle çözüldü |
| Sensörler / Titreşim / Işık / GNSS HAL | ✅ Çalışıyor | HIDL binder üzerinden doğrudan başlatılıyor |
| Bluetooth (`bcm43436B0`) | ❌ Geliştirme Aşamasında | Kernelde `CONFIG_BT_HCIUART` kapalı; kernel derleme veya `bluebinder` gerekiyor |
| Mobil Şebeke / RIL (`ofono`) | ❌ Geliştirme Aşamasında | Exynos `cbd`/`rild` için LXC Android container bringup gerekiyor |
| Kamera | ❌ Test Edilmedi | 32-bit/HIDL kamera HAL köprüsü gerekiyor |
| Kulaklık / Mikrofon | ⚠️ Kısmi | Kayıt PCM cihazı `hw:0,0`; `amixer` yolları vendor `mixer_paths.xml` içinde mevcut |

---

## Depo Yapısı

```text
.
├── README.md
├── pulse/
│   └── touch-alsa.pa              # PulseAudio ALSA yapılandırması (hw:0,7 hoparlör, hw:0,0 mikrofon)
└── scripts/
    ├── ubuntu_autostart.sh        # Ana otomatik başlatıcı + Unity8 healthcheck (120sn döngü)
    ├── ubuntu_full_bringup.sh     # Aşama 1: wakelock, LMK kapatma, mount ve vendor/system bağları
    ├── stage2_autostart.sh        # Aşama 2: HAL servisleri, udev, D-Bus, Wi-Fi, Upstart, Unity8, repowerd, ses
    └── enable_speaker.sh          # Exynos 7870 (cod3026x) ALSA hoparlör mixer ayarları + PulseAudio
```

---

## Önemli Teknik Bulgular (Katkıda Bulunacaklar İçin)

1. **Ses (`audio.primary` 32-bit / 64-bit PulseAudio uyumsuzluğu):**
   - Stok vendor `audio_policy_configuration.xml` dosyasındaki Samsung'a özel `AUDIO_OUTPUT_FLAG_MULTI_CH` bayrağı `pulseaudio-module-droid` modülünü çökertiyor.
   - Bu bayrak temizlense bile `audio.primary.universal7870_go.so` yalnızca 32-bit, Ubuntu Touch PulseAudio ise 64-bit (`aarch64`).
   - **Çözüm:** `scripts/enable_speaker.sh` ile `cod3026x` ALSA mixer yollarını açıp `pulse/touch-alsa.pa` üzerinden doğrudan `module-alsa-sink device=hw:0,7` (`Universal7870-I2S`) kullanmak.
2. **Bluetooth (`Can't set line discipline`):**
   - Mevcut kernelde `# CONFIG_BT_HCIUART is not set` durumunda. Linux BlueZ için kernelde `CONFIG_BT_HCIUART`, `CONFIG_BT_HCIUART_H4`, `CONFIG_BT_HCIUART_BCM` açılmalı ya da `android.hardware.bluetooth@1.0-service` ile `bluebinder` kullanılmalı.
3. **Upstart / Uygulama Açılışı (`com.ubuntu.Upstart`):**
   - Chroot içindeki `upstart --user` oturumunda `ubuntu-app-launch`'ın uygulamaları başlatabilmesi için `initctl notify-dbus-address` çağrılmalıdır.

---

## Katkıda Bulunma

Pull request'ler, kernel config yamaları (`CONFIG_BT_HCIUART`), `bluebinder`/RIL bringup scriptleri ve kulaklık/mikrofon `amixer` profilleri memnuniyetle karşılanır!
