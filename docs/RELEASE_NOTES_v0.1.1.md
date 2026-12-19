## ExonCore v0.1.1

ExonCore v0.1.1; Windows icin tek tikla kurulan **Inno Setup kurucusu (`exoncore-windows-setup.exe`)**, canli C/C++17 libretro video tamponu cizimi (`RawImage`), Android `arm64-v8a` native `.so` koprusu ve imzali `exoncore-mobile.apk` / `exoncore-tv.apk` paketleriyle yayinlandi.

### Indirilebilir Paketler

| Dosya | Hedef | Aciklama |
| --- | --- | --- |
| `exoncore-windows-setup.exe` | Windows PC (x64) | Inno Setup kurucusu; Baslat Menusu/Masaustu kisayolu, kaldirici ve native `exon_bridge.dll` libretro FFI koprusu dahil. |
| `exoncore-mobile.apk` | Android Telefon / Tablet | Imzali release APK; dokunmatik konsol kabugu ve oyun ici ozellestirilebilir sanal kontrolcu katmani (D-Pad, A/B/X/Y, L/R, Menu). |
| `exoncore-tv.apk` | Android TV / TV Box | Imzali release APK; Leanback Launcher, TV banner, 10-Foot olcek ve tam D-Pad kumanda gezintisi (sanal tus kapali). |
| `SHA256SUMS.txt` | Dogrulama | Tum paketlerin SHA-256 butunluk ozetleri. |

### v0.1.1 Yenilikleri ve Duzeltmeler

- **Windows Inno Setup Kurucusu**: `exoncore-windows-setup.exe` kurulum paketi ve sessiz uygulama ici guncelleme (`/VERYSILENT /NORESTART`) destegi.
- **Canli Libretro Video Tamponu ve Giris**: `exon_get_frame_info` + `exon_get_video_buffer` FFI baglamasi, RGB565/XRGB8888 -> RGBA8888 donusumu ile oyun ici canli goruntu ve klavye/dokunmatik port 0 girisi.
- **Android Imzali APK ve Runner Duzeltmesi**: `--project-name exoncore` scaffold duzeltmesi, cift `MainActivity` cakisma onlemi, `mipmap/ic_launcher` + `LaunchTheme` manifest tamamlanmasi ve imzali `mobile`/`tv` release APK derlemesi.
- **Sifir Ortam Secimi ve Sifir Emoji**: Tum platformlar kendi flavor kurallariyla acilir; kod, arayuz ve belgelerde sifir emoji politikasi korunur.

### Dogrulama
```powershell
Get-FileHash .\exoncore-windows-setup.exe -Algorithm SHA256
```
