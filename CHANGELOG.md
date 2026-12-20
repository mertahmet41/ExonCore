# Changelog

Tum onemli degisiklikler bu dosyada Semantik Surumleme (`vMAJOR.MINOR.PATCH`) standardina gore belgelenir.

## [0.1.7] - 2026-12-20

### Tam Oyun Adları, Kapak İndeksleyici, Android TV Kumanda, Save State ve Oyuna Özel Makrolar
- **Tam Oyun Adları ve Gerçek Kapak İndeksleyici**: `GameTitleResolver` ile `sf2ce`, `dino`, `captcomm`, `mslug` gibi kısa romset adları resmi tam oyun adlarına, çıkış yılına, türe, geliştiriciye ve Türkçe açıklamalara çözümlenir. `MediaMetadataService`, resmi `libretro-thumbnails` GitHub dosya indeksini önbellekleyerek gerçek kapak/ekran görüntülerini yüksek doğrulukla eşleştirir.
- **Android TV Kumanda / D-Pad Navigasyonu**: `MaterialApp` kök seviyesinde `DPAD_CENTER` (`select`), `Enter`, `NumpadEnter` ve `GameButtonA` tuşları `ActivateIntent` ile eşlendi; `Oyuncu 1` ve ilk kartlara otomatik odak (`autofocus`) ve belirgin mavi odak çerçevesi eklendi. `AndroidManifest.xml` içinde `android.software.leanback` (`required="false"`) ve `LEANBACK_LAUNCHER` doğrulandı.
- **Save State / Hızlı Kayıt Kök Neden Düzeltmesi**: C++17 köprüsünde eksik kayıt dizinlerini otomatik oluşturma, atomik yazma ve ilk kare ısınma yeniden denemesi eklendi. Oyun içi menüde 3 slotlu kayıt, tarih/saat ve küçük ekran görüntüsü önizlemesi sunulur.
- **Oyun İçi `Esc` Menüsünde Oyuna Özel Makrolar**: Street Fighter (`Aduket`, `Shoryuken`, `Tatsumaki`, `Süper Kombo`), Mortal Kombat, KOF/SNK, Beat 'em up ve genel oyunlar için sağ/sol yön aynalamalı, kare zamanlamalı (frame-timed) makrolar ve kullanıcı özel makro oluşturucu eklendi.

## [0.1.6] - 2026-12-20

### 1:1 Mockup Uyumu, FBNeo Parent/BIOS Çözümleyici ve Commodore 64 (C64)
- **Üst Hero Rozetleri (Kompakt Yatay Satır)**: `ExonBadge` içindeki tam genişlik hatası giderildi; `[ARCADE] [Tür • Yıl] [● Çekirdek Hazır]` rozetleri mockup'taki gibi tek yatay satırda metni kadar yer kaplar.
- **Tam Türkçe Karakter ve HTML Entity Düzeltmesi**: Tüm arayüz ekranlarında eksik Türkçe karakterler (`Mağaza`, `Kütüphane`, `Kontrolcüler`, `Çevrimiçi`, `Yüklü Oyunların`, `Seç / Başlat`, `Sekme Değiştir`, `Çekirdek Hazır`) geri getirildi; `&amp;`, `&quot;`, `&#39;` karakterleri temizlenir.
- **Archive.org Tapınak İkonu Kaldırıldı & Tekilleştirme**: `archive.org/services/img` kapak URL'si engellendi, eski önbellek temizlenir; tekrarlayan kopyalar (`dino` / `Cadillacs & Dinosaurs Mustafa`) ve yanlış platform sonuçları (`for PC`, `PS2`) filtrelenir.
- **FBNeo Eksik Parent / BIOS Denetimi**: `FbneoParentResolver` ile klon/Neo Geo/CPS2 oyunları açılmadan önce eksik `captcomm.zip`, `neogeo.zip`, `qsound_hle.zip` bağımlılıkları denetlenir; katalogda varsa otomatik indirilir, yoksa net hata mesajı verilir.
- **Commodore 64 (C64) Platform Desteği**: `vice_x64_libretro` çekirdeği, `.d64/.t64/.prg/.crt/.tap/.g64/.zip` uzantıları, `/roms/c64/` klasörü ve `Commodore_-_64` kapak/ekran görüntüsü hattı eklendi; CI'da 9/9 gerçek çekirdek doğrulandı.

## [0.1.5] - 2026-12-20

