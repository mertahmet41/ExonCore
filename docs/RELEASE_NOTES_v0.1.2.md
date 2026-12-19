## ExonCore v0.1.2

ExonCore v0.1.2; arayuzu onaylanmis konsol kabugu prototipiyle birebir esitler, sahte/bos ornek oyunlari kaldirir ve Ayarlar > ROM Kaynaklari'ndan eklenen gercek ROM indirme sitelerinin (HTML dizin listeleri, Archive.org koleksiyonlari, JSON kataloglar) dogrudan Magaza aramasinda gorunup indirilmesini ve calismasini saglar.

### Indirilebilir Paketler

| Dosya | Hedef | Aciklama |
| --- | --- | --- |
| `exoncore-windows-setup.exe` | Windows PC (x64) | Inno Setup kurucusu; Baslat Menusu/Masaustu kisayolu, kaldirici ve native `exon_bridge.dll` libretro FFI koprusu dahil. |
| `exoncore-mobile.apk` | Android Telefon / Tablet | Imzali release APK; dokunmatik konsol kabugu ve oyun ici ozellestirilebilir sanal kontrolcu katmani. |
| `exoncore-tv.apk` | Android TV / TV Box | Imzali release APK; Leanback Launcher, TV banner, 10-Foot olcek ve tam D-Pad kumanda gezintisi. |
| `SHA256SUMS.txt` | Dogrulama | Tum paketlerin SHA-256 butunluk ozetleri. |

### v0.1.2 Yenilikleri ve Duzeltmeler

- **Prototip ile Birebir Konsol Kabugu**: Ust bar (ExonCore altigen logosu, `[Q]`/`[E]` 6 sekme, indirme/ag/saat/avatar), alt Console Legend bari, dinamik Hero Backdrop + 3:4 geometrik kapak sanati, Steam bolunmus Kutuphane, 4 sutunlu gorsel Platformlar ve 5 bolumlu sol menulu Ayarlar ekrani.
- **Sahte/Bos Oyunlar Kaldirildi**: Acilista bos/calismayan ornek oyunlar gelmez; yalnizca kullanicinin ekledigi gercek kaynaklardaki ve yerel `/roms/{platform}/` dizinindeki oyunlar gosterilir.
- **Gercek ROM Indirme Sitesi Tarayicisi**: Archive.org, JSON katalog ve herhangi bir HTML dizin / ROM indirme sitesi (`<a href>`) taranir, kalici olarak `sources.json`/`catalog.json` dosyasina kaydedilir ve dogrudan Magaza anlik aramasinda listelenir.
- **Calisan ZIP Cikarma, Cekirdek Bekleme ve DLL Yukleme**: Indirilen `.zip` ROM/cekirdek dosyalari gercek cikarilan dosya yoluna baglanir; oyun baslatilirken cekirdek indirmesi tamamlanana kadar beklenir ve Windows `exon_bridge.dll` dogrudan exe yanindan yuklenir.
