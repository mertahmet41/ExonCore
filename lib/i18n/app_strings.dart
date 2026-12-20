/// Gercek i18n ceviri sozlugu (TR / EN).
/// Dil degistirildiginde uygulama genelindeki tum metinler anlik olarak degisir.
class AppStrings {
  const AppStrings(this.lang);
  final String lang;

  bool get isEn => lang == 'en';

  String get tabGames => isEn ? 'Games' : 'Oyunlar';
  String get tabStore => isEn ? 'Store' : 'Magaza';
  String get tabLibrary => isEn ? 'Library' : 'Kutuphane';
  String get tabPlatforms => isEn ? 'Platforms' : 'Platformlar';
  String get tabControllers => isEn ? 'Controllers' : 'Kontrolculer';
  String get tabSettings => isEn ? 'Settings' : 'Ayarlar';

  String get downloads => isEn ? 'Downloads' : 'Indirmeler';
  String get online => isEn ? 'Online' : 'Cevrimici';
  String get offline => isEn ? 'Offline' : 'Cevrimdisi';
  String get switchProfile => isEn ? 'Switch Profile' : 'Profil Degistir';

  String get legendNavigate => isEn ? 'Navigate' : 'Gezin';
  String get legendSelect => isEn ? 'Select / Launch' : 'Sec / Baslat';
  String get legendTabs => isEn ? 'Switch Tab' : 'Sekme Degistir';
  String get legendBack => isEn ? 'Back' : 'Geri';

  String get whoIsPlaying => isEn ? 'Who is playing?' : 'Kim oynuyor?';
  String get manageProfiles => isEn ? 'Manage Profiles' : 'Profilleri Yonet';
  String get doneManaging => isEn ? 'Done' : 'Bitti';
  String get addProfile => isEn ? 'Add Profile' : 'Profil Ekle';
  String get editProfile => isEn ? 'Edit Profile' : 'Profili Duzenle';

  String get play => isEn ? 'Play' : 'Oyna';
  String get install => isEn ? 'Install' : 'Yukle';
  String get favorite => isEn ? 'Favorite' : 'Favori';
  String get searchOnline => isEn ? 'Search Online' : 'Cevrimici Ara';
  String get settingsGeneral => isEn ? 'General & Language' : 'Genel ve Dil';
  String get settingsDisplay => isEn ? 'Display & Video' : 'Ekran ve Goruntu';
  String get settingsSources => isEn ? 'ROM Sources & Catalog' : 'ROM Kaynaklari ve Katalog';
  String get settingsCores => isEn ? 'System Cores' : 'Sistem Cekirdekleri';
  String get settingsStorage => isEn ? 'Storage & Cache' : 'Depolama ve Onbellek';
  String get settingsUpdates => isEn ? 'Updates & System' : 'Guncelleme ve Sistem';

  String get quickMenuResume => isEn ? 'Resume Game' : 'Oyuna Devam Et';
  String get quickMenuSave => isEn ? 'Quick Save (Slot 1)' : 'Hizli Kaydet (Slot 1)';
  String get quickMenuLoad => isEn ? 'Load Last Save' : 'Son Kaydi Yukle';
  String get quickMenuExit => isEn ? 'Exit to Console Shell' : 'Oyundan Cik ve Kabuga Don';
}