### Eklenenler ve Kok Neden Duzeltmeleri
- **FBNeo Romset Korumasi**: ZIP icerigi denetlenerek konsol ROM'lari dogru platforma cikarilir; gercek FBNeo romsetleri acilmadan kisa adiyla saklanir.
- **Oyun Ekran / Goruntu Ayarlari**: Kucuk pencere sorunu (`RawImage` tam boyut) giderildi; Tam Ekran/Cercevesiz/Pencere, 4:3/16:9/Doldur ve Keskin/Yumusak/CRT ayarlari kalici hale getirildi.
- **Hizli Baslangic Kaliciligi**: `settings.json` icinde `onboardingCompleted` saklanir; yalnizca ilk acilista gorunur.
- **Netflix Tarzi Profil Secimi**: Avatar rengi, profil fotografi, isim ve PIN duzenleme destekli modern profil ekrani.
- **Gercek TR/EN Dil Ayari ve 6 Bolumlu Ayarlar**: `AppSettingsService` + `AppStrings` ile anlik dil degisimi ve canli ilerlemeli GitHub Releases guncelleme sistemi.
- **PC Klavye Modu ve `HardwareKeyboard` Duzeltmesi**: Kontrolculere `Klavye (PC)` modu eklendi, focus kaybi olmadan tus atama ve emulatore iletim saglandi.

## [0.1.4] - 2026-12-20

### E2E Dogrulama ve Kok Neden Duzeltmeleri
- **Native 8/8 Cekirdek E2E Testi**: `exon_bridge_e2e.exe` ile 8/8 libretro cekirdegi gercek `exon_bridge.dll` uzerinden yuklenip NES & Atari 2600 ROM'lariyla kare, ses ve SaveState dogrulandi.
- **Libretro Kapak/Snap Duzeltmesi**: 404 donen `thumbnails.libretro.com` yolu yerine 8/8 dogrulanmis `raw.githubusercontent.com/libretro-thumbnails/.../master/` kullanildi.
- **Archive.org Gercek Metadata + Arama**: Gercek aciklama, yil, gelistirici, tur ve kapak URL'si (`archive.org/services/img/`) cekilir; Magaza arama cubugu her zaman gorunur.

## [0.1.3] - 2026-12-20

### Kok Neden Duzeltmeleri
- **C++17 Libretro Koprusu**: Tam `cb_environment`, `need_fullpath`, `0RGB1555/RGB565/XRGB8888 -> RGBA8888`, Windows `winmm` canli stereo ses cikisi ve `exon_get_last_error()` hata raporlama.
- **Cekirdek Dogrulamasi**: 8 sistem cekirdegi Windows/Android buildbot uzerinde dogrulandi (`fceumm_libretro`, `pcsx_rearmed_libretro` vb.).
- **Otomatik Kapak ve Metadata**: `MediaMetadataService` uygulamaya baglandi; `thumbnails.libretro.com` uzerinden kapak ve ekran goruntusu otomatik onbelleklenir.
- **Kalici Kontrolcu ve Atari Kolu**: `ControllerService` diske kalici kaydeder, Atari Kolu modunda sema/tus listesi anlik degisir ve emulatore dogrudan uygulanir.
- **Gercek Acilis Yuklenme Ekrani**: Sahte bekleme ve atlama metni kaldirildi; gercek baslatma adimlari ilerleme cubuguyla yurutulur.

## [0.1.2] - 2026-12-20

### Eklenenler ve Duzeltmeler
- **Prototip ile Birebir Konsol Arayuzu**: Tam ekran Hero Backdrop, 3:4 kapak ve 16:8 platform sanati (`ExonGameCover`, `ExonHeroBackdrop`, `ExonPlatformBanner`), `[Q]`/`[E]` omuz tuslu ust bar, alt Console Legend bari, Steam bolunmus kutuphane ve sol menulu Ayarlar ekrani.
- **Bos Ornek Oyunlar Kaldirildi**: Baslangicta uydurma oyunlar gosterilmez; kullanicinin ekledigi kaynaklar ve yerel `/roms/` klasoru taranir.
- **HTML ROM Sitesi + Archive.org + JSON Tarayici**: Ayarlar > ROM Kaynaklari'ndan eklenen herhangi bir HTML dizin veya ROM indirme sitesi dogrudan Magaza aramasina ve tek tikla indirme kuyruguna baglanir; kaynaklar diske kalici kaydedilir.
- **ZIP Cikarma, On-Demand Cekirdek Bekleme ve FFI Yol Duzeltmesi**: Cikarilan gercek ROM/DLL yolunun cozulmesi ve `CoreManager.ensureCoreReady` indirme tamamlanma beklemesi.

## [0.1.1] - 2026-12-20

