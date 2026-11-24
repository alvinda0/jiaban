import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

enum NetworkQuality { excellent, good, poor, offline }

class NetworkQualityService extends ChangeNotifier {
  final Connectivity _connectivity = Connectivity();
  
  NetworkQuality _currentQuality = NetworkQuality.excellent;
  bool _isOnline = true;
  
  NetworkQuality get currentQuality => _currentQuality;
  bool get isOnline => _isOnline;
  
  String get qualityText {
    switch (_currentQuality) {
      case NetworkQuality.excellent:
        return '🟢 Sangat Baik';
      case NetworkQuality.good:
        return '🟡 Baik';
      case NetworkQuality.poor:
        return '🔴 Lemah';
      case NetworkQuality.offline:
        return '⚫ Offline';
    }
  }
  
  void startMonitoring() {
    debugPrint('📡 Starting network monitoring...');
    _checkQuality();
    
    _connectivity.onConnectivityChanged.listen((result) {
      debugPrint('🔄 Connectivity changed: $result');
      _checkQuality();
    });
    
    // Check quality setiap 30 detik
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 30));
      await _checkQuality();
      return true;
    });
  }
  
  Future<void> _checkQuality() async {
    try {
      final connectivityResult = await _connectivity.checkConnectivity();
      
      if (connectivityResult == ConnectivityResult.none) {
        _currentQuality = NetworkQuality.offline;
        _isOnline = false;
      } else {
        _isOnline = true;
        
        // Test connection speed
        final quality = await _detectSpeed();
        _currentQuality = quality;
      }
      
      debugPrint('📊 Network Quality: $_currentQuality (Online: $_isOnline)');
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error checking network quality: $e');
      _currentQuality = NetworkQuality.offline;
      _isOnline = false;
      notifyListeners();
    }
  }
  
  Future<NetworkQuality> _detectSpeed() async {
    try {
      // Test dengan small request
      final stopwatch = Stopwatch()..start();
      
      await http.head(
        Uri.parse('https://www.google.com/favicon.ico'),
      ).timeout(const Duration(seconds: 5));
      
      stopwatch.stop();
      final duration = stopwatch.elapsedMilliseconds;
      
      debugPrint('⏱️ Network latency: ${duration}ms');
      
      if (duration < 500) return NetworkQuality.excellent;
      if (duration < 1500) return NetworkQuality.good;
      if (duration < 3000) return NetworkQuality.poor;
      return NetworkQuality.offline;
    } catch (e) {
      debugPrint('⚠️ Network speed test failed: $e');
      return NetworkQuality.offline;
    }
  }
  
  // Helper methods
  bool get canLoadImages => _currentQuality != NetworkQuality.offline;
  bool get shouldUseCache => _currentQuality == NetworkQuality.poor;
  int get requestTimeoutMs {
    switch (_currentQuality) {
      case NetworkQuality.excellent:
        return 10000; // 10 detik
      case NetworkQuality.good:
        return 7000; // 7 detik
      case NetworkQuality.poor:
        return 5000; // 5 detik
      case NetworkQuality.offline:
        return 1000; // 1 detik (akan timeout)
    }
  }
}
