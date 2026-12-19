# Changelog

Tum onemli degisiklikler bu dosyada Semantik Surumleme (SemVer `vMAJOR.MINOR.PATCH`) standardina gore belgelenir.

## [0.1.0] - 2026-12-20

### Eklenenler
- **Flavor Tabanli Cok Platformlu Mimari**: `mobile` (Android telefon/tablet + oyun ici sanal kontrolcu), `tv` (Android TV Leanback launcher + 10-Foot olcek) ve `windows` (PC + `exon_bridge.dll`) hedefleri.
- **Acilis ve Profil Sistemi**: Sade konsol acilis animasyonu, "Kim oynuyor?" profil secimi, opsiyonel PIN (SHA-256), hesap bazli favoriler, izole save state klasorleri ve hesap/toplam oynama suresi takibi.
- **Deterministik Kurulum Sihirbazi**: Ortam secimi olmadan 4 adimli (Dil, Dizin/Yazma Yetkisi Kontrolu, Kontrolcu Hazirligi, Katalog URL) state machine.
- **Magaza, Arama ve Indirme Motoru**: Anlik arama cubugu, platform/siralama/indirilebilirlik filtreleri, No-Intro ROM ad temizleyici, Archive.org & JSON katalog tarayici, HTTP `Range` Resume, SHA-256 dogrulama ve ZIP cikarma.
- **Medya ve Ceviri Boru Hatti**: `/media/{platform}/{game_id}/` altinda kapak, hero, `preview.mp4` video onizleme ve `meta_tr.json` Turkce ceviri onbellegi.
- **Native C/C++17 libretro FFI Koprusu**: Dinamik cekirdek yukleme, video/ses/giris tamponlari ve Save State dosya arayuzu.
- **Kontrolculer**: 5 Gamepad + 2 TV Kumandasi slotu, vektor semalar, canli tus atama ve 2B D-Pad navigasyon.
- **GitHub Releases CI/CD ve Uygulama Ici Guncelleme**: `exoncore-mobile.apk`, `exoncore-tv.apk`, `exoncore-windows.zip` ve `SHA256SUMS.txt` ureten release workflow ve uygulama ici guncelleme servisi.
