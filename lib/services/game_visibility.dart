import '../models/game.dart';
import '../models/platform_core.dart';
import 'arcade_content.dart';

/// Conservative text signals, plus platform-specific names for unlabelled ROMs.
/// Do not infer sexual content from a generic age or violence rating.
abstract final class GameVisibility {
  static final _adultName = RegExp(r'\b(?:adult|r18)\b|18\+');
  static final _signals = RegExp(
      r'\b(?:sex|sexual|sexy|xxx|nsfw|eroge|hentai|porn(?:o|ographic|ography)?|'
      r'ero[ -]?ge|erotic(?:a)?|erotik|pornografik|m\u00fcstehcen|mustehcen|'
      r'cinsel (?:i\u00e7erik\w*|icerik\w*|temalar?)|\u00e7\u0131plakl\u0131k|ciplaklik|'
      r'strip ?(?:poker|mahjong|tease|tavla)|striptease|adult (?:only|games?|content|version)|'
      r'nu(?:de|dity)|sexually explicit)\b');
  static final _adultTag =
      RegExp(r'^(?:adult|adults only|yeti\u015fkin|yetiskin|18\+|r18|ao)$');
  static final _version = RegExp(r'\([^)]*\)|\[[^\]]*\]');
  static final _separator = RegExp(r'[\s._/\\:-]+');
  static final _extension = RegExp(r'\.[a-z0-9]{1,5}$');
  static final _notLetter = RegExp('[^a-z0-9]');
  static String _words(String s) => s
      .replaceAll('\u0130', 'i')
      .toLowerCase()
      .replaceAll(_separator, ' ')
      .trim();
  static bool explicit(String value) => _signals.hasMatch(_words(value));
  static bool restrictedTitle(String title, ExonPlatform? platform) {
    final words = _words(title);
    if (_signals.hasMatch(words) || _adultName.hasMatch(words)) return true;
    final key = words.replaceAll(_version, '').replaceAll(_notLetter, '');
    if (key.isEmpty) return false;
    if (platform == ExonPlatform.c64) {
      // Include compressed filenames, alternate spellings and regional releases.
      // Reference: https://www.lemon64.com/games/list.php?list_adult=yes
      if (key.startsWith('sexgame') ||
          key.startsWith('supersexgame') ||
          key.contains('strippoker') ||
          key.startsWith('erotika')) {
        return true;
      }
      return const {
        'animatedstrippoker',
        'anothersexadventure',
        'astrotit',
        'basicsex',
        'blueangel69',
        'bunnyjagd',
        'dadistrip',
        'dreamgirls',
        'emanuelle',
        'fantasygirl',
        'farmersdaughter',
        'farmersdaughterthe',
        'thefarmersdaughter',
        'girltris',
        'hollywoodpoker',
        'hollywoodpokerpro',
        'lovebytes',
        'madamefifiswhorehouse',
        'mariasxmasbox',
        'naughtytales',
        'partygirls',
        'questforthewhorehousequeen',
        'sexacuda',
        'sexsexsex',
        'sexvixensfromspace',
        'sohosexquest',
        'stroker',
        'xratedadventurevolumeithe'
      }.contains(key);
    }
    if (platform == ExonPlatform.arcade) {
      return restrictedArcadeSets.contains(key) ||
          restrictedArcadeNames.contains(key);
    }
    if (platform == ExonPlatform.nes) {
      return const {
        'bubblebathbabes',
        'peekaboopoker',
        'hotslots',
        'honeypeach',
        'pokeriiihoneypeach'
      }.contains(key);
    }
    if (platform == ExonPlatform.atari) {
      return const {
        'custersrevenge',
        'beatemandeatem',
        'beatemeatem',
        'bachelorparty',
        'bacheloretteparty',
        'xman',
        'burningdesire',
        'junglefever',
        'phillyflasher',
        'knightonthetown',
        'ladiesnightout',
        'generalretreat'
      }.contains(key);
    }
    return platform == ExonPlatform.genesis &&
        const {'megacherilperils'}.contains(key);
  }

  static final _results = Expando<bool>();
  static bool restricted(GameEntry g) => _results[g] ??= _check(g);
  static bool _check(GameEntry g) {
    if (restrictedTitle(g.title, g.platform) ||
        restrictedTitle(g.fileName.toLowerCase().replaceFirst(_extension, ''),
            g.platform)) {
      return true;
    }
    for (final tag in [
      g.genre,
      ...g.tags,
      if (g.media.translatedGenreTr != null) g.media.translatedGenreTr!
    ]) {
      if (_adultTag.hasMatch(_words(tag)) || explicit(tag)) return true;
    }
    return explicit(g.originalDescription) ||
        explicit(g.media.translatedDescriptionTr ?? '');
  }
}
