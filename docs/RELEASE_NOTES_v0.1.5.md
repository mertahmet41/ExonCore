## ExonCore v0.1.5

ExonCore v0.1.5; Hizli Baslangic kaliciligi, Netflix tarzi profil secme/duzenleme ekrani, gercek TR/EN dil ayari, tam boyutlu oyun ekran/goruntu ayarlari, FBNeo "Romset is unknown" kok neden cozumu, PC Klavye kontrolcu modu ve canli ilerlemeli GitHub Releases guncelleme sistemiyle yayinlandi.

### Indirilebilir Paketler

| Dosya | Hedef | Aciklama |
| --- | --- | --- |
| `exoncore-windows-setup.exe` | Windows PC (x64) | Inno Setup kurucusu; 8/8 cekirdekle canli dogrulanmis C++17 `exon_bridge.dll` dahil. |
| `exoncore-mobile.apk` | Android Telefon / Tablet | Imzali release APK; `arm64-v8a` `libexon_bridge.so` + oyun ici sanal kontrolcu katmani. |
| `exoncore-tv.apk` | Android TV / TV Box | Imzali release APK; Leanback Launcher, 10-Foot olcek ve tam D-Pad kumanda gezintisi. |
| `SHA256SUMS.txt` | Dogrulama | Tum paketlerin SHA-256 butunluk ozetleri. |

### v0.1.5 Yenilikleri ve Duzeltmeler

- **FBNeo "Romset is unknown" Cozumu**: Rastgele `.zip` arsivlerinin yanlislikla Arcade (FBNeo) olarak atanmasi engellendi; indirilen `.zip` icerigi denetlenerek konsol ROM'lari gercek platform klasorune cikarilir, gercek Arcade/FBNeo romsetleri ise acilmadan orijinal kisa dosya adiyla `/roms/arcade/` icine yerlestirilir.
- **Kucuk Oyun Penceresi Duzeltildi + Ekran/Goruntu Ayarlari**: `RawImage` tam boyutlu olceklendirme ile acilir; Tam Ekran/Cercevesiz/Pencere, 4:3/16:9/Ekrana Sigdir ve Keskin/Yumusatilmis/CRT filtreleri hem Ayarlar'dan hem oyun ici Hizli Menu'den anlik uygulanip kaydedilir.
- **Hizli Baslangic Kaliciligi**: `settings.json` uzerinde `onboardingCompleted` kalici tutulur; kurulum tamamlandiktan sonra sonraki acilislarda tekrar acilmaz.
- **Netflix Tarzi Profil Secimi ve Hesap Duzenleme**: Modern buyuk avatar kartlari, "Profilleri Yonet" modu, kullanici adi, avatar rengi, yerel profil fotografi ve PIN duzenleme.
- **Kapsamli Ayarlar + Gercek TR/EN Dil Degisimi**: 6 bolumlu Ayarlar menusu ve tum sekmeleri/menuleri anlik ceviren `AppStrings` i18n sistemi.
- **PC Klavye Kontrolcu Modu + Global Klavye Yakalama**: Modern Gamepad ve Atari Kolu yanina PC Klavye (WASD + J/K/U/I) modu eklendi; `HardwareKeyboard.instance` ile focus kaybi olmadan tus atama ve oyun ici kontrol saglandi.
- **Canli Ilerlemeli Guncelleme Sistemi**: GitHub Releases uzerinden yeni surum algilama, ust bar bildirimi, surum notlari ve gercek MB/yuzde ilerlemeli indirme/kurulum.
