import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Service untuk manage local caching menggunakan Hive
class CacheService {
  static const String _productsCacheKey = 'products_cache';
  static const String _productsCacheTimeKey = 'products_cache_time';
  static const String _tablesCacheKey = 'tables_cache';
  static const String _tablesCacheTimeKey = 'tables_cache_time';
  static const String _promosCacheKey = 'promos_cache';
  static const String _promosCacheTimeKey = 'promos_cache_time';

  late Box _cacheBox;

  /// Initialize Hive dan buka cache box
  Future<void> initialize() async {
    await Hive.initFlutter();
    _cacheBox = await Hive.openBox('app_cache');
    debugPrint('✅ Cache service initialized');
  }

  /// Simpan produk ke cache dengan timestamp
  Future<void> cacheProducts(String jsonData) async {
    try {
      await _cacheBox.put(_productsCacheKey, jsonData);
      await _cacheBox.put(
        _productsCacheTimeKey,
        DateTime.now().millisecondsSinceEpoch,
      );
      debugPrint('✅ Products cached');
    } catch (e) {
      debugPrint('❌ Error caching products: $e');
    }
  }

  /// Ambil produk dari cache
  Future<String?> getCachedProducts({
    Duration? maxAge = const Duration(hours: 24),
  }) async {
    try {
      final cached = _cacheBox.get(_productsCacheKey);
      if (cached == null) return null;

      // Check jika cache sudah expired
      final cacheTime = _cacheBox.get(_productsCacheTimeKey) as int?;
      if (cacheTime != null && maxAge != null) {
        final age = DateTime.now().millisecondsSinceEpoch - cacheTime;
        if (age > maxAge.inMilliseconds) {
          debugPrint('⏰ Products cache expired (${age}ms old)');
          return null;
        }
      }

      debugPrint(
        '✅ Using cached products (${cacheTime != null ? getCacheAge(cacheTime) : 'unknown'} old)',
      );
      return cached;
    } catch (e) {
      debugPrint('❌ Error retrieving cached products: $e');
      return null;
    }
  }

  /// Simpan tabel ke cache
  Future<void> cacheTables(String jsonData) async {
    try {
      await _cacheBox.put(_tablesCacheKey, jsonData);
      await _cacheBox.put(
        _tablesCacheTimeKey,
        DateTime.now().millisecondsSinceEpoch,
      );
      debugPrint('✅ Tables cached');
    } catch (e) {
      debugPrint('❌ Error caching tables: $e');
    }
  }

  /// Ambil tabel dari cache
  Future<String?> getCachedTables({
    Duration? maxAge = const Duration(hours: 2),
  }) async {
    try {
      final cached = _cacheBox.get(_tablesCacheKey);
      if (cached == null) return null;

      final cacheTime = _cacheBox.get(_tablesCacheTimeKey) as int?;
      if (cacheTime != null && maxAge != null) {
        final age = DateTime.now().millisecondsSinceEpoch - cacheTime;
        if (age > maxAge.inMilliseconds) {
          debugPrint('⏰ Tables cache expired');
          return null;
        }
      }

      debugPrint(
        '✅ Using cached tables (${cacheTime != null ? getCacheAge(cacheTime) : 'unknown'} old)',
      );
      return cached;
    } catch (e) {
      debugPrint('❌ Error retrieving cached tables: $e');
      return null;
    }
  }

  /// Simpan promo/voucher ke cache
  Future<void> cachePromos(String jsonData) async {
    try {
      await _cacheBox.put(_promosCacheKey, jsonData);
      await _cacheBox.put(
        _promosCacheTimeKey,
        DateTime.now().millisecondsSinceEpoch,
      );
      debugPrint('✅ Promos cached');
    } catch (e) {
      debugPrint('❌ Error caching promos: $e');
    }
  }

  /// Ambil promo/voucher dari cache
  Future<String?> getCachedPromos({
    Duration? maxAge = const Duration(hours: 1),
  }) async {
    try {
      final cached = _cacheBox.get(_promosCacheKey);
      if (cached == null) return null;

      final cacheTime = _cacheBox.get(_promosCacheTimeKey) as int?;
      if (cacheTime != null && maxAge != null) {
        final age = DateTime.now().millisecondsSinceEpoch - cacheTime;
        if (age > maxAge.inMilliseconds) {
          debugPrint('⏰ Promos cache expired');
          return null;
        }
      }

      debugPrint(
        '✅ Using cached promos (${cacheTime != null ? getCacheAge(cacheTime) : 'unknown'} old)',
      );
      return cached;
    } catch (e) {
      debugPrint('❌ Error retrieving cached promos: $e');
      return null;
    }
  }

  /// Simpan promo validation result ke cache
  Future<void> cachePromoValidation(
    String promoCode,
    String validationJson,
  ) async {
    try {
      final key = 'promo_validation_$promoCode';
      final timeKey = '${key}_time';

      await _cacheBox.put(key, validationJson);
      await _cacheBox.put(timeKey, DateTime.now().millisecondsSinceEpoch);

      debugPrint('✅ Promo validation cached for: $promoCode');
    } catch (e) {
      debugPrint('❌ Error caching promo validation: $e');
    }
  }

