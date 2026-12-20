/// Gerçek i18n çeviri sözlüğü (TR / EN).
/// Dil değiştirildiğinde uygulama genelindeki tüm metinler anlık olarak değişir.
class AppStrings {
  const AppStrings(this.lang);
  final String lang;

  bool get isEn => lang == 'en';

  String get tabGames => isEn ? 'Games' : 'Oyunlar';
  String get tabStore => isEn ? 'Store' : 'Mağaza';
  String get tabLibrary => isEn ? 'Library' : 'Kütüphane';
  String get tabPlatforms => isEn ? 'Platforms' : 'Platformlar';
  String get tabControllers => isEn ? 'Controllers' : 'Kontrolcüler';
  String get tabSettings => isEn ? 'Settings' : 'Ayarlar';

  String get downloads => isEn ? 'Downloads' : 'İndirmeler';
  String get online => isEn ? 'Online' : 'Çevrimiçi';
  String get offline => isEn ? 'Offline' : 'Çevrimdışı';
  String get switchProfile => isEn ? 'Switch Profile' : 'Profil Değiştir';

  String get legendArrows => isEn ? 'Arrow Keys' : 'Yön Tuşları';
  String get legendNavigate => isEn ? 'Navigate' : 'Gezin';
  String get legendSelect => isEn ? 'Select / Launch' : 'Seç / Başlat';
  String get legendTabs => isEn ? 'Switch Tab' : 'Sekme Değiştir';
  String get legendBack => isEn ? 'Back' : 'Geri';

  String get whoIsPlaying => isEn ? 'Who is playing?' : 'Kim oynuyor?';
  String get manageProfiles => isEn ? 'Manage Profiles' : 'Profilleri Yönet';
  String get doneManaging => isEn ? 'Done' : 'Bitti';
  String get addProfile => isEn ? 'Add Profile' : 'Profil Ekle';
  String get editProfile => isEn ? 'Edit Profile' : 'Profili Düzenle';

  String get play => isEn ? 'Play' : 'Oyna';
  String get install => isEn ? 'Install' : 'Yükle';
  String get favorite => isEn ? 'Favorite' : 'Favori';
  String get searchOnline => isEn ? 'Search Online' : 'Çevrimiçi Ara';
  String get settingsGeneral => isEn ? 'General & Language' : 'Genel ve Dil';
  String get settingsDisplay => isEn ? 'Display & Video' : 'Ekran ve Görüntü';
  String get settingsSources =>
      isEn ? 'ROM Sources & Catalog' : 'ROM Kaynakları ve Katalog';
  String get settingsCores => isEn ? 'System Cores' : 'Sistem Çekirdekleri';
  String get settingsStorage =>
      isEn ? 'Storage & Cache' : 'Depolama ve Önbellek';
  String get settingsUpdates =>
      isEn ? 'Updates & System' : 'Güncelleme ve Sistem';

  String get quickMenuResume => isEn ? 'Resume Game' : 'Oyuna Devam Et';
  String get quickMenuSave =>
      isEn ? 'Quick Save (Slot 1)' : 'Hızlı Kaydet (Slot 1)';
  String get quickMenuLoad => isEn ? 'Load Last Save' : 'Son Kaydı Yükle';
  String get quickMenuExit =>
      isEn ? 'Exit to Console Shell' : 'Oyundan Çık ve Kabuğa Dön';
}
