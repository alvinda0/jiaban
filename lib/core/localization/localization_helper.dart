import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_localizations.dart';
import '../providers/language_provider.dart';

/// Helper function untuk mendapatkan localization di build method
/// Gunakan: final t = localize(context);
/// Kemudian: t('key') atau t('key', params: {'param': 'value'})
typedef LocalizeFunc = String Function(String key, {Map<String, String>? params});

LocalizeFunc localize(BuildContext context) {
  final locale = context.read<LanguageProvider>().currentLanguage;
  return (String key, {Map<String, String>? params}) =>
      AppLocalizations.get(key, locale, params: params);
}

/// Untuk Consumer pattern
LocalizeFunc getLocalizeFunc(String locale) {
  return (String key, {Map<String, String>? params}) =>
      AppLocalizations.get(key, locale, params: params);
}

/// Extension untuk string yang lebih mudah digunakan
extension LocalizationExtension on BuildContext {
  String t(String key, {Map<String, String>? params}) {
    final locale = read<LanguageProvider>().currentLanguage;
    return AppLocalizations.get(key, locale, params: params);
  }
}
