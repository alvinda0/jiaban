import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/localization/app_localizations.dart';
import '../../core/localization/localization_helper.dart';
import '../../core/providers/language_provider.dart';

/// Localized AppBar dengan language selector
class LocalizedAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String titleKey;
  final List<Widget>? actions;
  final VoidCallback? onLanguageChanged;

  const LocalizedAppBar({
    Key? key,
    required this.titleKey,
    this.actions,
    this.onLanguageChanged,
  }) : super(key: key);

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;
        final t = getLocalizeFunc(locale);

        return AppBar(
          title: Text(t(titleKey)),
          actions: [
            // Language Selection Button
            PopupMenuButton<String>(
              icon: const Icon(Icons.language),
              tooltip: t('select_language'),
              onSelected: (String value) {
                languageProvider.setLanguage(value);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(t('language_changed', 
                      params: {'language': _getLanguageName(value, locale)}
                    )),
                    duration: const Duration(seconds: 2),
                  ),
                );
                onLanguageChanged?.call();
              },
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  value: 'id',
                  child: Row(
                    children: [
                      const Text('🇮🇩'),
                      const SizedBox(width: 12),
                      Text(t('indonesia')),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'zh',
                  child: Row(
                    children: [
                      const Text('🇹🇼'),
                      const SizedBox(width: 12),
                      Text(t('chinese_traditional')),
                    ],
                  ),
                ),
              ],
            ),
            if (actions != null) ...actions!,
          ],
        );
      },
    );
  }

  String _getLanguageName(String code, String currentLocale) {
    switch (code) {
      case 'id':
        return AppLocalizations.get('indonesia', currentLocale);
      case 'zh':
        return AppLocalizations.get('chinese_traditional', currentLocale);
      default:
        return code;
    }
  }
}

/// Localized Text Widget
class LocalizedText extends StatelessWidget {
  final String keyText;
  final Map<String, String>? params;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  const LocalizedText(
    this.keyText, {
    Key? key,
    this.params,
    this.style,
    this.maxLines,
    this.overflow,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;
        final text = AppLocalizations.get(keyText, locale, params: params);
        return Text(
          text,
          style: style,
          maxLines: maxLines,
          overflow: overflow,
        );
      },
    );
  }
}

/// Localized ElevatedButton
class LocalizedElevatedButton extends StatelessWidget {
  final String labelKey;
  final VoidCallback? onPressed;
  final ButtonStyle? style;
  final Map<String, String>? labelParams;

  const LocalizedElevatedButton({
    Key? key,
    required this.labelKey,
    this.onPressed,
    this.style,
    this.labelParams,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;
        final label = AppLocalizations.get(labelKey, locale, params: labelParams);
        return ElevatedButton(
          onPressed: onPressed,
          style: style,
          child: Text(label),
        );
      },
    );
  }
}

/// Localized OutlinedButton
class LocalizedOutlinedButton extends StatelessWidget {
  final String labelKey;
  final VoidCallback? onPressed;
  final ButtonStyle? style;
  final Map<String, String>? labelParams;

  const LocalizedOutlinedButton({
    Key? key,
    required this.labelKey,
    this.onPressed,
    this.style,
    this.labelParams,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;
        final label = AppLocalizations.get(labelKey, locale, params: labelParams);
        return OutlinedButton(
          onPressed: onPressed,
          style: style,
          child: Text(label),
        );
      },
    );
  }
}

/// Localized TextButton
class LocalizedTextButton extends StatelessWidget {
  final String labelKey;
  final VoidCallback? onPressed;
  final ButtonStyle? style;
  final Map<String, String>? labelParams;
  final Widget? icon;

  const LocalizedTextButton({
    Key? key,
    required this.labelKey,
    this.onPressed,
    this.style,
    this.labelParams,
    this.icon,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;
        final label = AppLocalizations.get(labelKey, locale, params: labelParams);
        
        if (icon != null) {
          return TextButton.icon(
            onPressed: onPressed,
            icon: icon!,
            label: Text(label),
            style: style,
          );
        }
        
        return TextButton(
          onPressed: onPressed,
          style: style,
          child: Text(label),
        );
      },
    );
  }
}

/// Localized AlertDialog
class LocalizedAlertDialog extends StatelessWidget {
  final String titleKey;
  final String contentKey;
  final String? cancelButtonKey;
  final String? confirmButtonKey;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;
  final Map<String, String>? contentParams;

  const LocalizedAlertDialog({
    Key? key,
    required this.titleKey,
    required this.contentKey,
    this.cancelButtonKey,
    this.confirmButtonKey,
    this.onConfirm,
    this.onCancel,
    this.contentParams,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;
        final t = getLocalizeFunc(locale);

        return AlertDialog(
          title: Text(t(titleKey)),
          content: Text(t(contentKey, params: contentParams)),
          actions: [
            if (cancelButtonKey != null)
              TextButton(
                onPressed: () {
                  onCancel?.call();
                  Navigator.pop(context);
                },
                child: Text(t(cancelButtonKey!)),
              ),
            if (confirmButtonKey != null)
              ElevatedButton(
                onPressed: () {
                  onConfirm?.call();
                  Navigator.pop(context);
                },
                child: Text(t(confirmButtonKey!)),
              ),
          ],
        );
      },
    );
  }
}

/// Helper function untuk show localized snackbar
void showLocalizedSnackBar(
  BuildContext context,
  String messageKey, {
  Map<String, String>? params,
  Color backgroundColor = Colors.black,
  Duration duration = const Duration(seconds: 2),
}) {
  final locale = context.read<LanguageProvider>().currentLanguage;
  final message = AppLocalizations.get(messageKey, locale, params: params);
  
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: backgroundColor,
      duration: duration,
    ),
  );
}

/// Helper function untuk show localized toast-like snackbar
void showLocalizedToast(
  BuildContext context,
  String messageKey, {
  Map<String, String>? params,
}) {
  showLocalizedSnackBar(
    context,
    messageKey,
    params: params,
    duration: const Duration(seconds: 1),
  );
}
