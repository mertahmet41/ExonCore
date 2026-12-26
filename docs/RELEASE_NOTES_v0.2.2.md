# ExonCore 0.2.2

## Oyunlar ve kütüphane

- Ayarlar → Ana Sayfa menüsünden bölümleri açıp kapatın, oklarla sıralayın ve satır başına 4, 8, 12 veya 20 oyun seçin. Her başlık ana sayfada bir kez gösterilir.
- Kütüphane → Oyunu sil seçeneği onaydan sonra seçilen oyun dosyasını kaldırır. Profil, kayıtlar ve varsa ek disk parçaları korunur.
- Kayıt yuvaları ve küçük resimler kütüphanede görüntülenir. Kapaklar ana sayfa, kütüphane ve mağazada yüklenir.

- Tuş atama sırasında kontrolcü şemasında ilgili tuş vurgulanır. İndirme ilerlemesi hareketli çizgilerle gösterilir.

## Mağaza ve indirmeler

- Mağaza → Hazır kataloglar menüsünden [RetroBrews](https://github.com/retrobrews) veya [Libretro](https://buildbot.libretro.com/assets/cores/) için platform seçin. Oyun listeleri kaynaktan okunur. İndirme yalnızca seçtiğiniz oyuna uygulanır.
- XML oyun listelerinde ad, açıklama, tarih, geliştirici ve görsel bağlantıları desteklenir. RetroBrews listesindeki hatalı yollar düzeltildi ve dosyası olmayan kayıt filtrelendi.
- Arama kutusuna doğrudan bir HTTPS oyun dosyası, HTML dizini veya JSON katalog adresi yapıştırıp Enter’a basın. ZIP için hedef platformu seçin. Alternatif kaynağın aynı platform ve başlığı kullanması gerekir.
- Resim ve katalog dosyaları oyun listesinden ayıklanır. Yarım kalan indirmelerde HTTP 416 alınırsa aktarım baştan denenir. Web doğrulama sayfaları oyun olarak kurulmaz.
- İndirmeler panelinde aktarım hızı, kalan süre, hata ve kuyruk bilgileri yer alır.

## Kurulum ve uyumluluk

Windows x64 için EXE, ARM64 Android telefon ve TV için ayrı imzalı APK’lar sunulur. 0.1.7 veya daha eski Android sürümlerinde imza değişikliği nedeniyle kaldırma gerekirse önce profilleri ve kayıtları yedekleyin.

Oyunlar ve BIOS dosyaları pakete dahil değildir. Yalnızca kullanım hakkınız olan dosyaları kullanın. Giriş veya tarayıcı doğrulaması isteyen kaynaklar, eksik ROM setleri ve desteklenmeyen biçimler çalışmayabilir. Fiziksel Android telefon ve TV testleri tamamlanmadı. Arayüz cihazlara göre farklılaşır.
