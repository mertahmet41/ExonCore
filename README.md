# ExonCore

[![Release](https://img.shields.io/github/v/release/mertahmet41/ExonCore?style=flat-square&color=3B82F6)](https://github.com/mertahmet41/ExonCore/releases)
[![Build](https://img.shields.io/github/actions/workflow/status/mertahmet41/ExonCore/release.yml?style=flat-square&label=Release%20CI)](https://github.com/mertahmet41/ExonCore/actions/workflows/release.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-1C2026.svg?style=flat-square)](LICENSE)

**ExonCore**, arka planda moduler C/C++17 FFI `libretro` cekirdek koprusuyle calisan; arayuzde sade, mat, keskin tipografili bir konsol kabugunu ve Steam kutuphanesi duzeninde indirme/yonetim deneyimini birlestiren cok platformlu native emulasyon platformudur.

Hedef platformlar: **Android Telefon / Tablet**, **Android TV / TV Box** ve **Windows PC (x64)**.

---

## Tasarim Felsefesi

- **Sade Konsol Dili**: Kullaniciya karmasik emulasyon terimleri (shader pass, frame throttle, BIOS yol labirentleri) yerine dogrudan konsol seviyesinde anlasilir kontroller sunulur.
- **Sifir Ortam Secimi**: Uygulama acilista kullaniciya cihaz tipi sormaz. Her paket kendi hedef flavor'i icin sabit derlenir ve ilk acilistan itibaren o platformun yerel kurallariyla davranir.
- **Endustriyel Konsol Estetigi**: Derin grafit/antrasit (`#0D0F12`, `#14171C`), mat koyu yuzeyler (`#1C2026`) ve tek dengeli kobalt vurgu (`#3B82F6`).

---

## Hedef Paketler ve Flavor Matrisi

| Paket | Hedef Platform | Arayuz ve Giris Davranisi |
| --- | --- | --- |
| `exoncore-mobile.apk` | Android Telefon / Tablet | Dokunmatik konsol kabugu; oyun sirasinda otomatik acilan, saydamligi ayarlanabilir sanal kontrolcu katmani (D-Pad, A/B/X/Y, L/R, Menu) + harici Bluetooth/USB gamepad destegi. |
| `exoncore-tv.apk` | Android TV / TV Box | Leanback Launcher (`LEANBACK_LAUNCHER`), TV banner, 10-Foot buyutulmus tipografi, tam 2B D-Pad kumanda gezintisi. Sanal dokunmatik tuslar kapalidir. |
| `exoncore-windows-setup.exe` | Windows PC (x64) | Inno Setup kurucusu; masaustu konsol kabugu, klavye + gercek gamepad girisi, native `exon_bridge.dll` C/C++17 FFI libretro koprusu. |
| `SHA256SUMS.txt` | Tum Paketler | Her surumdeki tum ikili paketlerin SHA-256 butunluk ozetleri. |

---

## Desteklenen 8 Sistem ve Ihtiyac Aninda Cekirdek (On-Demand Core)

Uygulama ilk kurulumda siskin olmamasi icin cekirdekler moduler tutulur. Bir sistemdeki ilk oyun indirildiginde veya acildiginda ilgili cekirdek otomatik olarak arka planda indirilir ve hazir hale getirilir.

| Sistem | Dizin | Uzantilar | Cekirdek / Motor | Yaklasik Boyut |
| --- | --- | --- | --- | --- |
| Atari 2600 / 7800 | `/roms/atari/` | `.a26`, `.a78` | `stella_libretro` | 3.8 MB |
| NES | `/roms/nes/` | `.nes` | `mesen_libretro` | 4.6 MB |
| SNES | `/roms/snes/` | `.sfc`, `.smc` | `snes9x_libretro` | 5.2 MB |
| Game Boy / GBA | `/roms/gba/` | `.gb`, `.gbc`, `.gba` | `mgba_libretro` | 6.1 MB |
| Sega Genesis | `/roms/genesis/` | `.md`, `.gen`, `.smd` | `genesis_plus_gx_libretro` | 4.9 MB |
| PlayStation (PS1) | `/roms/ps1/` | `.chd`, `.cue`, `.pbp` | `swanstation_libretro` | 12.4 MB |
| PSP | `/roms/psp/` | `.iso`, `.cso` | `ppsspp_libretro` (Yuksek Performans 3B) | 38.5 MB |
| MAME / Arcade | `/roms/arcade/` | `.zip`, `.7z` | `fbneo_libretro` | 21.7 MB |

---

## Temel Ozellikler

### 1. Acilis ve "Kim Oynuyor?" Coklu Profil Sistemi
- Atlanabilir, 2.4 saniyelik sade konsol acilis animasyonu.
- Coklu profil olusturma, duzenleme, silme ve opsiyonel SHA-256 PIN korumasi.
- Her hesap icin izole favoriler, kontrolcu tercihleri, `/saves/{profile_id}/` save state klasoru ve oyun bazli oynama suresi takibi.
- Oyun detay ve kutuphane ekranlarinda hem **Bu Hesap (X sa Y dk)** hem de **Toplam Sure** gosterimi.

### 2. Magaza, Anlik Arama ve HTTP Range Indirme Motoru
- D-Pad ve kumandayla erisilebilen anlik arama cubugu (isim, platform, tur, etiket) + hizli siralama/filtre cipleri.
- Archive.org koleksiyon URL'leri ve JSON katalog kaynaklari icin No-Intro / GoodTools ad temizleme ve otomatik platform eslestirme.
- HTTP `Range` (Resume) destekli kuyruk motoru: MB/sn hiz, kalan sure (ETA), Duraklat/Devam Et/Iptal, baglanti kopunca kaldigi yerden devam, SHA-256 dogrulama ve ZIP cikarma.

### 3. Medya ve Turkce Metadata Boru Hatti
Her oyun icin `/media/{platform}/{game_id}/` altinda yerel onbellek tutulur:
- Kapak (`cover.jpg`), genis Hero (`hero.jpg`) ve sessiz oyun ici video onizlemesi (`preview.mp4`); video yoksa veya cevrimdisiysa akici Hero gorseline duser.
- Orijinal metadata (`meta.json`) ile karismayan ayri Turkce ceviri onbellegi (`meta_tr.json`); ceviri basarisiz olursa sessizce orijinal metne duser.

### 4. Kontrolculer ve 2B D-Pad Navigasyon
- **5 Oyuncu Gamepad + 2 TV Kumandasi** slotu.
- Modern Gamepad, Klasik Atari/Arcade ve TV Kumandasi vektor semalari ve canli tus atama.
- Tum arayuz `Yon Tuslari`, `Enter`, `Esc` ve `Q / E` (sekme degistirme) ile tam gezilebilir; metin kutusu odaklandiginda navigasyon otomatik kilitlenir.

### 5. Uygulama Ici Otomatik Guncelleme (GitHub Releases)
- Hedef pakete gore (`exoncore-mobile.apk`, `exoncore-tv.apk`, `exoncore-windows-setup.exe`) en son surumu kontrol eder ve `SHA256SUMS.txt` ile dogrular.
- Windows'ta paketi indirip kurar ve uygulamayi yeniden baslatir; Android Mobil ve TV'de APK'yi indirip sistem paket yukleyicisini tetikler.

---

## Mimari Genel Bakis

```text
+-------------------------------------------------------------------+
|  Flutter Konsol Kabugu (Android Mobil / Android TV / Windows PC)  |
|  Boot -> Profiller -> Kurulum -> Oyunlar / Magaza / Kutuphane     |
+---------------------------------+---------------------------------+
                                  |
       +--------------------------+--------------------------+
       v                          v                          v
+--------------+        +-------------------+       +-----------------+
| Servisler    |        | Medya & Katalog   |       | Dart:FFI Kopru  |
| - Profil/PIN |        | - HTTP Range DL   |       | - exon_bridge   |
| - Onboarding |        | - No-Intro Parser |       |   (.dll / .so)  |
| - Updater    |        | - TR Ceviri Cache |       | - Libretro API  |
+--------------+        +-------------------+       +-----------------+
```

Detayli klasor agaci icin [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) dosyasini inceleyin. Onaylanmis etkilesimli tarayici prototipi `mockup/` klasorunde korunmaktadir.

---

## Kurulum ve Yerel Derleme

### Gereksinimler
- Flutter SDK `>= 3.22.0` (Dart `>= 3.4.0`)
- Windows native koprusu icin CMake `>= 3.18` ve Visual Studio C++ Build Tools
- Android derlemesi icin JDK 17 ve Android SDK (API 34)

### Testler
```bash
flutter pub get
flutter test
```

### Android Imzali Release APK Derleme
1. Keystore olusturun ve `android/key.properties.example` dosyasini `android/key.properties` olarak kopyalayip bilgilerinizi girin:
   ```bash
   keytool -genkeypair -v -keystore android/app/upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias exoncore-release
   ```
2. Ilgili flavor paketini derleyin:
   ```bash
   # Android Telefon / Tablet
   flutter build apk --release --flavor mobile --dart-define=EXON_TARGET=mobile

   # Android TV / TV Box
   flutter build apk --release --flavor tv --dart-define=EXON_TARGET=tv
   ```

### Windows PC Derleme
```powershell
cmake -S native/libretro_bridge -B build/exon_bridge
cmake --build build/exon_bridge --config Release
flutter build windows --release --dart-define=EXON_TARGET=windows
Copy-Item build/exon_bridge/Release/exon_bridge.dll build/windows/x64/runner/Release/
```

---

## Lisans

ExonCore, [MIT Lisansi](LICENSE) ile dagitilmaktadir. Katki kurallari icin [CONTRIBUTING.md](CONTRIBUTING.md) dosyasina goz atabilirsiniz.

## Linux x86-64

- Linux x86-64 masaüstü desteği eklendi. Ubuntu 24.04 için .deb ve uyumlu Linux dağıtımları için tar.gz paketi sunuluyor.
- Linux'ta uygulama içi Libretro çekirdekleri, SDL3 ses ve kontrolcü desteği, mağaza ve güncelleme paketi seçimi eklendi.
- Kurulum için indirme dizininde `sudo apt install ./exoncore-linux-amd64.deb` komutunu çalıştırın. Arşivi kullanıyorsanız klasörü tamamen çıkarıp `./exoncore/exoncore` dosyasını çalıştırın.
- GTK 3, WebKitGTK 4.1, glibc 2.39 veya üzeri ve OpenGL gerekir. ARM Linux desteklenmiyor. Oyun uyumluluğu çekirdeğe ve gerekli BIOS dosyalarına bağlıdır.

Derleme bağımlılıkları ve paket testleri için [.github/workflows/release.yml](.github/workflows/release.yml) içindeki `build_linux` adımlarını izleyin.