  /// Ambil promo validation dari cache
  Future<String?> getCachedPromoValidation(
    String promoCode, {
    Duration? maxAge = const Duration(hours: 24),
  }) async {
    try {
      final key = 'promo_validation_$promoCode';
      final timeKey = '${key}_time';

      final cached = _cacheBox.get(key);
      if (cached == null) return null;

      final cacheTime = _cacheBox.get(timeKey) as int?;
      if (cacheTime != null && maxAge != null) {
        final age = DateTime.now().millisecondsSinceEpoch - cacheTime;
        if (age > maxAge.inMilliseconds) {
          debugPrint('⏰ Promo validation cache expired for: $promoCode');
          return null;
        }
      }

      debugPrint('✅ Using cached promo validation for: $promoCode');
      return cached;
    } catch (e) {
      debugPrint('❌ Error retrieving cached promo validation: $e');
      return null;
    }
  }

  /// Generic cache setter
  Future<void> set(String key, dynamic value, {Duration? maxAge}) async {
    try {
      await _cacheBox.put(key, value);
      if (maxAge != null) {
        await _cacheBox.put(
          '${key}_time',
          DateTime.now().millisecondsSinceEpoch,
        );
      }
    } catch (e) {
      debugPrint('❌ Error setting cache for $key: $e');
    }
  }

  /// Generic cache getter
  Future<dynamic> get(String key, {Duration? maxAge}) async {
    try {
      final cached = _cacheBox.get(key);
      if (cached == null) return null;

      if (maxAge != null) {
        final cacheTime = _cacheBox.get('${key}_time') as int?;
        if (cacheTime != null) {
          final age = DateTime.now().millisecondsSinceEpoch - cacheTime;
          if (age > maxAge.inMilliseconds) {
            debugPrint('⏰ Cache for $key expired');
            return null;
          }
        }
      }

      return cached;
    } catch (e) {
      debugPrint('❌ Error getting cache for $key: $e');
      return null;
    }
  }

  /// Clear cache untuk key tertentu
  Future<void> clear(String key) async {
    try {
      await _cacheBox.delete(key);
      await _cacheBox.delete('${key}_time');
      debugPrint('🗑️ Cache cleared for $key');
    } catch (e) {
      debugPrint('❌ Error clearing cache for $key: $e');
    }
  }

  /// Clear semua cache
  Future<void> clearAll() async {
    try {
      await _cacheBox.clear();
      debugPrint('🗑️ All cache cleared');
    } catch (e) {
      debugPrint('❌ Error clearing all cache: $e');
    }
  }

  /// Get cache size info
  Map<String, dynamic> getCacheInfo() {
    try {
      final keys = _cacheBox.keys.toList();
      final cacheSize = _cacheBox.values.fold(0, (sum, item) {
        if (item is String) return sum + item.length;
        return sum;
      });

      return {
        'total_keys': keys.length,
        'size_bytes': cacheSize,
        'size_mb': (cacheSize / (1024 * 1024)).toStringAsFixed(2),
        'keys': keys,
      };
    } catch (e) {
      debugPrint('❌ Error getting cache info: $e');
      return {};
    }
  }

  /// Simpan product image URL ke cache (untuk pre-caching)
  Future<void> cacheProductImageUrl(String productId, String imageUrl) async {
    try {
      final key = 'product_image_$productId';
      await _cacheBox.put(key, imageUrl);
      debugPrint('✅ Product image URL cached for: $productId');
    } catch (e) {
      debugPrint('❌ Error caching product image URL: $e');
    }
  }

  /// Ambil product image URL dari cache
  Future<String?> getCachedProductImageUrl(String productId) async {
    try {
      final key = 'product_image_$productId';
      final cached = _cacheBox.get(key) as String?;
      if (cached != null) {
        debugPrint('✅ Using cached image URL for: $productId');
      }
      return cached;
    } catch (e) {
      debugPrint('❌ Error retrieving cached product image URL: $e');
      return null;
    }
  }

  /// Cache multiple product image URLs at once (batch operation)
  Future<void> cacheProductImageUrls(Map<String, String> productImages) async {
    try {
      for (var entry in productImages.entries) {
        final key = 'product_image_${entry.key}';
        await _cacheBox.put(key, entry.value);
      }
      debugPrint('✅ Batch cached ${productImages.length} product image URLs');
    } catch (e) {
      debugPrint('❌ Error batch caching product image URLs: $e');
    }
  }

  /// Helper untuk format cache age
  String getCacheAge(int cacheTime) {
    final age = DateTime.now().millisecondsSinceEpoch - cacheTime;
    if (age < 60000) {
      return '${(age / 1000).toStringAsFixed(0)}s';
    } else if (age < 3600000) {
      return '${(age / 60000).toStringAsFixed(0)}m';
    } else {
      return '${(age / 3600000).toStringAsFixed(1)}h';
    }
  }
}
