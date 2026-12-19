# ExonCore

ExonCore; arka planda moduler C/C++17 FFI libretro cekirdek koprusuyle calisan, arayuzde ise sade konsol kabugu ve Steam kutuphanesi duzenini birlestiren cok platformlu (Android Mobil, Android TV / TV Box ve Windows PC) native emulasyon platformudur.

## Hedef Paketler (Flavor Yapisi)

Uygulama acilista kullaniciya cihaz/ortam secimi sormaz. Her hedef paket kendi flavor'ina gore sabit davranir:

| Paket | Hedef | Ozellikler |
| --- | --- | --- |
| `exoncore-mobile.apk` | Android Telefon / Tablet | Dokunmatik konsol kabugu, oyun sirasinda otomatik cikan ozellestirilebilir sanal kontrolcu katmani (D-Pad, A/B/X/Y, L/R, Menu) |
| `exoncore-tv.apk` | Android TV / TV Box | Leanback Launcher (`LEANBACK_LAUNCHER`), TV banner, 10-Foot olcek, tam D-Pad kumanda gezintisi (sanal tus kapali) |
| `exoncore-windows.zip` | Windows PC (x64) | Masaustu konsol kabugu, klavye ve gercek gamepad girisi, native `exon_bridge.dll` libretro FFI koprusu |

## Temel Ozellikler

- **Acilis ve Coklu Profiller**: Sade, atlanabilir konsol acilis animasyonu ve "Kim oynuyor?" profil secimi. Her hesabin favorileri, save state klasoru ve oyun bazli oynama suresi ayri saklanir; detay ekraninda hem aktif hesap hem toplam sure gosterilir.
- **Magaza, Anlik Arama ve Indirme Motoru**: Isim, platform ve etiket bazli anlik arama; HTTP `Range` (Resume) ile baglanti kopunca kaldigi yerden devam eden indirme kuyrugu; MB/sn hiz, ETA, SHA-256 dogrulama ve `/roms/{platform}/` dizinine otomatik yerlestirme.
- **Ihtiyac Aninda Cekirdek (On-Demand Core)**: 8 sistem (Atari 2600/7800, NES, SNES, GB/GBA, Sega Genesis, PS1, PSP, MAME/Arcade) icin cekirdekler ilk kullanimda otomatik indirilir.
- **Medya ve Turkce Metadata Boru Hatti**: `/media/{platform}/{game_id}/` altinda kapak, hero, oyun ici video (`preview.mp4`) ve ayri Turkce ceviri onbellegi (`meta_tr.json`).
- **Kontrolculer**: 5 Oyuncu Gamepad + 2 TV Kumandasi slotu, Modern Gamepad / Klasik Atari-Arcade / TV Kumandasi semalari ve canli tus atama.
- **Uygulama Ici Guncelleme**: GitHub Releases API uzerinden hedef pakete uygun surumu kontrol eder, `SHA256SUMS.txt` dogrular; Windows'ta indirip kurar ve yeniden baslatir, Android'de sistem paket yukleyicisini tetikler.

## Derleme ve Test

```bash
# Bagimliliklar ve birim testleri
flutter pub get
flutter test

# Android Mobile APK
flutter build apk --release --flavor mobile --dart-define=EXON_TARGET=mobile

# Android TV APK
flutter build apk --release --flavor tv --dart-define=EXON_TARGET=tv

# Windows PC + Native C++ libretro FFI koprusu
cmake -S native/libretro_bridge -B build/exon_bridge
cmake --build build/exon_bridge --config Release
flutter build windows --release --dart-define=EXON_TARGET=windows
```

## Mimari Dokumantasyon

Detayli klasor agaci ve dizin kurallari icin [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) dosyasina bakin.
Onaylanmis etkilesimli tasarim prototipi `mockup/` klasorunde korunmaktadir.

## Lisans

Bu proje MIT lisansi ile lisanslanmistir. Detaylar icin [LICENSE](LICENSE) dosyasina bakin.
