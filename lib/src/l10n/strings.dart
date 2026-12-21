import '../domain/settings.dart';
import 'shelf_strings.dart';
import 'strings_en.dart';
import 'strings_fr.dart';
import 'strings_ja.dart';
import 'strings_zh.dart';

export 'shelf_strings.dart';
export 'strings_en.dart';
export 'strings_fr.dart';
export 'strings_ja.dart';
export 'strings_zh.dart';

/// The app's words in [language]. [AppLanguage.system] is resolved by the
/// caller; given here, it gets English.
ShelfStrings stringsFor(AppLanguage language) => switch (language) {
  AppLanguage.system || AppLanguage.en => const EnglishStrings(),
  AppLanguage.fr => const FrenchStrings(),
  AppLanguage.zh => const ChineseStrings(),
  AppLanguage.ja => const JapaneseStrings(),
};
