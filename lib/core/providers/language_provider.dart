import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageProvider extends ChangeNotifier {
  String _currentLanguage = 'id';
  SharedPreferences? _prefs;

  String get currentLanguage => _currentLanguage;

  LanguageProvider() {
    _initializeLanguage();
  }

  Future<void> _initializeLanguage() async {
    _prefs = await SharedPreferences.getInstance();
    _currentLanguage = _prefs?.getString('app_language') ?? 'id';
    notifyListeners();
  }

  Future<void> setLanguage(String languageCode) async {
    if (_currentLanguage != languageCode) {
      _currentLanguage = languageCode;
      await _prefs?.setString('app_language', languageCode);
      notifyListeners();
      debugPrint('🌐 Language changed to: $languageCode');
    }
  }
}
