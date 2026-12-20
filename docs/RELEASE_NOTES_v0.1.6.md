# ExonCore v0.1.6

Bu sürüm, orijinal mockup arayüzüyle birebir görsel uyumu, eksik Türkçe karakterlerin ve HTML entity hatalarının tamamen giderilmesini, Archive.org tapınak ikonunun kaldırılmasını, FBNeo eksik parent/BIOS çözümlemesini ve Commodore 64 (C64) platform desteğini içerir.

## Yenilikler ve Kök Neden Düzeltmeleri
- **Kompakt Yatay Hero Rozetleri**: `ExonBadge` içindeki tam genişlik sarmalama hatası giderildi; `[ARCADE] [Tür • Yıl] [● Çekirdek Hazır]` rozetleri tek yatay satırda hizalanır.
- **Türkçe Karakterler ve HTML Entity Çözümleme**: Tüm sekmeler, butonlar ve alt tuş rehberi tam UTF-8 Türkçe karakterlerle güncellendi (`Mağaza`, `Kütüphane`, `Kontrolcüler`, `Çevrimiçi`, `Yüklü Oyunların`, `Seç / Başlat`, `Sekme Değiştir`). Açıklama ve başlıklardaki `&amp;`, `&#39;` karakterleri otomatik çözümlenir.
- **Archive.org Tapınak İkonu Kaldırıldı & Kopya Temizliği**: `archive.org/services/img` URL'leri engellendi ve eski sürümden kalan tapınak ikonu önbelleği açılışta temizlenir. Tekrarlayan oyun kopyaları ve yanlış platform (`for PC`, `PS2`) sonuçları otomatik filtrelenir.
- **FBNeo Eksik Parent / BIOS Denetleyici**: `FbneoParentResolver` ile Arcade oyunları başlatılmadan önce gerekli parent/BIOS paketleri (`captcomm.zip`, `neogeo.zip`, `qsound_hle.zip` vb.) kontrol edilir; katalogda varsa otomatik indirilir, yoksa kullanıcıya eksik dosya adı net şekilde bildirilir.
- **Commodore 64 (C64) Desteği**: `vice_x64_libretro` çekirdeği, `.d64/.t64/.prg/.crt/.tap/.g64/.zip` desteği, `/roms/c64/` dizini ve `Commodore_-_64` kapak kaynağı entegre edildi. Windows CI'da 9/9 gerçek libretro çekirdeği doğrulandı.
- **Mevcut Çekirdek ve Arayüz Özellikleri**: Netflix tarzı profil seçimi ve düzenleme, kalıcı Hızlı Başlangıç, gerçek TR/EN dil ayarı, oyun ekran/görüntü ayarları (Tam Ekran/Çerçevesiz/Pencere, 4:3/16:9/Doldur, Keskin/Yumuşak/CRT), PC Klavye kontrolcü modu ve canlı ilerlemeli GitHub Releases güncelleyici.

## Paketler
- `exoncore-windows-setup.exe` — Windows 10/11 (x64) kurulum sihirbazı (C++17 libretro köprüsü dahil)
- `exoncore-mobile.apk` — Android Telefon / Tablet (imzalı, dokunmatik sanal kontrolcü etkin)
- `exoncore-tv.apk` — Android TV / TV Box (imzalı, Leanback + 10-foot kumanda odaklı)
- `SHA256SUMS.txt` — Tüm paketlerin SHA-256 doğrulama özetleri
