## ExonCore v0.1.4

ExonCore v0.1.4; canli uctan uca (E2E) dogrulama sirasinda tespit edilen kapak URL 404, Archive.org arama sorgusu ve bos Magaza arama cubugu hatalarini kok nedenleriyle giderir ve CI icinde gercek 8/8 libretro cekirdek + gercek ROM/Frame/SaveState testiyle dogrulanmistir.

### Indirilebilir Paketler

| Dosya | Hedef | Aciklama |
| --- | --- | --- |
| `exoncore-windows-setup.exe` | Windows PC (x64) | Inno Setup kurucusu; 8/8 cekirdekle canli dogrulanmis C++17 `exon_bridge.dll` (winmm ses dahil). |
| `exoncore-mobile.apk` | Android Telefon / Tablet | Imzali release APK; `arm64-v8a` `libexon_bridge.so` + oyun ici sanal kontrolcu katmani. |
| `exoncore-tv.apk` | Android TV / TV Box | Imzali release APK; Leanback Launcher, 10-Foot olcek ve tam D-Pad kumanda gezintisi. |
| `SHA256SUMS.txt` | Dogrulama | Tum paketlerin SHA-256 butunluk ozetleri. |

### v0.1.4 Dogrulanmis Duzeltmeler

- **Gercek 8/8 Cekirdek + ROM E2E Dogrulamasi**: `exon_bridge_e2e` ile 8/8 cekirdek (`stella`, `fceumm`, `snes9x`, `mgba`, `genesis_plus_gx`, `pcsx_rearmed`, `ppsspp`, `fbneo`) gercek `exon_bridge.dll` uzerinden yuklendi; NES ve Atari 2600 ROM'lariyla canli kare render, RGBA tamponu, ses yolu ve SaveState/LoadState dogrulandi.
- **Kapak ve Ekran Goruntusu URL Duzeltmesi**: 404 donen eski URL yerine 8/8 dogrulanmis `raw.githubusercontent.com/libretro-thumbnails/<Repo>/master/Named_Boxarts` + `Named_Snaps` ve Archive.org `services/img` baglandi.
- **Gercek Archive.org Metadata ve Canli Arama**: Arama sorgusu gercek ROM iceren koleksiyonlara odaklandi; Archive.org `metadata` icindeki gercek aciklama, cikis yili, gelistirici ve tur bilgileri otomatik okunur.
- **Magaza Arama Cubugu Her Zaman Erisilebilir**: Kaynak eklenmeden once bile Magaza ustundeki arama cubugundan dogrudan cevrimici arama yapilabilir.
