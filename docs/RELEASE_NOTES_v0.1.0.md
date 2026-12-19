## ExonCore v0.1.0

ExonCore'un ilk cok platformlu native surumu yayinlandi. Bu surum; Android Mobil, Android TV / TV Box ve Windows PC icin ayri optimize edilmis paketleri, C/C++17 FFI libretro cekirdek koprusunu ve uygulama ici otomatik guncelleme altyapisini icerir.

### Indirilebilir Paketler

| Dosya | Hedef | Aciklama |
| --- | --- | --- |
| `exoncore-mobile.apk` | Android Telefon / Tablet | Imzali release APK; dokunmatik konsol kabugu ve oyun ici ozellestirilebilir sanal kontrolcu katmani (D-Pad, A/B/X/Y, L/R, Menu). |
| `exoncore-tv.apk` | Android TV / TV Box | Imzali release APK; Leanback Launcher, TV banner, 10-Foot olcek ve tam D-Pad kumanda gezintisi (sanal tus kapali). |
| `exoncore-windows.zip` | Windows PC (x64) | Tasinabilir Windows surumu; native `exon_bridge.dll` libretro FFI koprusu dahil. |
| `SHA256SUMS.txt` | Dogrulama | Tum paketlerin SHA-256 butunluk ozetleri. |

### Bu Surumde Neler Var?

- **Acilis ve "Kim Oynuyor?" Coklu Profilleri**: Sade konsol acilis animasyonu, coklu hesap olusturma, opsiyonel PIN korumasi, hesap bazli izole save state klasorleri ve oyun bazli "Bu Hesap / Toplam Sure" takibi.
- **Ortam Secimsiz Kurulum Sihirbazi**: Dil, gercek dizin yazma yetkisi kontrolu, kontrolcu hazirligi ve opsiyonel ROM katalog URL adimlariyla 4 adimli deterministik kurulum.
- **Magaza, Anlik Arama ve HTTP Range Indirme Motoru**: Anlik arama cubugu, platform/siralama/indirilebilirlik filtreleri, Archive.org & JSON katalog tarayici, No-Intro ad temizleme, baglanti kopunca kaldigi yerden devam (HTTP `Range`), SHA-256 dogrulama ve ZIP cikarma.
- **Ihtiyac Aninda Cekirdek (On-Demand Core)**: Atari 2600/7800, NES, SNES, GB/GBA, Sega Genesis, PS1, PSP ve MAME/Arcade cekirdekleri ilk kullanimda otomatik indirilir.
- **Medya ve Turkce Metadata Boru Hatti**: `/media/{platform}/{game_id}/` altinda kapak, hero, sessiz oyun ici video onizleme (`preview.mp4`) ve `meta_tr.json` Turkce ceviri onbellegi.
- **5+2 Kontrolcu Sistemi**: 5 Oyuncu Gamepad + 2 TV Kumandasi slotu, vektor semalar, canli tus atama ve 2B D-Pad navigasyon.
- **Uygulama Ici Guncelleme**: Ayarlar altindan yeni surum kontrolu, SHA-256 dogrulama ve platforma ozel otomatik kurulum akisi.

### Dogrulama
Indirdiginiz dosyanin butunlugunu `SHA256SUMS.txt` ile dogrulayabilirsiniz:
```powershell
Get-FileHash .\exoncore-windows.zip -Algorithm SHA256
```
