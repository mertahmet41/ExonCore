# ExonCore Native Mimari ve Klasor Agaci

## 1. Hedef Platformlar
- **Windows PC** (x64, klavye/fare + XInput/DirectInput)
- **Android Telefon / Tablet** (arm64-v8a / armeabi-v7a, dokunmatik + harici gamepad)
- **Android TV / TV Box** (10-Foot arayuz, D-Pad kumanda + 5 Bluetooth/USB gamepad)

## 2. Katmanli Mimari

```
ExonCore/
├── pubspec.yaml                       # Flutter + FFI proje tanimi
├── analysis_options.yaml              # Dart lint kurallari
├── docs/
│   └── ARCHITECTURE.md                # Bu mimari dokuman
├── mockup/                            # Onaylanmis etkilesimli HTML/CSS/JS prototip (referans)
├── native/
│   └── libretro_bridge/               # C/C++17 FFI / JNI libretro cekirdek koprusu
│       ├── CMakeLists.txt             # Windows (.dll) ve Android (.so) derleme betigi
│       ├── include/
│       │   └── exon_bridge.h          # C ABI (FFI) disari acilan fonksiyonlar
│       └── src/
│           └── exon_bridge.cpp        # Dinamik cekirdek yukleyici, video/ses/giris tamponlari, save state
├── lib/
│   ├── main.dart                      # Uygulama giris noktasi ve servis baslatma
│   ├── theme/
│   │   └── exon_theme.dart            # Prototipten alinan grafit/antrasit/kobalt konsol temasi
│   ├── models/
│   │   ├── platform_core.dart         # 8 sistem platformu + On-Demand cekirdek tanimlari
│   │   ├── profile.dart               # "Kim oynuyor?" hesap, PIN, favori ve oyun bazli sure modeli
│   │   ├── game.dart                  # Oyun, katalog, medya ve ceviri durumu modeli
│   │   ├── controller_slot.dart       # 5 Gamepad + 2 TV Kumandasi slot & mod modeli
│   │   └── download_task.dart         # Kuyruk ogesi, HTTP Range/Resume ve hiz/ETA modeli
│   ├── services/
│   │   ├── storage_paths.dart         # /roms/{platform}/, /media/{platform}/{game_id}/, /cores/, /saves/{profile_id}/
│   │   ├── onboarding_machine.dart    # Hatalardan arindirilmis tekil Kurulum Sihirbazi State Machine
│   │   ├── profile_service.dart       # Coklu profil CRUD, PIN dogrulama, hesap/toplam oynama suresi
│   │   ├── store_catalog_service.dart # Anlik arama, filtre/siralama, Archive.org & JSON katalog tarayici
│   │   ├── download_manager.dart      # HTTP Range/Resume, MB/sn, ETA, SHA-256 dogrulama, ZIP cikarma
│   │   ├── core_manager.dart          # Ihtiyac aninda (On-Demand) libretro cekirdek indirici ve hazirlayici
│   │   ├── media_metadata_service.dart# Kapak/Hero/Video onbellek + Turkce otomatik ceviri boru hatti
│   │   └── libretro_ffi_service.dart  # Dart:ffi koprusu + agir 3B sistem motor adaptoru (PPSSPP vb.)
│   ├── input/
│   │   └── dpad_navigation.dart       # 2B D-Pad navigasyon (Yon, Enter, Esc, Q/E) + metin kutusu kilidi
│   └── ui/
│       ├── app_shell.dart             # Acilis -> Profil -> Kurulum -> Ana Konsol Kabugu yoneticisi
│       ├── boot_splash_screen.dart    # 2.4 sn atlanabilir sade konsol acilis animasyonu
│       ├── profile_select_screen.dart # "Kim oynuyor?" profil secim, ekleme/duzenleme/PIN ekrani
│       ├── onboarding_screen.dart     # 4 adimli tutarli kurulum sihirbazi (dizin yetki kontrollu)
│       └── store_preview_bar.dart     # Magaza anlik arama cubugu, filtre cipleri ve bos sonuc durumu
└── test/
    ├── onboarding_machine_test.dart   # Kurulum state machine gecis/geri/atla/yetki testleri
    ├── profile_service_test.dart      # Coklu profil ve hesap/toplam oynama suresi testleri
    └── store_download_test.dart       # Magaza arama/filtreleme ve No-Intro temizleme testleri
```

## 3. Veri ve Dizin Yapisi (Cihaz Uzerinde)
- `/roms/{platform}/` — Indirilen ve dogrulanan oyun dosyalari
- `/cores/{abi}/` — Ihtiyac aninda indirilen libretro `.dll` / `.so` cekirdekleri
- `/media/{platform}/{game_id}/` — `cover.jpg`, `hero.jpg`, `preview.mp4`, `meta.json`, `meta_tr.json`
- `/profiles/profiles.json` — Hesap listesi, PIN ozetleri, hesap bazli favoriler ve oynama sureleri
- `/saves/{profile_id}/{platform}/{game_id}/` — Hesap bazli izole Save State ve SRAM dosyalari
