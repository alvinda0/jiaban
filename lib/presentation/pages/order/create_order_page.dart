import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:provider/provider.dart';

// Import untuk localization
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers/language_provider.dart';

import '../../bloc/product/product_bloc.dart';
import '../../bloc/product/product_event.dart';
import '../../bloc/product/product_state.dart';
import '../../bloc/tax/tax_bloc.dart';
import '../../bloc/tax/tax_event.dart';
import '../../widgets/app_drawer.dart';
import '../../../data/models/product/product_response.dart';
import '../../../data/models/voucher/voucher_model.dart';
import '../../../data/repositories/order_repository.dart';
import '../../../data/repositories/promotion_repository.dart';
import '../../../data/repositories/qr_code_repository.dart';
import '../../../data/repositories/voucher_repository.dart';
import '../../../data/repositories/store_repository.dart';
import '../../../data/models/promotion/promo_validation_response.dart';
import '../../../data/models/tables/qr_code_model.dart';
import '../../../core/services/cache_service.dart';
import 'widgets/products_section.dart';
import 'widgets/order_list_section.dart';
import 'widgets/payment_section_localized.dart';
import '../../../data/repositories/printer_repository.dart';
import '../../../core/services/receipt_formatter.dart';
import '../../../data/models/user_response.dart';
import '../../../core/network/dio_client.dart';
import '../../widgets/payment_modal.dart';
import '../../../data/models/printer/printer_config.dart';

class CreateOrderPage extends StatefulWidget {
  const CreateOrderPage({super.key});

  @override
  State<CreateOrderPage> createState() => _CreateOrderPageState();
}

class _CreateOrderPageState extends State<CreateOrderPage> {
  final Map<String, CartItem> _cart = {};
  final _customerNameController = TextEditingController();
  final _customerPhoneController = TextEditingController();
  final _tableSearchController = TextEditingController();
  final _promoCodeController = TextEditingController();
  final _referralCodeController = TextEditingController();
  final _notesController = TextEditingController();

  String _orderMethod = 'DINE_IN';
  final List<Map<String, dynamic>> _activeTaxes = [];
  PromoValidation? _appliedPromo;
  List<QrCodeModel> _tables = [];
  List<QrCodeModel> _filteredTables = [];
  String? _selectedTableNumber;
  String? _selectedTableId; // Add table_id
  bool _isLoadingTables = false;
  final FocusNode _tableFocusNode = FocusNode();
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  DateTime? _lastOrderCreationAttempt;
  bool _isCreatingOrder = false;

  // Voucher related
  List<VoucherModel> _vouchers = [];
  bool _isLoadingVouchers = false;
  String? _selectedVoucherCode;

  Timer? _tableFilterDebounce;