### Eklenenler ve Duzeltmeler
- **Windows Inno Setup Kurucusu**: `exoncore-windows-setup.exe` kurulum paketi ve uygulama ici sessiz guncelleme (`/VERYSILENT /NORESTART`) akisi.
- **Canli Libretro Video Tamponu ve Giris**: `exon_get_frame_info` + `exon_get_video_buffer` FFI baglamasi, RGB565/XRGB8888 -> RGBA8888 canli cizim (`RawImage`) ve klavye/dokunmatik port 0 girisi.
- **Android Native `.so` ve Imzali Release CI**: `--project-name exoncore` scaffold duzeltmesi, `arm64-v8a` `libexon_bridge.so` derleme adimi, `ic_launcher` + `LaunchTheme` manifest tamamlanmasi ve imzali `exoncore-mobile.apk` / `exoncore-tv.apk` uretimi.

## [0.1.0] - 2026-12-20

ExonCore'un ilk cok platformlu native surumu.

### Mimari ve Platform Hedefleri
- **Ortam Secimsiz Build Flavor Sistemi**: `mobile` (Android Telefon/Tablet), `tv` (Android TV / TV Box) ve `windows` (Windows PC x64) hedefleri icin derleme zamaninda sabitlenen `BuildTargetConfig` yapisi.
- **Android Flavor Yapilandirmasi**: `mobile` icin dokunmatik konsol kabugu ve oyun ici sanal kontrolcu katmani; `tv` icin Leanback Launcher (`LEANBACK_LAUNCHER`), TV banner ve 10-Foot arayuz olcegi.
- **Gercek Android Release Imzalama**: `android/key.properties` ve GitHub Actions Secrets (`ANDROID_KEYSTORE_BASE64`) destekli RSA-2048 imzali release APK derleme altyapisi.
- **Native C/C++17 libretro FFI Koprusu**: `exon_bridge.dll` (Windows) ve `libexon_bridge.so` (Android) uzerinden dinamik cekirdek yukleme, video/ses/giris tamponlari ve profil bazli izole Save State destegi.

### Arayuz ve Kullanici Deneyimi
- **Konsol Acilis Animasyonu ve "Kim Oynuyor?" Profilleri**: 2.4 sn atlanabilir acilis ekrani; coklu hesap ekleme/duzenleme/silme, opsiyonel SHA-256 PIN korumasi, hesap bazli favoriler ve hem "Bu Hesap" hem "Toplam Sure" oynama suresi gosterimi.
- **Deterministik Kurulum Sihirbazi**: Ortam secimi olmadan 4 adimli (Dil, Dizin/Yazma Yetkisi Kontrolu, Kontrolcu Hazirligi, Katalog URL) state machine.
- **Oyunlar ve Steam Tarzi Kutuphane**: Dinamik Hero, sessiz video onizleme (`preview.mp4`) / Hero gorsel dususu, bolunmus kutuphane gorunumu ve acilir Indirme Kuyrugu cekmecesi.
- **Kontrolculer ve 2B D-Pad Navigasyon**: 5 Oyuncu Gamepad + 2 TV Kumandasi slotu, Modern Gamepad / Klasik Atari-Arcade / TV Kumandasi vektor semalari, canli tus atama ve metin kutusu kilitli `Yon / Enter / Esc / Q-E` navigasyonu.
- **Oyun Ici Hizli Menu ve Mobil Sanal Kontrolcu**: `Esc` ile acilan Hizli Menu (Devam Et, Hizli Kaydet, Son Kaydi Yukle, Oyundan Cik) ve yalnizca `mobile` flavor'da otomatik gorunen saydamligi ayarlanabilir sanal kontrolcu.

### Servisler, Indirme ve Otomasyon
- **Magaza, Anlik Arama ve HTTP Range Indirme Motoru**: Isim/platform/tur/etiket bazli anlik arama, Archive.org & JSON katalog tarayici, No-Intro ad temizleyici, HTTP `Range` Resume, MB/sn hiz, ETA, SHA-256 dogrulama ve ZIP cikarma.
- **Ihtiyac Aninda Cekirdek (On-Demand Core)**: 8 sistem icin moduler cekirdek indirme ve hazirlama servisi.
- **Medya ve Turkce Metadata Boru Hatti**: `/media/{platform}/{game_id}/` altinda kapak, hero, video onizleme ve orijinal metinden izole `meta_tr.json` Turkce ceviri onbellegi.
- **GitHub Releases CI/CD ve Uygulama Ici Guncelleme**: Her `v*.*.*` etiketinde `exoncore-mobile.apk`, `exoncore-tv.apk`, `exoncore-windows.zip` ve `SHA256SUMS.txt` ureten otomatik workflow ve uygulama ici guncelleme servisi.
