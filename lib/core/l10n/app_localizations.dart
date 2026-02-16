import 'package:flutter/material.dart';
import 'translations_en.dart';
import 'translations_ar.dart';

/// Supported locales for the POS app.
const supportedLocales = [
  Locale('en'),
  Locale('ar'),
];

/// Language display names for the settings UI.
const localeNames = {
  'en': 'English',
  'ar': 'العربية',
};

/// Simple string-key based localization.
class AppLocalizations {
  final Locale locale;
  late Map<String, String> _strings;

  AppLocalizations(this.locale);

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  Future<void> load() async {
    switch (locale.languageCode) {
      case 'ar':
        _strings = translationsAr;
        break;
      default:
        _strings = translationsEn;
    }
  }

  /// Translate a key. Falls back to English, then the key itself.
  String tr(String key) => _strings[key] ?? translationsEn[key] ?? key;

  bool get isRtl => locale.languageCode == 'ar';
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      supportedLocales.map((l) => l.languageCode).contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async {
    final loc = AppLocalizations(locale);
    await loc.load();
    return loc;
  }

  @override
  bool shouldReload(covariant _AppLocalizationsDelegate old) => false;
}
