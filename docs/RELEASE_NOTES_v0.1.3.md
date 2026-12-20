## ExonCore v0.1.3

ExonCore v0.1.3; emulasyon cekirdek koprusunu, ses/goruntu boru hattini, kapak/bilgi otomatik onbellekleme sistemini, kalici Atari Kolu kontrolcu yapisini ve gercek baslatma yuklenme ekranini kok nedenleriyle birlikte yeniden kurar.

### Indirilebilir Paketler

| Dosya | Hedef | Aciklama |
| --- | --- | --- |
| `exoncore-windows-setup.exe` | Windows PC (x64) | Inno Setup kurucusu; gercek sesli (`winmm`) C++17 `exon_bridge.dll` libretro FFI koprusu dahil. |
| `exoncore-mobile.apk` | Android Telefon / Tablet | Imzali release APK; `arm64-v8a` `libexon_bridge.so` + oyun ici sanal kontrolcu katmani. |
| `exoncore-tv.apk` | Android TV / TV Box | Imzali release APK; Leanback Launcher, 10-Foot olcek ve tam D-Pad kumanda gezintisi. |
| `SHA256SUMS.txt` | Dogrulama | Tum paketlerin SHA-256 butunluk ozetleri. |

### v0.1.3 Kok Neden Cozumleri

- **Calisan C++17 Libretro Koprusu ve Gercek Ses**: `cb_environment` (system/save/assets dizinleri, pixel format, can_dupe, variables, geometry), `need_fullpath` destegi (PS1/PSP/Arcade), `0RGB1555/RGB565/XRGB8888 -> RGBA8888` donusumu, Windows `waveOut` (`winmm.lib`) canli stereo ses ve `exon_get_last_error()` ile net hata raporlama.
- **Dogrulanmis Cekirdekler (8/8 HTTP 200)**: NES icin `fceumm_libretro`, PS1 icin dahili HLE destekli `pcsx_rearmed_libretro`, Atari `stella`, SNES `snes9x`, GBA `mgba`, Genesis `genesis_plus_gx`, PSP `ppsspp`, Arcade `fbneo`.
- **Magaza Canli Arama ve Otomatik Kapak/Bilgi**: Ekli HTML/Archive.org/JSON kaynaklarda anlik arama + dogrudan Archive.org canli arama + `thumbnails.libretro.com` uzerinden otomatik kapak (`cover.png`) ve ekran goruntusu (`hero.png`) onbellekleme.
- **Kalici Kontrolcu ve Atari Kolu Modu**: `ControllerService` (`controllers.json`) ile Modern Gamepad ve Atari Kolu (Arcade/Joystick) arasinda anlik degisen sema + tus listesi; atanan tuslar dogrudan emulatore uygulanir.
- **Gercek Animasyonlu Yuklenme Ekrani**: "Atlamak icin tiklayin" ve sahte bekleme kaldirildi; dizin yetkisi, native kopru, profil/kontrolcu, kutuphane ve ag kontrolleri gercek ilerleme cubuguyla yurutulur.
