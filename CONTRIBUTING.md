# ExonCore Katki Kilavuzu

ExonCore projesine katki saglamak icin asagidaki kurallara uyun:

## Kod ve Tasarim Kurallari
1. **Emoji Kullanimi Yasaktir**: Kod, yorum, arayuz metinleri, commit mesajlari ve dokumanlarda emoji kullanmayin.
2. **Tasarim Dili**: Derin grafit/antrasit (`#0D0F12`, `#14171C`), mat gri (`#1C2026`) ve tek vurgu kobalt (`#3B82F6`) paletine sadik kalin.
3. **Flavor Ayrimi**: Platforma ozel davranislari kullaniciya sormak yerine `BuildTargetConfig` (`mobile`, `tv`, `windows`) uzerinden yonetin.
4. **Test Zorunlulugu**: Pull Request oncesinde `flutter analyze` ve `flutter test` komutlarinin hatasiz gectigini dogrulayin.

## Commit ve Surumleme
- Semantik Surumleme (`vX.Y.Z`) kullanilir.
- Yeni bir surum yayinlamak icin `pubspec.yaml` ve `CHANGELOG.md` guncellendikten sonra `vX.Y.Z` etiketi (tag) itilir; GitHub Actions otomatik olarak tum hedef paketleri ve `SHA256SUMS.txt` dosyasini yayinlar.