  @override
  void initState() {
    super.initState();
    context.read<ProductBloc>().add(const LoadProducts());

    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        context.read<TaxBloc>().add(const LoadActiveTaxes());
      }
    });

    _loadTables();
    _loadVouchers();

    // Add focus listener to show overlay when field is tapped
    _tableFocusNode.addListener(() {
      if (_tableFocusNode.hasFocus && _filteredTables.isNotEmpty) {
        _showOverlay();
      } else if (!_tableFocusNode.hasFocus) {
        _removeOverlay();
      }
    });

    debugPrint(
      '🔧 CreateOrderPage initialized, loading categories and taxes...',
    );
  }

  @override
  void dispose() {
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _tableSearchController.dispose();
    _promoCodeController.dispose();
    _referralCodeController.dispose();
    _notesController.dispose();
    _tableFocusNode.dispose();
    _removeOverlay();
    _tableFilterDebounce?.cancel();
    super.dispose();
  }

  Future<void> _loadTables() async {
    setState(() => _isLoadingTables = true);
    try {
      final cacheService = context.read<CacheService>();

      // Try cache first
      final cached = await cacheService.getCachedTables();
      if (cached != null) {
        debugPrint('✅ Using cached tables (instant load)');
        final cachedList = jsonDecode(cached) as List;
        final tables = cachedList.map((item) {
          return QrCodeModel.fromJson(item as Map<String, dynamic>);
        }).toList();

        if (mounted) {
          setState(() {
            _tables = tables;
            _filteredTables = tables;
            _isLoadingTables = false;
          });
        }

        debugPrint('✅ Loaded ${tables.length} tables from cache');

        // Background refresh
        _refreshTablesInBackground(cacheService);
        return;
      }

      // No cache - fetch from API
      debugPrint('📡 No cache found, fetching tables from API...');
      final qrCodeRepository = context.read<QrCodeRepository>();
      final response = await qrCodeRepository.getQrCodes(page: 1, limit: 100);

      // Convert to JSON-serializable format
      final tablesJson = response.qrcodes.map((table) {
        return {
          'id': table.id,
          'store_id': table.storeId,
          'table_number': table.tableNumber,
          'code': table.code,
          'type': table.type,
          'service_type': table.serviceType,
          'menu_url': table.menuUrl,
          'expires_at': table.expiresAt?.toIso8601String(),
          'is_active': table.isActive,
        };
      }).toList();

      await cacheService.cacheTables(jsonEncode(tablesJson));

      if (mounted) {
        setState(() {
          _tables = response.qrcodes;
          _filteredTables = response.qrcodes;
          _isLoadingTables = false;
        });
      }

      debugPrint('✅ Loaded ${_tables.length} tables');
      for (var table in _tables.take(5)) {
        debugPrint('   - ${table.tableNumber}');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingTables = false);
      }
      debugPrint('❌ Failed to load tables: $e');

      // Fallback to stale cache if available
      try {
        final cacheService = context.read<CacheService>();
        final cachedFallback = await cacheService.getCachedTables(
          maxAge: Duration(days: 7),
        );
        if (cachedFallback != null) {
          debugPrint('⚠️ Using stale cached tables as fallback');
          final cachedList = jsonDecode(cachedFallback) as List;
          final tables = cachedList.map((item) {
            return QrCodeModel.fromJson(item as Map<String, dynamic>);
          }).toList();

          if (mounted) {
            setState(() {
              _tables = tables;
              _filteredTables = tables;
            });
          }
          return;
        }
      } catch (e) {
        debugPrint('⚠️ Fallback cache failed: $e');
      }

      if (mounted) {
        String errorMessage = 'Gagal memuat data meja';
        final errorStr = e.toString();

        if (errorStr.contains('Exception: ')) {
          final parts = errorStr.split('Exception: ');
          if (parts.length > 1) {
            errorMessage = parts[1].trim();
          }
        } else {
          errorMessage = errorStr;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errorMessage), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _refreshTablesInBackground(CacheService cacheService) {
    Future.delayed(const Duration(seconds: 1), () async {
      try {
        final qrCodeRepository = context.read<QrCodeRepository>();
        final response = await qrCodeRepository.getQrCodes(page: 1, limit: 100);

        final tablesJson = response.qrcodes.map((table) {
          return {
            'id': table.id,
            'store_id': table.storeId,
            'table_number': table.tableNumber,
            'code': table.code,
            'type': table.type,
            'service_type': table.serviceType,
            'menu_url': table.menuUrl,
            'expires_at': table.expiresAt?.toIso8601String(),
            'is_active': table.isActive,
          };
        }).toList();

        await cacheService.cacheTables(jsonEncode(tablesJson));

        if (mounted) {
          setState(() {
            _tables = response.qrcodes;
            _filteredTables = response.qrcodes;
          });
        }

        debugPrint('✅ Tables background refresh completed');
      } catch (e) {
        debugPrint('⚠️ Tables background refresh failed: $e');
      }
    });
  }

  Future<void> _loadVouchers() async {
    setState(() => _isLoadingVouchers = true);
    try {
      final cacheService = context.read<CacheService>();

      // Try cache first
      final cached = await cacheService.getCachedPromos();
      if (cached != null) {
        debugPrint('✅ Using cached promos (instant load)');
        final cachedList = jsonDecode(cached) as List;

        // Filter only active and valid vouchers
        final now = DateTime.now();
        final activeVouchers = cachedList
            .where((item) {
              final v = VoucherModel.fromJson(item as Map<String, dynamic>);
              if (v.isActive == 0) return false;

              try {
                final validFrom = DateTime.parse(v.validFrom);
                final validUntil = DateTime.parse(v.validUntil);
                return now.isAfter(validFrom) && now.isBefore(validUntil);
              } catch (e) {
                return false;
              }
            })
            .map((item) => VoucherModel.fromJson(item as Map<String, dynamic>))
            .toList();

        if (mounted) {
          setState(() {
            _vouchers = activeVouchers;
            _isLoadingVouchers = false;
          });
        }

        debugPrint(
          '✅ Loaded ${activeVouchers.length} active promos from cache',
        );

        // Background refresh
        _refreshPromosInBackground(cacheService);
        return;
      }

      // No cache - fetch from API
      debugPrint('📡 No cache found, fetching promos from API...');
      final voucherRepository = context.read<VoucherRepository>();
      final vouchers = await voucherRepository.getVouchers();

      // Convert to JSON-serializable format
      final promosJson = vouchers.map((v) {
        return {
          'id': v.id,
          'code': v.code,
          'name': v.name,
          'description': v.description,
          'type': v.type,
          'discount_type': v.discountType,
          'discount_value': v.discountValue,
          'bundle_product_id': v.bundleProductId,
          'bundle_qty': v.bundleQty,
          'bundle_price': v.bundlePrice,
          'min_purchase': v.minPurchase,
          'max_discount': v.maxDiscount,
          'usage_limit': v.usageLimit,
          'usage_count': v.usageCount,
          'usage_per_user': v.usagePerUser,
          'valid_from': v.validFrom,
          'valid_until': v.validUntil,
          'is_active': v.isActive,
          'created_at': v.createdAt,
        };
      }).toList();

      await cacheService.cachePromos(jsonEncode(promosJson));

      // Filter only active and valid vouchers
      final now = DateTime.now();
      final activeVouchers = vouchers.where((v) {
        if (v.isActive == 0) return false;

        final validFrom = DateTime.parse(v.validFrom);
        final validUntil = DateTime.parse(v.validUntil);

        return now.isAfter(validFrom) && now.isBefore(validUntil);
      }).toList();

      if (mounted) {
        setState(() {
          _vouchers = activeVouchers;
          _isLoadingVouchers = false;
        });
      }

      debugPrint('✅ Loaded ${activeVouchers.length} active vouchers');
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingVouchers = false);
      }
      debugPrint('❌ Failed to load vouchers: $e');

      // Fallback to stale cache if available
      try {
        final cacheService = context.read<CacheService>();
        final cachedFallback = await cacheService.getCachedPromos(
          maxAge: Duration(days: 7),
        );
        if (cachedFallback != null) {
          debugPrint('⚠️ Using stale cached promos as fallback');
          final cachedList = jsonDecode(cachedFallback) as List;

          final now = DateTime.now();
          final activeVouchers = cachedList
              .where((item) {
                final v = VoucherModel.fromJson(item as Map<String, dynamic>);
                if (v.isActive == 0) return false;

                try {
                  final validFrom = DateTime.parse(v.validFrom);
                  final validUntil = DateTime.parse(v.validUntil);
                  return now.isAfter(validFrom) && now.isBefore(validUntil);
                } catch (e) {
                  return false;
                }
              })
              .map(
                (item) => VoucherModel.fromJson(item as Map<String, dynamic>),
              )
              .toList();

          if (mounted) {
            setState(() {
              _vouchers = activeVouchers;
            });
          }
          return;
        }
      } catch (e) {
        debugPrint('⚠️ Fallback promo cache failed: $e');
      }
    }
  }

  void _refreshPromosInBackground(CacheService cacheService) {
    Future.delayed(const Duration(seconds: 1), () async {
      try {
        final voucherRepository = context.read<VoucherRepository>();
        final vouchers = await voucherRepository.getVouchers();

        final promosJson = vouchers.map((v) {
          return {
            'id': v.id,
            'code': v.code,
            'name': v.name,
            'description': v.description,
            'type': v.type,
            'discount_type': v.discountType,
            'discount_value': v.discountValue,
            'bundle_product_id': v.bundleProductId,
            'bundle_qty': v.bundleQty,
            'bundle_price': v.bundlePrice,
            'min_purchase': v.minPurchase,
            'max_discount': v.maxDiscount,
            'usage_limit': v.usageLimit,
            'usage_count': v.usageCount,
            'usage_per_user': v.usagePerUser,
            'valid_from': v.validFrom,
            'valid_until': v.validUntil,
            'is_active': v.isActive,
            'created_at': v.createdAt,
          };
        }).toList();

        await cacheService.cachePromos(jsonEncode(promosJson));

        // Filter and update UI
        final now = DateTime.now();
        final activeVouchers = vouchers.where((v) {
          if (v.isActive == 0) return false;

          final validFrom = DateTime.parse(v.validFrom);
          final validUntil = DateTime.parse(v.validUntil);

          return now.isAfter(validFrom) && now.isBefore(validUntil);
        }).toList();

        if (mounted) {
          setState(() {
            _vouchers = activeVouchers;
          });
        }

        debugPrint('✅ Promos background refresh completed');
      } catch (e) {
        debugPrint('⚠️ Promos background refresh failed: $e');
      }
    });
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  // Helper to generate unique cart key from product and variants
  String _generateCartKey(
    String productId,
    Map<String, String>? selectedVariants,
  ) {
    if (selectedVariants == null || selectedVariants.isEmpty) {
      return productId;
    }

    // Sort keys to ensure consistent key generation
    final sortedKeys = selectedVariants.keys.toList()..sort();
    final variantString = sortedKeys
        .map((k) => '${k}:${selectedVariants[k]}')
        .join('|');
    return '${productId}_$variantString';
  }

  void _addToCart(Product product, {Map<String, String>? selectedVariants}) {
    if (!product.isAvailable || product.stockQty <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Produk tidak tersedia atau terjual habis'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final cartKey = _generateCartKey(product.id, selectedVariants);

    setState(() {
      if (_cart.containsKey(cartKey)) {
        _cart[cartKey]!.quantity++;
      } else {
        _cart[cartKey] = CartItem(
          product: product,
          selectedVariants: selectedVariants,
        );
      }
      _adjustBundleQuantity(product.id);
    });
  }

  void _removeFromCart(String cartKey) {
    setState(() {
      if (_cart[cartKey] != null && _cart[cartKey]!.quantity > 1) {
        _cart[cartKey]!.quantity--;
        _adjustBundleQuantityOnRemove(_cart[cartKey]!.product.id);
      } else {
        _cart.remove(cartKey);
      }
    });
  }

  void _adjustBundleQuantity(String productId) {
    if (_appliedPromo == null ||
        !_appliedPromo!.isBundle ||
        _appliedPromo!.bundleProductId != productId) {
      return;
    }

    final cartItem = _cart[productId];
    if (cartItem == null) return;

    final bundleRequiredQty = _appliedPromo!.bundleRequiredQty;
    final currentQty = cartItem.quantity;

    if (currentQty < bundleRequiredQty) {
      debugPrint(
        '🎁 Auto-adjusting bundle quantity from $currentQty to $bundleRequiredQty',
      );
      cartItem.quantity = bundleRequiredQty;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Qty otomatis disesuaikan ke $bundleRequiredQty untuk bundle ${_appliedPromo!.name}',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  void _adjustBundleQuantityOnRemove(String productId) {
    if (_appliedPromo == null ||
        !_appliedPromo!.isBundle ||
        _appliedPromo!.bundleProductId != productId) {
      return;
    }

    final cartItem = _cart[productId];
    if (cartItem == null) return;

    final bundleRequiredQty = _appliedPromo!.bundleRequiredQty;
    final currentQty = cartItem.quantity;

    if (currentQty < bundleRequiredQty && currentQty > 0) {
      debugPrint(
        '🎁 Bundle quantity below requirement ($currentQty < $bundleRequiredQty), removing item',
      );
      _cart.remove(productId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Item dihapus karena qty tidak mencukupi untuk bundle ${_appliedPromo!.name}',
            ),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  /// Validate promo code dengan caching
  Future<void> _validatePromoCode() async {
    final promoCode = _promoCodeController.text.trim();

    if (promoCode.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Masukkan kode promo terlebih dahulu'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    try {
      final cacheService = context.read<CacheService>();

      // Try cache first
      final cachedValidation = await cacheService.getCachedPromoValidation(
        promoCode,
      );
      if (cachedValidation != null) {
        debugPrint('✅ Using cached promo validation for: $promoCode');
        final validationJson =
            jsonDecode(cachedValidation) as Map<String, dynamic>;

        if (mounted) {
          setState(() {
            _appliedPromo = PromoValidation.fromJson(validationJson);
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Promo diterapkan: ${_appliedPromo!.name}'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
        return;
      }

      // No cache - fetch from API
      debugPrint('📡 No cached validation, calling API for promo: $promoCode');
      final promotionRepository = context.read<PromotionRepository>();

      // Prepare cart data for validation
      final cartData = {
        'subtotal': _calculateTotalAmount().toInt(),
        'items': _cart.values.map((item) {
          return {'product_id': item.product.id, 'quantity': item.quantity};
        }).toList(),
      };

      debugPrint('📋 Cart data for validation: $cartData');

      final response = await promotionRepository.validatePromoCode(
        promoCode,
        cart: cartData,
      );

      // Cache the validation result
      if (response.success && response.data != null) {
        await cacheService.cachePromoValidation(
          promoCode,
          jsonEncode({
            'id': response.data!.id,
            'name': response.data!.name,
            'description': response.data!.description,
            'discount_type': response.data!.discountType,
            'discount_value': response.data!.discountValue,
            'max_discount': response.data!.maxDiscount,
            'promo_code': response.data!.promoCode,
            'bundle': response.data!.bundle,
          }),
        );

        if (mounted) {
          setState(() {
            _appliedPromo = response.data;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Promo diterapkan: ${response.data!.name}'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        throw Exception(response.message);
      }
    } on SocketException catch (e) {
      debugPrint('❌ Network error validating promo: $e');

      // Try fallback to stale cache
      try {
        final cacheService = context.read<CacheService>();
        final staleCached = await cacheService.getCachedPromoValidation(
          promoCode,
          maxAge: Duration(days: 7),
        );

        if (staleCached != null) {
          debugPrint('⚠️ Using stale cached promo validation as fallback');
          final validationJson =
              jsonDecode(staleCached) as Map<String, dynamic>;

          if (mounted) {
            setState(() {
              _appliedPromo = PromoValidation.fromJson(validationJson);
            });

            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('⚠️ Menggunakan promo offline (data lama)'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
      } catch (e) {
        debugPrint('⚠️ Fallback cache failed: $e');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Tidak dapat validasi promo - jaringan error'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Error validating promo: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Promo tidak valid: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Helper untuk hitung total amount
  double _calculateTotalAmount() {
    return _cart.values.fold(
      0,
      (sum, item) => sum + (item.product.basePrice * item.quantity),
    );
  }

  void _filterTables(String query) {
    _tableFilterDebounce?.cancel();
    _tableFilterDebounce = Timer(const Duration(milliseconds: 150), () {
      if (mounted) {
        setState(() {
          if (query.isEmpty) {
            _filteredTables = _tables;
          } else {
            _filteredTables = _tables.where((table) {
              return table.tableNumber.toLowerCase().contains(
                query.toLowerCase(),
              );
            }).toList();
          }
        });

        debugPrint(
          '🔍 Filter tables: query="$query", found=${_filteredTables.length} tables',
        );

        // Always show overlay when there are filtered tables
        if (_filteredTables.isNotEmpty) {
          _showOverlay();
        } else {
          _removeOverlay();
        }
      }
    });
  }

  void _selectTable(String tableNumber) {
    debugPrint('🎯 _selectTable called with: $tableNumber');
    debugPrint(
      '🎯 Before setState - _selectedTableNumber: $_selectedTableNumber',
    );
    debugPrint(
      '🎯 Before setState - _tableSearchController.text: ${_tableSearchController.text}',
    );

    // Find the table object to get table_id
    final selectedTable = _tables.firstWhere(
      (table) => table.tableNumber == tableNumber,
      orElse: () => _tables.first,
    );

    setState(() {
      _selectedTableNumber = tableNumber;
      _selectedTableId = selectedTable.id;
      _tableSearchController.text = tableNumber;
    });

    debugPrint(
      '🎯 After setState - _selectedTableNumber: $_selectedTableNumber',
    );
    debugPrint('🎯 After setState - _selectedTableId: $_selectedTableId');
    debugPrint(
      '🎯 After setState - _tableSearchController.text: ${_tableSearchController.text}',
    );

    _removeOverlay();
    _tableFocusNode.unfocus();
  }

  void _showOverlay() {
    _removeOverlay();

    debugPrint(
      '🔍 Showing table overlay with ${_filteredTables.length} tables',
    );

    _overlayEntry = OverlayEntry(
      builder: (overlayContext) => Positioned(
        width: 300,
        child: CompositedTransformFollower(
          link: _layerLink,
          showWhenUnlinked: false,
          offset: const Offset(0, 56),
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(8),
            color: Colors.white,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: _filteredTables.length,
                  itemBuilder: (context, index) {
                    final table = _filteredTables[index];
                    return Material(
                      color: Colors.white,
                      child: InkWell(
                        onTap: () {
                          debugPrint(
                            '🎯 InkWell tapped for table: ${table.tableNumber}',
                          );
                          _selectTable(table.tableNumber);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: index < _filteredTables.length - 1
                                    ? Colors.grey.shade200
                                    : Colors.transparent,
                                width: 1,
                              ),
                            ),
                          ),
                          child: Text(
                            table.tableNumber,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
    debugPrint('✅ Overlay inserted with ${_filteredTables.length} items');
  }

  void _adjustExistingBundleItems() {
    if (_appliedPromo == null || !_appliedPromo!.isBundle) return;

    final bundleProductId = _appliedPromo!.bundleProductId!;
    final bundleRequiredQty = _appliedPromo!.bundleRequiredQty;

    if (_cart.containsKey(bundleProductId)) {
      final cartItem = _cart[bundleProductId]!;
      final currentQty = cartItem.quantity;

      if (currentQty < bundleRequiredQty) {
        debugPrint(
          '🎁 Auto-adjusting existing bundle item from $currentQty to $bundleRequiredQty',
        );
        cartItem.quantity = bundleRequiredQty;

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Qty ${cartItem.product.name} disesuaikan ke $bundleRequiredQty untuk bundle',
              ),
              backgroundColor: Colors.blue,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    }
  }

  void _resetBundleQuantities() {
    if (_appliedPromo == null || !_appliedPromo!.isBundle) return;

    final bundleProductId = _appliedPromo!.bundleProductId!;
    final bundleRequiredQty = _appliedPromo!.bundleRequiredQty;

    if (_cart.containsKey(bundleProductId)) {
      final cartItem = _cart[bundleProductId]!;
      final currentQty = cartItem.quantity;

      if (currentQty == bundleRequiredQty) {
        debugPrint('🔄 Resetting bundle quantity from $currentQty to 1');
        cartItem.quantity = 1;

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Qty ${cartItem.product.name} dikembalikan ke 1'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    }
  }

  void _showNoteDialog(CartItem cartItem) {
    final noteController = TextEditingController(text: cartItem.note);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Catatan Pesanan'),
        content: TextField(
          controller: noteController,
          decoration: const InputDecoration(
            hintText: 'Masukkan catatan...',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                cartItem.note = noteController.text;
              });
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  Future<void> _createOrder() async {
    if (_isCreatingOrder) {
      debugPrint(
        '⚠️ Order creation already in progress, ignoring duplicate call',
      );
      return;
    }

    setState(() => _isCreatingOrder = true);
    debugPrint('🔒 Order creation started, button disabled');

    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => Center(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LoadingAnimationWidget.flickr(
                    leftDotColor: Colors.blue,
                    rightDotColor: Colors.orange,
                    size: 50,
                  ),
                  const SizedBox(height: 16),
                  const Text('Membuat pesanan...'),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Set default values for optional fields
    if (_customerNameController.text.isEmpty) {
      _customerNameController.text = '';
    }

    if (_customerPhoneController.text.isEmpty) {
      _customerPhoneController.text = '';
    }

    if (_selectedTableNumber == null || _selectedTableNumber!.isEmpty) {
      setState(() => _isCreatingOrder = false);
      if (mounted) Navigator.of(context).pop();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Nomor meja harus dipilih')));
      return;
    }

    if (_cart.isEmpty) {
      setState(() => _isCreatingOrder = false);
      if (mounted) Navigator.of(context).pop();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Keranjang masih kosong')));
      return;
    }

    // Prepare order data outside try-catch so it can be used in catch blocks
    final orderData = {
      'order': {
        'table_id': _selectedTableId!,
        'table_number': _selectedTableNumber!,
        'customer_name': _customerNameController.text,
        'customer_phone': _customerPhoneController.text,
        'notes': _notesController.text.isEmpty ? '' : _notesController.text,
        'referral_code': _referralCodeController.text.isEmpty
            ? ''
            : _referralCodeController.text,
        'order_method': _orderMethod,
        'promo_code': _promoCodeController.text.isEmpty
            ? ''
            : _promoCodeController.text,
        'request_id':
            '${DateTime.now().millisecondsSinceEpoch}_${_customerNameController.text.hashCode}',
      },
      'order_details': _cart.values.map((item) {
        final orderDetailItem = {
          'product_id': item.product.id,
          'quantity': item.quantity,
          'note': item.note.isEmpty ? '' : item.note,
        };

        if (item.selectedVariants != null &&
            item.selectedVariants!.isNotEmpty) {
          orderDetailItem['variants'] = item.selectedVariants!.entries.map((
            entry,
          ) {
            return {'group_id': entry.key, 'option_id': entry.value};
          }).toList();
        }

        return orderDetailItem;
      }).toList(),
    };

    try {
      final orderRepository = context.read<OrderRepository>();

      debugPrint('📤 Creating order with data: ${jsonEncode(orderData)}');

      final startTime = DateTime.now();
      final response = await orderRepository.createOrder(orderData);
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);

      debugPrint('✅ Order created in ${duration.inMilliseconds}ms');
      debugPrint('📦 Response: ${jsonEncode(response)}');

      // Response structure: { success, message, data: { id, store_id, ... } }
      final orderDataResponse = response['data'];
      final orderId = orderDataResponse['id'] as String;

      // The new API returns grand_total directly, not in amounts object
      int totalAmount;
      if (orderDataResponse['grand_total'] != null) {
        final grandTotal = orderDataResponse['grand_total'];
        if (grandTotal is String) {
          totalAmount = double.parse(grandTotal).toInt();
        } else {
          totalAmount = (grandTotal as num).toInt();
        }
      } else if (orderDataResponse['amounts'] != null &&
          orderDataResponse['amounts']['grand_total'] != null) {
        totalAmount = (orderDataResponse['amounts']['grand_total'] as num)
            .toInt();
      } else if (orderDataResponse['total_amount'] != null) {
        totalAmount = (orderDataResponse['total_amount'] as num).toInt();
      } else {
        totalAmount = 0;
      }

      debugPrint('💰 Order ID: $orderId, Total Amount: $totalAmount');

      if (mounted) {
        setState(() => _isCreatingOrder = false);

        // Close loading dialog immediately
        Navigator.of(context).pop();

        // Print in background without blocking UI
        // Gunakan _printPaymentReceipt dengan PaymentMethod kosong untuk pending orders
        _printPaymentReceipt(
              orderId,
              PaymentMethod('', 'Pesanan Sedang Diproses', Icons.receipt),
              0,
              0,
              0,
              billType: 'OPEN_BILL',
            )
            .then((_) {
              debugPrint('✅ OPEN BILL printed in background');
            })
            .catchError((e) {
              debugPrint('❌ Background print error: $e');
            });

        // Removed: listenForOrderStatusChanges() - no longer needed
        // Printing is now handled in orders_page.dart when user clicks "Proses" button

        if (!mounted) return;

        // Skip success dialog, just show snackbar and clear form
        _clearForm();

        // Note: Auto-refresh removed to prevent BLoC emit errors
        // Products refresh will happen on next manual action or page reload

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pesanan berhasil dibuat!'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }

        // Optional: Uncomment below if you want to show payment dialog automatically
        // final shouldPay = await _showSuccessDialog(orderId, totalAmount);
        // if (!mounted) return;
        // if (shouldPay == true) {
        //   await _showPaymentDialog(orderId, totalAmount, orderDataResponse);
        // }
      }
    } on SocketException catch (e) {
      debugPrint('❌ Network error - Order going to queue: $e');

      // Network error - queue the order
      if (mounted) {
        setState(() => _isCreatingOrder = false);
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (!mounted) return;

      _queueOrderOffline(orderData);
    } catch (e, stackTrace) {
      debugPrint('❌ Failed to create order: $e');
      debugPrint('Stack trace: $stackTrace');

      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (!mounted) return;

      String errorMessage = 'Gagal membuat pesanan';
      final errorStr = e.toString();

      if (errorStr.contains('Exception: ')) {
        final parts = errorStr.split('Exception: ');
        if (parts.length > 1) {
          errorMessage = parts[1].trim();
        }
      } else {
        errorMessage = errorStr;
      }

      // Check if it's a network-related error
      if (errorStr.contains('SocketException') ||
          errorStr.contains('ClientException') ||
          errorStr.contains('TimeoutException') ||
          errorStr.contains('Connection refused')) {
        debugPrint('❌ Network error detected - Order going to queue');
        _queueOrderOffline(orderData);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCreatingOrder = false;
          _lastOrderCreationAttempt = null;
        });
      }
    }
  }

  /// Queue order untuk offline mode - akan sync saat server hidup lagi
  Future<void> _queueOrderOffline(Map<String, dynamic> orderData) async {
    try {
      // Save to shared preferences for offline queue
      final prefs = await SharedPreferences.getInstance();
      final queueJson = prefs.getString('order_queue') ?? '[]';
      final queueList = jsonDecode(queueJson) as List;

      queueList.add({
        'id': '${DateTime.now().millisecondsSinceEpoch}',
        'order_data': orderData,
        'created_at': DateTime.now().toIso8601String(),
        'status': 'pending',
      });

      await prefs.setString('order_queue', jsonEncode(queueList));

      debugPrint(
        '📦 Order queued for offline: ${queueList.length} items in queue',
      );

      _clearForm();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '📦 Pesanan tersimpan offline, akan dikirim saat server kembali online',
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Error queueing order: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan pesanan offline: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _clearForm() {
    setState(() {
      _cart.clear();
      _customerNameController.clear();
      _customerPhoneController.clear();
      _selectedTableNumber = null;
      _selectedTableId = null;
      _tableSearchController.clear();
      _notesController.clear();
      _promoCodeController.clear();
      _referralCodeController.clear();
      _appliedPromo = null;
      _selectedVoucherCode = null;
      _orderMethod = 'DINE_IN';
    });
  }

  Future<bool?> _showSuccessDialog(String orderId, int totalAmount) async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle,
                  color: Colors.green.shade600,
                  size: 60,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Pesanan Berhasil Dibuat!',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade100),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Meja:',
                          style: TextStyle(fontSize: 15, color: Colors.black54),
                        ),
                        Text(
                          _selectedTableNumber ?? '-',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Customer:',
                          style: TextStyle(fontSize: 15, color: Colors.black54),
                        ),
                        Flexible(
                          child: Text(
                            _customerNameController.text,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                            textAlign: TextAlign.right,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total:',
                          style: TextStyle(fontSize: 15, color: Colors.black54),
                        ),
                        Text(
                          NumberFormat.currency(
                            locale: 'id_ID',
                            symbol: 'Rp ',
                            decimalDigits: 0,
                          ).format(totalAmount),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.green.shade700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.orange.shade700,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'OPEN BILL telah dicetak',
                        style: TextStyle(fontSize: 13, color: Colors.black87),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Apakah Anda ingin langsung melakukan pembayaran?',
                style: TextStyle(fontSize: 15, color: Colors.black87),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(
                          color: Colors.grey.shade400,
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Tidak',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(dialogContext, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade600,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.payment, size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Bayar Sekarang',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showPaymentDialog(
    String orderId,
    int totalAmount,
    Map<String, dynamic> orderDataResponse,
  ) async {
    // Payment dialog implementation - simplified version
    // Full implementation available in backup file
    debugPrint('💳 Payment dialog opened');

    // For now, just show a simple message
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Payment dialog - implementation in progress'),
        backgroundColor: Colors.blue,
      ),
    );
  }

  /// Print receipt menggunakan format _printPaymentReceipt yang sama dengan orders_page
  Future<void> _printPaymentReceipt(
    String orderId,
    PaymentMethod method,
    double amount,
    double received,
    double changeAmount, {
    String? billType,
  }) async {
    try {
      final printerRepo = PrinterRepository();

      // Get cashier printer
      final cashierPrinter = await printerRepo.getCashierPrinter();
      if (cashierPrinter == null || !cashierPrinter.isEnabled) {
        debugPrint('⚠️ Cashier printer tidak tersedia');
        return;
      }

      // Get store details for receipt header
      String? storeAddress;
      String? storePhone;
      String? storeLogoUrl;
      String storeName = '';
      try {
        final storeRepo = StoreRepository(dioClient: DioClient());
        final store = await storeRepo.getStoreDetails();
        storeName = store.name ?? '';
        storeAddress = store.address;
        storePhone = store.phone;
        storeLogoUrl = store.logoUrl;
      } catch (e) {
        debugPrint('⚠️ Could not fetch store details: $e');
      }

      // Fetch order detail to get items and financial info
      double subtotal = 0;
      double discount = 0;
      double serviceCharge = 0;
      double tax = 0;
      List<CartItemData>? cartItems;

      try {
        final orderRepo = context.read<OrderRepository>();
        final orderResponse = await orderRepo.getOrderDetail(orderId);
        final orderData = orderResponse['data'];

        // Convert items to CartItemData
        cartItems = [];
        if (orderData['items'] != null &&
            (orderData['items'] as List).isNotEmpty) {
          cartItems = (orderData['items'] as List).map((item) {
            return CartItemData(
              name: item['product_name'] ?? '',
              quantity: item['qty'] ?? 1,
              price:
                  double.tryParse(item['unit_price']?.toString() ?? '0') ?? 0,
              variants: item['variants'] != null
                  ? (item['variants'] as List).map((v) {
                      return {
                        'option_name':
                            '${v['group_name']}: ${v['option_name']}',
                      };
                    }).toList()
                  : null,
            );
          }).toList();
        }

        // Get financial info
        if (orderData['subtotal'] != null) {
          subtotal =
              double.tryParse(orderData['subtotal']?.toString() ?? '0') ?? 0;
        }
        if (orderData['discount_total'] != null) {
          discount =
              double.tryParse(orderData['discount_total']?.toString() ?? '0') ??
              0;
        }

        // Get taxes and service charge dari API
        double scRate = 0;
        double taxRate = 0;

        if (orderData['taxes'] != null &&
            (orderData['taxes'] as List).isNotEmpty) {
          for (var taxItem in orderData['taxes']) {
            final nameLower = (taxItem['tax_name'] ?? '')
                .toString()
                .toLowerCase();
            if (nameLower.contains('service') ||
                nameLower.contains('sc') ||
                nameLower.contains('service charge')) {
              serviceCharge +=
                  double.tryParse(taxItem['amount']?.toString() ?? '0') ?? 0;
              scRate +=
                  double.tryParse(taxItem['rate']?.toString() ?? '0') ?? 0;
            } else {
              tax += double.tryParse(taxItem['amount']?.toString() ?? '0') ?? 0;
              taxRate +=
                  double.tryParse(taxItem['rate']?.toString() ?? '0') ?? 0;
            }
          }
        }

        // Extract order info for receipt
        final orderNumber = orderData['order_number'] ?? orderId;
        final orderMethod =
            orderData['order_type']?.toString().toUpperCase() ?? 'DINE_IN';
        final tableNumber = orderData['table_number']?.toString();
        final customerName = orderData['customer_name'];
        final customerPhone = orderData['customer_phone'];

        // Format receipt - either as bill (Open Bill) or payment receipt
        String receiptText;

        if (billType != null) {
          // For Open Bill, use formatPaymentReceipt without payment method if pending
          final isPending =
              orderData['status'] != null &&
              orderData['status'].toString().toLowerCase() == 'pending';

          // Recalculate SC and Tax jika discount > 0
          double recalculatedSC = serviceCharge;
          double recalculatedTax = tax;

          if (discount > 0 && (scRate > 0 || taxRate > 0)) {
            final baseAfterDiscount = subtotal - discount;

            if (scRate > 0) {
              recalculatedSC = baseAfterDiscount * (scRate / 100);
            }

            if (taxRate > 0) {
              final baseForTax = baseAfterDiscount + recalculatedSC;
              recalculatedTax = baseForTax * (taxRate / 100);
            }
          }

          final grandTotal =
              double.tryParse(orderData['grand_total']?.toString() ?? '0') ?? 0;

          receiptText = ReceiptFormatter.formatPaymentReceipt(
            orderId: orderNumber,
            paymentTime: DateTime.now(),
            totalAmount: grandTotal,
            paymentMethod: isPending ? '' : method.label,
            storeName: storeName,
            storeAddress: storeAddress,
            storePhone: storePhone,
            logoUrl: storeLogoUrl,
            orderMethod: orderMethod,
            tableNumber: tableNumber,
            customerName: customerName,
            customerPhone: customerPhone,
            items: cartItems,
            subtotal: subtotal,
            discount: discount,
            serviceCharge: recalculatedSC,
            tax: recalculatedTax,
            tenderedAmount: null,
            changeAmount: null,
          );
        } else {
          // Format as payment receipt (normal payment)
          double recalculatedSC = serviceCharge;
          double recalculatedTax = tax;

          if (discount > 0 && (scRate > 0 || taxRate > 0)) {
            final baseAfterDiscount = subtotal - discount;

            if (scRate > 0) {
              recalculatedSC = baseAfterDiscount * (scRate / 100);
            }

            if (taxRate > 0) {
              final baseForTax = baseAfterDiscount + recalculatedSC;
              recalculatedTax = baseForTax * (taxRate / 100);
            }
          }

          final grandTotal =
              double.tryParse(orderData['grand_total']?.toString() ?? '0') ?? 0;

          receiptText = ReceiptFormatter.formatPaymentReceipt(
            orderId: orderNumber,
            paymentTime: DateTime.now(),
            totalAmount: grandTotal,
            paymentMethod: method.label,
            storeName: storeName,
            storeAddress: storeAddress,
            storePhone: storePhone,
            logoUrl: storeLogoUrl,
            orderMethod: orderMethod,
            tableNumber: tableNumber,
            customerName: customerName,
            customerPhone: customerPhone,
            items: cartItems,
            subtotal: subtotal,
            discount: discount,
            serviceCharge: recalculatedSC,
            tax: recalculatedTax,
            tenderedAmount: received,
            changeAmount: changeAmount,
          );
        }

        // Convert to printer bytes (with image support for logo)
        debugPrint('🖨️ Converting payment receipt to ESC/POS format...');
        final data = await _textToPrinterBytesWithImage(receiptText);

        // Send to printer
        debugPrint(
          '🖨️ [PAYMENT RECEIPT] Sending to ${cashierPrinter.name}...',
        );
        final success = await _sendToKitchenPrinter(cashierPrinter, data);

        if (success) {
          debugPrint(
            '✅ [PAYMENT RECEIPT] Printed successfully to ${cashierPrinter.name}',
          );
        } else {
          debugPrint(
            '❌ [PAYMENT RECEIPT] Failed to print to ${cashierPrinter.name}',
          );
        }
      } catch (e) {
        debugPrint('⚠️ Could not fetch order details: $e');
      }
    } catch (e) {
      debugPrint('❌ Error printing receipt: $e');
      rethrow;
    }
  }

  /// Send data ke kitchen printer via socket
  Future<bool> _sendToKitchenPrinter(
    PrinterConfig printer,
    List<int> data,
  ) async {
    Socket? socket;

    try {
      debugPrint(
        '🔌 [SOCKET] Connecting to ${printer.name} at ${printer.ip}:${printer.port}',
      );

      socket = await Socket.connect(
        printer.ip,
        int.parse(printer.port),
        timeout: const Duration(seconds: 5),
      );

      debugPrint('🔌 [SOCKET] ✅ Connected successfully');
      debugPrint('🔌 [SOCKET] Sending ${data.length} bytes...');

      socket.add(data);
      await socket.flush();

      debugPrint('🔌 [SOCKET] ✅ Data sent and flushed');

      await socket.close();
      debugPrint('🔌 [SOCKET] ✅ Socket closed');

      return true;
    } catch (e) {
      debugPrint(
        '❌ [SOCKET ERROR] Error connecting/sending to ${printer.name} (${printer.ip}:${printer.port}): $e',
      );
      debugPrint('❌ [SOCKET ERROR] Stack trace: ${StackTrace.current}');
      return false;
    } finally {
      socket?.destroy();
    }
  }

  /// Convert text ke bytes untuk thermal printer (ESC/POS commands) - async version with image support
  Future<List<int>> _textToPrinterBytesWithImage(String text) async {
    const esc = 0x1B;
    const gs = 0x1D;
    final List<int> bytes = [];

    // ESC @ - Initialize
    bytes.addAll([esc, 0x40]);

    // ESC ! - Select print mode
    bytes.addAll([esc, 0x21, 0x00]); // Normal mode

    // Parse text and handle IMAGE markers
    final lines = text.split('\n');
    bool inImageBlock = false;
    String? logoUrl;
    List<String> textLines = [];

    for (final line in lines) {
      if (line.contains('[IMAGE_START]')) {
        inImageBlock = true;
      } else if (line.contains('[IMAGE_END]')) {
        inImageBlock = false;
      } else if (inImageBlock && logoUrl == null) {
        logoUrl = line.trim();
      } else if (!inImageBlock) {
        textLines.add(line);
      }
    }

    // Process logo image if found
    if (logoUrl != null && logoUrl.isNotEmpty) {
      debugPrint('🖼️ Downloading logo from: $logoUrl');

      // Center align before logo
      bytes.addAll([esc, 0x61, 0x01]); // ESC a 1 - Center alignment

      final imageBytes = await ReceiptFormatter.downloadAndConvertImageToEscPos(
        logoUrl,
      );
      if (imageBytes.isNotEmpty) {
        bytes.addAll(imageBytes);
        // Add line feed after image
        bytes.add(0x0A);
        bytes.add(0x0A);
      }

      // Back to left align
      bytes.addAll([esc, 0x61, 0x00]); // ESC a 0 - Left alignment
    }

    // Add text content
    final cleanText = textLines.join('\n');
    bytes.addAll(const Utf8Encoder().convert(cleanText));

    // GS V - Cut paper
    bytes.addAll([gs, 0x56, 0x00]); // Partial cut

    // ESC m - Buzzer
    bytes.addAll([esc, 0x69]); // Optional beep

    return bytes;
  }

  /// Convert text ke bytes untuk thermal printer (ESC/POS commands) - sync version without image
  List<int> _textToPrinterBytes(String text) {
    const esc = 0x1B;
    const gs = 0x1D;

    final List<int> bytes = [];

    // ESC @ - Initialize
    bytes.addAll([esc, 0x40]);

    // ESC ! - Select print mode
    bytes.addAll([esc, 0x21, 0x00]); // Normal mode

    // Set line spacing ke default (30 dots)
    bytes.addAll([esc, 0x32]); // ESC 2 - Default line spacing

    // Remove image markers from text
    String cleanText = text;
    cleanText = cleanText.replaceAll(
      RegExp(r'\[IMAGE_START\].*?\[IMAGE_END\]', dotAll: true),
      '',
    );

    // Add text content
    bytes.addAll(cleanText.codeUnits);

    // Lebih banyak line feed untuk memastikan semua tercetak
    for (int i = 0; i < 10; i++) {
      bytes.add(0x0A); // LF - 10x line feed untuk jarak cukup
    }

    // Cut paper (if supported)
    bytes.addAll([gs, 0x56, 0x00]); // GS V 0 - Full cut

    debugPrint(
      '🔡 [BYTES] ESC/POS byte conversion: ${text.length} chars → ${bytes.length} bytes',
    );

    return bytes;
  }

  void _showLanguageDialog() {
    final languageProvider = context.read<LanguageProvider>();
    showDialog(
      context: context,
      builder: (context) => Consumer<LanguageProvider>(
        builder: (context, provider, _) {
          final locale = provider.currentLanguage;
          return AlertDialog(
            title: Text(AppLocalizations.get('select_language', locale)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(AppLocalizations.get('indonesia', locale)),
                  trailing: locale == 'id' ? const Icon(Icons.check) : null,
                  onTap: () {
                    provider.setLanguage('id');
                    Navigator.pop(context);
                  },
                ),
                ListTile(
                  title: Text(
                    AppLocalizations.get('chinese_traditional', locale),
                  ),
                  trailing: locale == 'zh' ? const Icon(Icons.check) : null,
                  onTap: () {
                    provider.setLanguage('zh');
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Consumer<LanguageProvider>(
          builder: (context, languageProvider, _) {
            return Text(
              AppLocalizations.get(
                'create_order_title',
                languageProvider.currentLanguage,
              ),
            );
          },
        ),
        actions: [
          // Language Selection Button
          Consumer<LanguageProvider>(
            builder: (context, languageProvider, _) {
              return PopupMenuButton<String>(
                icon: const Icon(Icons.language),
                tooltip: 'Pilih Bahasa',
                onSelected: (String value) {
                  final langCode = value == 'Indonesia'
                      ? 'id'
                      : value == '中文 (Traditional)'
                      ? 'zh'
                      : 'id';
                  context.read<LanguageProvider>().setLanguage(langCode);

                  final langName = value == 'Indonesia'
                      ? 'Bahasa Indonesia'
                      : value == '中文 (Traditional)'
                      ? '繁體中文'
                      : value;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppLocalizations.get(
                          'language_changed',
                          languageProvider.currentLanguage,
                          params: {'lang': langName},
                        ),
                      ),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                  debugPrint('🌐 Language changed to: $value ($langCode)');
                },
                itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                  const PopupMenuItem<String>(
                    value: 'Indonesia',
                    child: Row(
                      children: [
                        Text('🇮🇩'),
                        SizedBox(width: 12),
                        Text('Bahasa Indonesia'),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: '中文 (Traditional)',
                    child: Row(
                      children: [
                        Text('🇨🇳'),
                        SizedBox(width: 12),
                        Text('繁體中文'),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),

          // Refresh Cache Button
          BlocBuilder<ProductBloc, ProductState>(
            builder: (context, state) {
              final isLoading = state is ProductLoading;
              return IconButton(
                icon: isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Icon(Icons.refresh),
                tooltip: 'Refresh Products',
                onPressed: isLoading
                    ? null
                    : () {
                        debugPrint('🔄 Manual refresh triggered');
                        context.read<ProductBloc>().add(const LoadProducts());

                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              '📡 Updating products from server...',
                            ),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
              );
            },
          ),

          // Network Quality Indicator - Warna saja
          Padding(
            padding: const EdgeInsets.all(16),
            child: Tooltip(
              message: 'Status Jaringan',
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: Colors.green,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.green.withValues(alpha: 0.5),
                      blurRadius: 4,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      drawer: const AppDrawer(),
      body: Consumer<LanguageProvider>(
        builder: (context, languageProvider, _) {
          final locale = languageProvider.currentLanguage;
          final t = (String key, {Map<String, String>? params}) =>
              AppLocalizations.get(key, locale, params: params);

          return Row(
            children: [
              Expanded(
                flex: 2,
                child: ProductsSection(
                  onAddToCart: _addToCart,
                  onRemoveFromCart: _removeFromCart,
                ),
              ),
              Expanded(
                flex: 2,
                child: OrderListSection(
                  cart: _cart,
                  appliedPromo: _appliedPromo,
                  onAddToCart: _addToCart,
                  onRemoveFromCart: _removeFromCart,
                  onShowNoteDialog: _showNoteDialog,
                ),
              ),
              Expanded(
                flex: 2,
                child: PaymentSectionLocalized(
                  customerNameController: _customerNameController,
                  customerPhoneController: _customerPhoneController,
                  tableSearchController: _tableSearchController,
                  notesController: _notesController,
                  promoCodeController: _promoCodeController,
                  referralCodeController: _referralCodeController,
                  orderMethod: _orderMethod,
                  selectedTableNumber: _selectedTableNumber,
                  appliedPromo: _appliedPromo,
                  filteredTables: _filteredTables,
                  isLoadingTables: _isLoadingTables,
                  tableFocusNode: _tableFocusNode,
                  layerLink: _layerLink,
                  cart: _cart,
                  activeTaxes: _activeTaxes,
                  isCreatingOrder: _isCreatingOrder,
                  vouchers: _vouchers,
                  isLoadingVouchers: _isLoadingVouchers,
                  selectedVoucherCode: _selectedVoucherCode,
                  onOrderMethodChanged: (method) =>
                      setState(() => _orderMethod = method),
                  onValidatePromoCode: _validatePromoCode,
                  onRemovePromo: () {
                    _resetBundleQuantities();
                    setState(() {
                      _appliedPromo = null;
                      _promoCodeController.clear();
                      _selectedVoucherCode = null;
                    });
                  },
                  onVoucherChanged: (code) {
                    setState(() {
                      _selectedVoucherCode = code;
                      _promoCodeController.text = code ?? '';
                    });
                  },
                  onTableSearchChanged: (value) {
                    // When user selects from dropdown, update the selected table
                    // Find the table object to get table_id
                    final selectedTable = _tables.firstWhere(
                      (table) => table.tableNumber == value,
                      orElse: () => _tables.first,
                    );

                    setState(() {
                      _selectedTableNumber = value;
                      _selectedTableId = selectedTable.id;
                      _tableSearchController.text = value;
                    });
                    debugPrint(
                      '✅ Table selected from dropdown: $value (ID: ${selectedTable.id})',
                    );
                  },
                  onCreateOrder: () {
                    final now = DateTime.now();
                    if (_lastOrderCreationAttempt != null &&
                        now.difference(_lastOrderCreationAttempt!).inSeconds <
                            2) {
                      debugPrint(
                        '⚠️ Order creation blocked - too soon after last attempt',
                      );
                      return;
                    }

                    if (!_isCreatingOrder) {
                      _lastOrderCreationAttempt = now;
                      _createOrder();
                    }
                  },
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Colors.grey.shade300)),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 4,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  // Clear form
                  _clearForm();
                },
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(color: Colors.grey.shade400),
                ),
                child: const Text('BATAL'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: _cart.isEmpty || _isCreatingOrder
                    ? null
                    : _createOrder,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isCreatingOrder ? Colors.grey : Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  disabledBackgroundColor: Colors.grey[400],
                  disabledForegroundColor: Colors.white,
                ),
                child: _isCreatingOrder
                    ? SizedBox(
                        height: 20,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            ),
                            SizedBox(width: 8),
                            Text('MEMPROSES...'),
                          ],
                        ),
                      )
                    : const Text(
                        'BUAT DAN BAYAR',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
