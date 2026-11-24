import 'package:flutter/material.dart';
import 'package:jiaban/core/localization/app_localizations.dart';
import 'package:jiaban/core/providers/language_provider.dart';
import 'package:provider/provider.dart';

/// Mixin untuk Order Pages agar mudah mengakses localization
mixin OrderLocalizationMixin {
  /// Dapatkan localized string dengan context
  String getString(
    BuildContext context,
    String key, {
    Map<String, String>? params,
  }) {
    final locale = context.read<LanguageProvider>().currentLanguage;
    return AppLocalizations.get(key, locale, params: params);
  }

  /// Helper untuk error messages
  String getErrorMessage(BuildContext context, String errorKey) {
    return getString(context, errorKey);
  }

  /// Helper untuk success messages
  String getSuccessMessage(BuildContext context, String messageKey) {
    return getString(context, messageKey);
  }

  /// Helper untuk form labels
  String getLabel(BuildContext context, String labelKey) {
    return getString(context, labelKey);
  }

  /// Helper untuk button text
  String getButtonText(BuildContext context, String buttonKey) {
    return getString(context, buttonKey);
  }
}

/// Helper extension untuk BuildContext
extension OrderContextExtension on BuildContext {
  String getString(String key, {Map<String, String>? params}) {
    final locale = read<LanguageProvider>().currentLanguage;
    return AppLocalizations.get(key, locale, params: params);
  }
}
