import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';

import '../domain/settings.dart';
import 'strings.dart';

export 'strings.dart';

/// The Flutter locale for each language the app is translated into.
extension AppLanguageLocale on AppLanguage {
  /// Chinese names its script, so that Han characters are drawn in their
  /// simplified-Chinese forms rather than in Japanese ones.
  Locale get locale => switch (this) {
    AppLanguage.system || AppLanguage.en => const Locale('en'),
    AppLanguage.fr => const Locale('fr'),
    AppLanguage.zh => const Locale.fromSubtags(
      languageCode: 'zh',
      scriptCode: 'Hans',
    ),
    AppLanguage.ja => const Locale('ja'),
  };
}

/// The locales passed to `MaterialApp.supportedLocales`.
final List<Locale> supportedLocales = [
  for (final language in AppLanguage.translations) language.locale,
];

/// The app's own strings followed by Material's, Cupertino's and the widget
/// layer's, which also come in French, Chinese and Japanese.
final List<LocalizationsDelegate<dynamic>> localizationsDelegates = [
  ShelfLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

/// The first of the phone's [locales] that the app is translated into, in
/// the order the user ranks them, or English when there is none.
///
/// Traditional Chinese (zh-Hant, or Taiwan, Hong Kong and Macau without a
/// script) is passed over: the app only has simplified Chinese, and Android
/// does not offer simplified resources to a traditional-Chinese phone
/// either. Such users can still pick 简体中文 in Settings.
AppLanguage languageForLocales(Iterable<Locale> locales) {
  for (final locale in locales) {
    final language = AppLanguage.fromCode(locale.languageCode);
    if (language == null) continue;
    if (language == AppLanguage.zh && _isTraditionalChinese(locale)) continue;
    return language;
  }
  return AppLanguage.en;
}

bool _isTraditionalChinese(Locale locale) {
  final script = locale.scriptCode;
  if (script != null) return script == 'Hant';
  return const {'TW', 'HK', 'MO'}.contains(locale.countryCode?.toUpperCase());
}

/// Looks up the app's strings for the current locale.
abstract final class ShelfLocalizations {
  static const LocalizationsDelegate<ShelfStrings> delegate =
      _ShelfStringsDelegate();

  /// The strings for [context]'s locale. Falls back to English outside a
  /// `MaterialApp`, as in widget tests of a single widget.
  static ShelfStrings of(BuildContext context) =>
      Localizations.of<ShelfStrings>(context, ShelfStrings) ??
      const EnglishStrings();
}

class _ShelfStringsDelegate extends LocalizationsDelegate<ShelfStrings> {
  const _ShelfStringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      AppLanguage.fromCode(locale.languageCode) != null;

  @override
  Future<ShelfStrings> load(Locale locale) => SynchronousFuture<ShelfStrings>(
    stringsFor(AppLanguage.fromCode(locale.languageCode) ?? AppLanguage.en),
  );

  @override
  bool shouldReload(_ShelfStringsDelegate old) => false;
}

extension ShelfStringsContext on BuildContext {
  /// The app's words in the language it is shown in.
  ShelfStrings get strings => ShelfLocalizations.of(this);
}
