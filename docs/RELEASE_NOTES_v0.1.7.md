# ExonCore v0.1.7

Bu sürüm; tam oyun adları ve gerçek kapak indeksleme, Android TV kumanda / D-Pad navigasyon düzeltmesi, 3 slotlu ekran görüntülü Save State ve oyun içi `Esc` menüsünde oyuna özel Makrolar (Aduket vb.) özelliklerini getirir.

## Yenilikler ve Kök Neden Düzeltmeleri
- **Tam Oyun Adları ve Kapak İndeksleyici**: `sf2ce`, `dino`, `captcomm`, `mslug` gibi kısa romset adları otomatik olarak tam resmi adlarına (*Street Fighter II': Champion Edition*, *Cadillacs and Dinosaurs*, *Captain Commando*) ve eksiksiz metadata bilgilerine çözümlenir. `libretro-thumbnails` GitHub ağaç indeksi önbelleklenerek gerçek kapak ve ekran görüntüleri doğru şekilde indirilir.
- **Android TV Kumanda & D-Pad Navigasyonu**: `MaterialApp` kökünde `DPAD_CENTER` (`select`), `Enter` ve `GameButtonA` onay tuşları `ActivateIntent`'e bağlandı. Profil seçiminde (`Oyuncu 1`) ve ana ekranda `autofocus` + net mavi odak çerçevesi aktif. `AndroidManifest.xml` içinde `android.software.leanback` (`required="false"`) ve `LEANBACK_LAUNCHER` yapılandırıldı.
- **Save State / Hızlı Kaydet & Yükle**: C++17 `exon_bridge.cpp` içinde eksik kayıt klasörü oluşturma, atomik dosya yazma ve ilk kare sonrası `unserialize` yeniden denemesi eklendi. Oyun içi menüde 3 slot, kayıt tarihi/saati ve anlık ekran görüntüsü önizlemesi yer alır.
- **Oyuna Özel Makrolar (Aduket vb.)**: Oyun içi `Esc` (ve TV kumandasında `Menu`/`Back`) menüsünde aktif oyuna göre değişen özel hareketler (`Aduket (Hadouken)`, `Shoryuken`, `Tatsumaki`, `Spear`, `Desperation` vb.), sağ/sol yön aynalama, `F1`–`F4` kısayolları ve kullanıcı özel makro oluşturucu eklendi.

## Paketler
- `exoncore-windows-setup.exe` — Windows 10/11 (x64) kurulum sihirbazı (C++17 libretro köprüsü dahil)
- `exoncore-mobile.apk` — Android Telefon / Tablet (imzalı, dokunmatik sanal kontrolcü etkin)
- `exoncore-tv.apk` — Android TV / TV Box (imzalı, Leanback + 10-foot kumanda odaklı)
- `SHA256SUMS.txt` — Tüm paketlerin SHA-256 doğrulama özetleri
