import 'dart:convert';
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

import '../../../data/models/order/order_detail.dart';
import '../../../data/repositories/order_repository.dart';
import '../../../data/repositories/promotion_repository.dart';
import '../../../data/repositories/printer_repository.dart';
import '../../../core/services/checker_formatter.dart';
import '../../../core/services/image_printer_service.dart';
import '../../../core/services/network_printer_service.dart';
import '../../../data/models/printer/printer_config.dart';
import '../../bloc/product/product_bloc.dart';
import '../../bloc/product/product_event.dart';
import '../../bloc/product/product_state.dart';
import '../../bloc/tax/tax_bloc.dart';
import '../../bloc/tax/tax_event.dart';
import '../../bloc/tax/tax_state.dart';
import '../../../data/models/product/product_response.dart';
import '../../../data/models/promotion/promo_validation_response.dart';
import '../../../core/services/cache_service.dart';

class PaymentOrderPage extends StatefulWidget {
  final String orderId;
  final bool isAddItemsMode;

  const PaymentOrderPage({
    super.key,
    required this.orderId,
    this.isAddItemsMode = false,
  });

  @override
  State<PaymentOrderPage> createState() => _PaymentOrderPageState();
}

class CartItem {
  final String productId;
  final String productName;
  String categoryName; // Changed from final to allow enrichment
  final String imageUrl;
  int quantity;
  final int unitPrice;
  String note;
  final Map<String, String>? selectedVariants; // Variant IDs mapping
  final List<String>? variantNames; // Display names for variants

  CartItem({
    required this.productId,
    required this.productName,
    required this.categoryName,
    required this.imageUrl,
    required this.quantity,
    required this.unitPrice,
    this.note = '',
    this.selectedVariants,
    this.variantNames,
  });

  double get totalPrice => (quantity * unitPrice).toDouble();

  // Helper to generate unique cart key from product and variants
  String generateKey() {
    if (selectedVariants == null || selectedVariants!.isEmpty) {
      return '$productId|$note';
    }

    // Sort keys to ensure consistent key generation
    final sortedKeys = selectedVariants!.keys.toList()..sort();
    final variantString = sortedKeys
        .map((k) => '${k}:${selectedVariants![k]}')
        .join('|');
    return '${productId}_$variantString|$note';
  }

  // Helper to get formatted variant display text
  String getVariantDisplayText() {
    if (variantNames == null || variantNames!.isEmpty) {
      return '';
    }
    return variantNames!.join(', ');
  }
}

class _PaymentOrderPageState extends State<PaymentOrderPage> {
  bool _isLoading = true;
  String? _errorMessage;
  String _orderMethod = 'DINE_IN';
  bool _isProcessing = false;
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _activeTaxes = [];
  PromoValidation? _appliedPromo;
  final _customerNameController = TextEditingController();
  final _customerPhoneController = TextEditingController();
  final _tableNumberController = TextEditingController();
  final _promoCodeController = TextEditingController();
  final _referralCodeController = TextEditingController();
  final _notesController = TextEditingController();
  final Map<String, CartItem> _cart = {};

  // Track original items to detect new additions
  final Map<String, int> _originalItemQuantities = {};

  // Track order status
  String _orderDishStatus = 'PENDING';

  // Helper to get key for cart item
  String _getCartItemKey(CartItem item) {
    return '${item.productId}|${item.note}';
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

  Widget _buildPaymentMethodButton({
    required BuildContext context,
    required String method,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.white : Colors.grey.shade700,
              size: 22,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                method,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : Colors.grey.shade700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              const Icon(Icons.check_circle, color: Colors.white, size: 18),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadOrderDetail();
    context.read<ProductBloc>().add(const LoadProducts());
    context.read<TaxBloc>().add(const LoadActiveTaxes());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _tableNumberController.dispose();
    _promoCodeController.dispose();
    _referralCodeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadOrderDetail() async {
    try {
      final repository = context.read<OrderRepository>();
      final response = await repository.getOrderDetail(widget.orderId);

      debugPrint('📥 Order Detail Response: ${response['data']}');

      final orderDetail = OrderDetail.fromJson(response['data']);

      if (!mounted) return;

      // Load items into cart and track original quantities
      // Consolidate items with same product_id and note
      // Skip cancelled/void items - they should not appear in the cart
      final Map<String, CartItem> consolidatedCart = {};
      final Map<String, int> consolidatedOriginalQty = {};

      for (var item in orderDetail.items) {
        // Skip cancelled or void items
        if (item.status.toUpperCase() == 'CANCELLED' ||
            item.status.toUpperCase() == 'VOIDED' ||
            item.status.toLowerCase() == 'void') {
          debugPrint('⏭️  Skipping cancelled/void item: ${item.productName}');
          continue;
        }
        // Extract variant info from backend if available
        List<String>? variantNames;
        Map<String, String>? selectedVariants;

        if (item.variants != null && item.variants!.isNotEmpty) {
          debugPrint(
            '📦 Item "${item.productName}" has ${item.variants!.length} variants',
          );
          variantNames = item.variants!.map((v) => v.optionName).toList();
          selectedVariants = {};
          for (var v in item.variants!) {
            selectedVariants[v.groupId] = v.optionId;
            debugPrint(
              '   - Variant: ${v.groupName} = ${v.optionName} (+${v.priceAdjustment})',
            );
          }
          debugPrint('   - Display text: ${variantNames.join(", ")}');
        } else {
          debugPrint('📦 Item "${item.productName}" has NO variants');
        }

        // Generate key based on product_id, variants, and CLEAN note
        // Remove system notes (containing [CANCELLED], [QTY REDUCED]) from note for key generation
        String cleanNote = item.note;
        cleanNote = cleanNote.replaceAll(
          RegExp(r'\n?\[(?:CANCELLED|QTY REDUCED).*?\].*'),
          '',
        );
        cleanNote = cleanNote.trim();

        final tempItem = CartItem(
          productId: item.productId,
          productName: item.productName,
          categoryName: item.categoryName,
          imageUrl: item.imageUrl,
          quantity: item.quantity,
          unitPrice: item.unitPrice,
          note: cleanNote, // Use cleaned note for cart
          selectedVariants: selectedVariants,
          variantNames: variantNames,
        );
        final key = tempItem.generateKey();

        if (consolidatedCart.containsKey(key)) {
          // Merge quantities for same product_id, variants, and note
          final existing = consolidatedCart[key]!;
          existing.quantity += item.quantity;
          consolidatedOriginalQty[key] =
              (consolidatedOriginalQty[key] ?? 0) + item.quantity;
        } else {
          consolidatedCart[key] = tempItem;
          consolidatedOriginalQty[key] = item.quantity;
        }
      }

      // Transfer consolidated items to main cart
      for (var entry in consolidatedCart.entries) {
        _cart[entry.key] = entry.value;
      }

      // Track original quantities
      _originalItemQuantities.addAll(consolidatedOriginalQty);

      debugPrint(
        '📋 Loaded ${orderDetail.items.length} raw items, consolidated to ${_cart.length} unique items',
      );
      debugPrint('📊 Cart items:');
      for (var entry in _cart.entries) {
        final variantInfo =
            entry.value.variantNames != null &&
                entry.value.variantNames!.isNotEmpty
            ? ' [${entry.value.getVariantDisplayText()}]'
            : '';
        debugPrint(
          '   - ${entry.key}: ${entry.value.productName}$variantInfo qty=${entry.value.quantity}',
        );
      }
      debugPrint('📊 Original quantities: $_originalItemQuantities');

      // Load order info into controllers
      _customerNameController.text = orderDetail.customerName;
      _customerPhoneController.text = orderDetail.customerPhone;
      _tableNumberController.text = orderDetail.tableNumber;
      _notesController.text = orderDetail.notes;
      _promoCodeController.text = orderDetail.promoCode;
      _referralCodeController.text = orderDetail.referralCode;
      _orderMethod = orderDetail.orderMethod;

      // Track order dish status
      _orderDishStatus = (orderDetail.dishStatus ?? 'PENDING').toUpperCase();
      debugPrint('📊 Order Dish Status: $_orderDishStatus');

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  void _addToCart(Product product, {Map<String, String>? selectedVariants}) {
    // Calculate price with variant adjustments and collect variant names
    num finalPrice = product.basePrice;
    List<String>? variantNames;

    if (selectedVariants != null && selectedVariants.isNotEmpty) {
      variantNames = [];
      for (var variantGroup in product.variants) {
        final selectedOptionId = selectedVariants[variantGroup.id];
        if (selectedOptionId != null) {
          final option = variantGroup.options.firstWhere(
            (o) => o.id == selectedOptionId,
            orElse: () => variantGroup.options.first,
          );
          finalPrice += option.priceAdjustment;
          variantNames.add(option.name);
        }
      }
      debugPrint('🎨 Adding item with variants: ${variantNames.join(", ")}');
    }

    // Generate unique key based on product and variants
    final tempCartItem = CartItem(
      productId: product.id,
      productName: product.name,
      categoryName: product.categoryName,
      imageUrl: product.imageUrl,
      quantity: 1,
      unitPrice: finalPrice.toInt(),
      selectedVariants: selectedVariants,
      variantNames: variantNames,
    );
    final key = tempCartItem.generateKey();

    debugPrint('🔑 Cart key: $key');
    debugPrint('💰 Final price: $finalPrice (base: ${product.basePrice})');

    if (_cart.containsKey(key)) {
      setState(() {
        _cart[key]!.quantity++;
      });
      debugPrint('➕ Increased quantity to ${_cart[key]!.quantity}');
    } else {
      setState(() {
        _cart[key] = tempCartItem;
      });
      debugPrint('🆕 Added new item to cart');
    }

    debugPrint('📊 Cart now has ${_cart.length} unique items');
  }

  void _removeFromCart(String productId) {
    // Find the cart item with this productId (prioritize items with empty note)
    String? keyToRemove;

    // First try to find item with empty note (new items)
    final emptyNoteKey = '$productId|';
    if (_cart.containsKey(emptyNoteKey)) {
      keyToRemove = emptyNoteKey;
    } else {
      // Find any item with this productId
      for (var entry in _cart.entries) {
        if (entry.value.productId == productId) {
          keyToRemove = entry.key;
          break;
        }
      }
    }

    if (keyToRemove != null && _cart[keyToRemove] != null) {
      final currentQty = _cart[keyToRemove]!.quantity;
      final originalQty = _originalItemQuantities[keyToRemove] ?? 0;

      if (currentQty > 1) {
        setState(() {
          _cart[keyToRemove]!.quantity--;
        });
      } else {
        // Allow removing new items (originalQty == 0) or when not in add items mode
        if (!widget.isAddItemsMode || originalQty == 0) {
          setState(() {
            _cart.remove(keyToRemove);
          });
        }
      }
    }
  }

  void _showNoteDialog(CartItem cartItem) {
    final noteController = TextEditingController(text: cartItem.note);
    showDialog(
      context: context,
      builder: (context) => Consumer<LanguageProvider>(
        builder: (context, languageProvider, _) {
          final locale = languageProvider.currentLanguage;

          return AlertDialog(
            title: Text(AppLocalizations.get('order_notes', locale)),
            content: TextField(
              controller: noteController,
              decoration: InputDecoration(
                hintText: AppLocalizations.get('notes', locale),
                border: const OutlineInputBorder(),
              ),
              maxLines: 3,
              autofocus: true,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(AppLocalizations.get('cancel', locale)),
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
                child: Text(AppLocalizations.get('save', locale)),
              ),
            ],
          );
        },
      ),
    );
  }

  double get _subtotal {
    return _cart.values.fold(0.0, (sum, item) => sum + item.totalPrice);
  }

  double get _discountAmount {
    if (_appliedPromo == null) return 0.0;
    return _appliedPromo!.calculateDiscount(_subtotal).toDouble();
  }

  double get _subtotalAfterDiscount {
    return _subtotal - _discountAmount;
  }

  double get _taxAmount {
    double total = 0;
    for (var tax in _activeTaxes) {
      // Skip Service Charge for TAKE_AWAY
      if (_orderMethod == 'TAKE_AWAY' && tax['name'] == 'Service Charge') {
        continue;
      }
      total += _subtotalAfterDiscount * (tax['percentage'] / 100);
    }
    return total;
  }

  List<Map<String, dynamic>> get _applicableTaxes {
    if (_orderMethod == 'TAKE_AWAY') {
      return _activeTaxes
          .where((tax) => tax['name'] != 'Service Charge')
          .toList();
    }
    return _activeTaxes;
  }

  double get _total {
    return _subtotalAfterDiscount + _taxAmount;
  }

  /// Pre-cache all product image URLs
  Future<void> _cacheProductImages(List<Product> products) async {
    try {
      final cacheService = context.read<CacheService>();
      final imageUrls = <String, String>{};

      for (var product in products) {
        if (product.imageUrl.isNotEmpty &&
            product.imageUrl.startsWith('http')) {
          imageUrls[product.id] = product.imageUrl;
        }
      }

      if (imageUrls.isNotEmpty) {
        await cacheService.cacheProductImageUrls(imageUrls);
        debugPrint(
          '📷 Pre-cached ${imageUrls.length} product image URLs in edit_order_page',
        );
      }
    } catch (e) {
      debugPrint('❌ Error pre-caching product images: $e');
    }
  }

  Future<void> _validatePromoCode() async {
    final code = _promoCodeController.text.trim();
    if (code.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Masukkan kode promo')));
      return;
    }

    try {
      final repository = context.read<PromotionRepository>();
      final response = await repository.validatePromoCode(code);

      if (!mounted) return;

      if (response.success && response.data != null) {
        setState(() {
          _appliedPromo = response.data;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Promo "${response.data!.name}" berhasil diterapkan!',
            ),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        setState(() {
          _appliedPromo = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.message),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  List<CartItem> _getNewItems() {
    final newItems = <CartItem>[];

    for (var entry in _cart.entries) {
      final key = entry.key;
      final item = entry.value;
      final originalQty = _originalItemQuantities[key] ?? 0;
      final addedQty = item.quantity - originalQty;

      if (addedQty > 0) {
        // Create a new CartItem with only the added quantity
        // IMPORTANT: Preserve variant data from original item
        newItems.add(
          CartItem(
            productId: item.productId,
            productName: item.productName,
            categoryName: item.categoryName,
            imageUrl: item.imageUrl,
            quantity: addedQty,
            unitPrice: item.unitPrice,
            note: item.note,
            selectedVariants: item.selectedVariants, // Preserve variants!
            variantNames: item.variantNames, // Preserve variant names!
          ),
        );
      }
    }

    return newItems;
  }

  Future<void> _printCheckerReceiptForNewItems(
    List<CartItem> newItems,
    dynamic updateResponse,
  ) async {
    try {
      debugPrint(
        '📋 [PRINT CHECKER] Starting printer receipt for ${newItems.length} new items',
      );

      final printerRepo = PrinterRepository();

      // Get cashier printer
      debugPrint('📋 [PRINT CHECKER] Fetching cashier printer...');
      final cashierPrinter = await printerRepo.getCashierPrinter();

      if (cashierPrinter == null) {
        debugPrint('⚠️ [PRINT CHECKER] Cashier printer is NULL');
        return;
      }

      if (!cashierPrinter.isEnabled) {
        debugPrint('⚠️ [PRINT CHECKER] Cashier printer is DISABLED');
        return;
      }

      debugPrint(
        '✅ [PRINT CHECKER] Cashier printer found: ${cashierPrinter.name}',
      );

      // Calculate total quantity untuk pilihan print
      int totalQty = newItems.fold<int>(0, (sum, item) => sum + item.quantity);

      // Generate pilihan print: FIXED 1x, 2x, 3x saja
      final printOptions = [1, 2, 3];

      debugPrint('📋 [PRINT CHECKER] Print options: $printOptions');

      // Show dialog untuk user pilih berapa kali print
      if (!mounted) return;

      int selectedPrintCount = 1; // Default ke 1x

      final result = await showDialog<int>(
        context: context,
        barrierDismissible: false,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) => AlertDialog(
            title: const Text('Konfirmasi Print Checker'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Berapa kali cetak checker?',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Item yang ditambah:',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...newItems.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${item.productName} (${item.categoryName})',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              Text(
                                '${item.quantity}x',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: printOptions.map((count) {
                    final isSelected = selectedPrintCount == count;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          selectedPrintCount = count;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.blue
                              : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected
                                ? Colors.blue
                                : Colors.grey.shade300,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Text(
                          '${count}x',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.white : Colors.black87,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, selectedPrintCount),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                ),
                child: const Text('OK - Print'),
              ),
            ],
          ),
        ),
      );

      if (result == null) {
        debugPrint('📋 [PRINT CHECKER] User cancelled');
        return;
      }

      selectedPrintCount = result;
      debugPrint('📋 [PRINT CHECKER] User selected: $selectedPrintCount times');

      // Get items for printing - HANYA items yang baru ditambahkan
      List<dynamic> itemsForPrinting = [];

      if (widget.isAddItemsMode &&
          updateResponse != null &&
          updateResponse['data'] != null) {
        // Use ONLY newly added items dari addItemsToOrder response
        // This response contains ONLY the items that were just added
        itemsForPrinting = updateResponse['data'] as List;
        debugPrint(
          '📋 [PRINT CHECKER] Using ${itemsForPrinting.length} items BARU dari addItemsToOrder response',
        );
      } else {
        // Fallback: use newItems dari parameter (untuk mode non-add-items)
        itemsForPrinting = newItems.map((item) {
          return {
            'category_name': item.categoryName,
            'product_name': item.productName,
            'qty': item.quantity,
            'variants': item.variantNames ?? [],
          };
        }).toList();
        debugPrint(
          '📋 [PRINT CHECKER] Using ${itemsForPrinting.length} items dari newItems parameter',
        );
      }

      // Print checker sebanyak selectedPrintCount kali
      int successCount = 0;

      for (int printCount = 1; printCount <= selectedPrintCount; printCount++) {
        debugPrint(
          '📋 [PRINT CHECKER $printCount/$selectedPrintCount] Printing...',
        );

        // Use items untuk printing yang sudah include variants
        final itemList =
            itemsForPrinting.map((item) {
                  if (item is Map) {
                    return {
                      'category_name': item['category_name'] ?? 'Lainnya',
                      'product_name': item['product_name'] ?? 'Unknown',
                      'qty': item['qty'] ?? 0,
                      'variants': item['variants'] ?? [],
                    };
                  }
                  return {
                    'category_name': 'Lainnya',
                    'product_name': 'Unknown',
                    'qty': 0,
                    'variants': [],
                  };
                }).toList()
                as List<Map<String, dynamic>>;

        final checkerText = CheckerFormatter.formatCheckerSummaryWithMandarin(
          orderNumber: widget.orderId, // Use actual order ID
          tableNumber: _tableNumberController.text.isEmpty
              ? 'N/A'
              : _tableNumberController.text,
          items: itemList,
          isAddedItems:
              true, // This is from edit_order_page, so it's adding items
        );

        debugPrint(
          '📋 [PRINT CHECKER $printCount/$selectedPrintCount] Formatting checker with Mandarin...',
        );

        // Convert to image (support Mandarin)
        debugPrint(
          '📄 [PRINT CHECKER $printCount/$selectedPrintCount] Converting to image...',
        );
        final imageData = await ImagePrinterService.convertCheckerToImage(
          checkerText: checkerText,
          paperWidthMm: double.parse(cashierPrinter.paperWidth ?? '80'),
          dpiScale: 1.5,
        );

        if (imageData == null) {
          debugPrint(
            '❌ [PRINT CHECKER $printCount/$selectedPrintCount] Failed to convert to image, falling back to text',
          );
          // Fallback ke text
          final data = _textToPrinterBytes(checkerText);
          final success = await _sendToKitchenPrinter(cashierPrinter, data);
          if (success) {
            debugPrint(
              '✅ [PRINT CHECKER $printCount/$selectedPrintCount] SUCCESS (text fallback)',
            );
            successCount++;
          }
          continue;
        }

        debugPrint(
          '✅ [PRINT CHECKER $printCount/$selectedPrintCount] Converted to image (${imageData.length} bytes)',
        );

        debugPrint(
          '📋 [PRINT CHECKER $printCount/$selectedPrintCount] Sending to printer ${cashierPrinter.name}...',
        );
        final success = await NetworkPrinterService.sendImageToPrinter(
          printerIp: cashierPrinter.ip,
          printerPort: int.parse(cashierPrinter.port),
          imageData: imageData,
          cutPaper: true,
          copies: 1,
        );

        if (success) {
          debugPrint(
            '✅ [PRINT CHECKER $printCount/$selectedPrintCount] SUCCESS',
          );
          successCount++;
        } else {
          debugPrint(
            '❌ [PRINT CHECKER $printCount/$selectedPrintCount] FAILED',
          );
        }
      }

      // Now print to kitchen printers per item
      debugPrint('🍳 [KITCHEN PRINT] Starting kitchen print for new items...');
      await _printToKitchenPrintersForNewItems(newItems, updateResponse);

      // Show final success notification
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Print checker berhasil: $successCount/$selectedPrintCount kali',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ [PRINT CHECKER ERROR] Error printing checker: $e');
      debugPrint('❌ [PRINT CHECKER ERROR] Stack trace: ${StackTrace.current}');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Error saat print: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  /// Print new items ke kitchen printers sesuai kategori
  Future<void> _printToKitchenPrintersForNewItems(
    List<CartItem> newItems,
    dynamic updateResponse,
  ) async {
    try {
      debugPrint(
        '🍳 [KITCHEN INIT] Starting kitchen print for ${newItems.length} new items',
      );

      final printerRepo = PrinterRepository();

      if (newItems.isEmpty) {
        debugPrint('⚠️ [KITCHEN] Tidak ada items untuk diprint');
        return;
      }

      // GROUP items by product + variant combination
      final Map<String, CartItem> groupedItems = {};
      for (var item in newItems) {
        final key = item
            .generateKey(); // This generates unique key with variants
        if (groupedItems.containsKey(key)) {
          // Merge quantities
          groupedItems[key]!.quantity += item.quantity;
        } else {
          groupedItems[key] = item;
        }
      }

      final uniqueItems = groupedItems.values.toList();
      debugPrint(
        '🍳 [KITCHEN ITEMS] Total items to process: ${uniqueItems.length} (grouped from ${newItems.length})',
      );

      // Get semua printer kitchen yang aktif
      debugPrint('🍳 [KITCHEN REPO] Fetching active kitchen printers...');
      final availablePrinters = await printerRepo.getActiveKitchenPrinters();

      debugPrint(
        '🍳 [KITCHEN PRINTERS] Found ${availablePrinters.length} printer(s)',
      );

      if (availablePrinters.isEmpty) {
        debugPrint(
          'ℹ️ [KITCHEN] Tidak ada kitchen printer yang terhubung di device ini',
        );
        return;
      }

      debugPrint(
        '📱 [KITCHEN] Device punya ${availablePrinters.length} kitchen printer(s):',
      );
      for (var printer in availablePrinters) {
        debugPrint('   📱 - Name: ${printer.name}');
        debugPrint('   📱 - IP: ${printer.ip}:${printer.port}');
        debugPrint('   📱 - Category: ${printer.categoryName}');
        debugPrint('   📱 - Enabled: ${printer.isEnabled}');
      }

      // Print setiap item yang match dengan kategori printer yang tersedia
      int totalPrinted = 0;
      int totalSkipped = 0;

      for (var item in uniqueItems) {
        final categoryName = (item.categoryName ?? 'Uncategorized')
            .toString()
            .trim();
        final productName = item.productName;
        final qty = item.quantity;
        final notes = item.note;

        debugPrint(
          '🍳 [KITCHEN MATCH] Matching item: $qty x $productName (Category: "$categoryName")',
        );

        // Check apakah device punya printer untuk kategori ini
        PrinterConfig? matchingPrinter;

        if (categoryName == 'Uncategorized' || categoryName.isEmpty) {
          debugPrint(
            '⚠️ [KITCHEN SKIP] Category is uncategorized/empty - will print to all kitchen printers',
          );
          // For items without category, use the first available kitchen printer
          if (availablePrinters.isNotEmpty) {
            matchingPrinter = availablePrinters.first;
            debugPrint(
              '✅ [KITCHEN MATCH] Using default printer: ${matchingPrinter.name}',
            );
          }
        } else {
          try {
            matchingPrinter = availablePrinters.firstWhere(
              (p) =>
                  p.categoryName?.toLowerCase() == categoryName.toLowerCase(),
            );
          } catch (e) {
            matchingPrinter = null;
          }
        }

        if (matchingPrinter != null) {
          totalPrinted++;
          debugPrint(
            '✅ [KITCHEN MATCH] FOUND matching printer: ${matchingPrinter.name}',
          );
          debugPrint(
            '🍳 [KITCHEN ITEM] Item $totalPrinted: $qty x $productName → ${matchingPrinter.name}',
          );

          try {
            // Get variants lengkap dari API response
            List<dynamic>? itemVariants;
            if (widget.isAddItemsMode &&
                updateResponse != null &&
                updateResponse['data'] != null) {
              final addedItems = updateResponse['data'] as List;
              // Find matching item dalam added items response
              try {
                final matchedApiItem = addedItems.firstWhere(
                  (apiItem) =>
                      apiItem['product_name']?.toString().toLowerCase() ==
                          productName.toLowerCase() &&
                      apiItem['qty'] == qty,
                );
                itemVariants = matchedApiItem['variants'];
                debugPrint(
                  '🍳 [KITCHEN VARIANTS] Found variants dari API: $itemVariants',
                );
              } catch (e) {
                debugPrint(
                  '🍳 [KITCHEN VARIANTS] No matching item found in API response',
                );
              }
            }

            // Format checker untuk item ini menggunakan CheckerFormatter dengan Mandarin
            debugPrint(
              '🍳 [KITCHEN FORMAT] Formatting item checker with Mandarin...',
            );
            final checkerReceipt =
                CheckerFormatter.formatItemCheckerWithMandarin(
                  orderNumber: widget.orderId, // Use actual order ID
                  tableNumber: _tableNumberController.text.isEmpty
                      ? 'N/A'
                      : _tableNumberController.text,
                  itemNumber: totalPrinted,
                  categoryName: categoryName,
                  productName: productName,
                  quantity: qty,
                  variants: itemVariants ?? item.variantNames,
                  notes: notes.isNotEmpty ? notes : null,
                  isAddedItems: true, // This is from edit_order_page, so it's adding items
                );

            debugPrint(
              '🍳 [KITCHEN FORMAT] Generated text length: ${checkerReceipt.length} chars',
            );
            debugPrint(
              '🍳 [KITCHEN FORMAT PREVIEW]:\n$checkerReceipt\n[END PREVIEW]',
            );

            // Convert to image (support Mandarin)
            debugPrint('📄 Converting kitchen item to image...');
            final imageData = await ImagePrinterService.convertCheckerToImage(
              checkerText: checkerReceipt,
              paperWidthMm: double.parse(matchingPrinter.paperWidth ?? '80'),
              dpiScale: 1.5,
            );

            if (imageData == null) {
              debugPrint('❌ Failed to convert to image, falling back to text');
              // Fallback ke text
              final data = _textToPrinterBytes(checkerReceipt);
              final success = await _sendToKitchenPrinter(
                matchingPrinter,
                data,
              );
              if (success) {
                debugPrint(
                  '✅ [KITCHEN SUCCESS] Item $totalPrinted printed (text fallback)',
                );
              }
              continue;
            }

            debugPrint(
              '✅ Kitchen item converted to image (${imageData.length} bytes)',
            );

            debugPrint(
              '🍳 [KITCHEN SEND] Sending image to printer: ${matchingPrinter.name} (${matchingPrinter.ip}:${matchingPrinter.port})',
            );
            final success = await NetworkPrinterService.sendImageToPrinter(
              printerIp: matchingPrinter.ip,
              printerPort: int.parse(matchingPrinter.port),
              imageData: imageData,
              cutPaper: true,
              copies: 1,
            );

            if (success) {
              debugPrint(
                '✅ [KITCHEN SUCCESS] Item $totalPrinted printed successfully',
              );
            } else {
              debugPrint(
                '❌ [KITCHEN FAILED] Failed to print item $totalPrinted to ${matchingPrinter.name}',
              );
            }
          } catch (e) {
            debugPrint('❌ [KITCHEN ITEM ERROR] Error printing item: $e');
            debugPrint(
              '❌ [KITCHEN ITEM ERROR] Stack trace: ${StackTrace.current}',
            );
          }
        } else {
          totalSkipped++;
          debugPrint(
            '⏭️ [KITCHEN SKIP] No matching printer for category: $categoryName',
          );
          debugPrint(
            '⏭️ [KITCHEN SKIP] Available categories: ${availablePrinters.map((p) => p.categoryName).toList()}',
          );
        }
      }

      debugPrint(
        '🎯 [KITCHEN END] Total printed: $totalPrinted items, Skipped: $totalSkipped items',
      );
    } catch (e) {
      debugPrint('❌ [KITCHEN ERROR] Error in kitchen printing: $e');
      debugPrint('❌ [KITCHEN ERROR] Stack trace: ${StackTrace.current}');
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

  /// Convert text ke bytes untuk thermal printer (ESC/POS commands)
  List<int> _textToPrinterBytes(String text) {
    const esc = 0x1B;
    const gs = 0x1D;

    final List<int> bytes = [];

    // Initialize printer
    bytes.addAll([esc, 0x40]); // ESC @ - Initialize printer

    // Remove image markers from text (thermal printers can't handle remote images easily)
    String cleanText = text;
    cleanText = cleanText.replaceAll(
      RegExp(r'\[IMAGE_START\].*?\[IMAGE_END\]', dotAll: true),
      '',
    );

    // Add text content
    bytes.addAll(cleanText.codeUnits);

    // Line feed
    bytes.add(0x0A); // LF
    bytes.add(0x0A); // LF
    bytes.add(0x0A); // LF

    // Cut paper (if supported)
    bytes.addAll([gs, 0x56, 0x00]); // GS V 0 - Full cut

    debugPrint(
      '🔡 [BYTES] ESC/POS byte conversion: ${text.length} chars → ${bytes.length} bytes',
    );

    return bytes;
  }

  Future<void> _processPayment() async {
    // Validasi form - untuk add items mode, nama customer dan no WA opsional
    if (!widget.isAddItemsMode) {
      // Full validation untuk edit mode
      if (_customerNameController.text.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nama customer harus diisi')),
        );
        return;
      }
      if (_customerPhoneController.text.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Nomor WA harus diisi')));
        return;
      }
    }
    // Table number validation for both modes
    if (_tableNumberController.text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Nomor meja harus diisi')));
      return;
    }
    // Only validate cart for non-PROCESSING orders
    if (_orderDishStatus != 'PROCESSING' && _cart.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Keranjang masih kosong')));
      return;
    }

    setState(() => _isProcessing = true);

    // Show loading dialog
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
                  const Text('Mengupdate pesanan...'),
                ],
              ),
            ),
          ),
        ),
      );
    }

    try {
      final repository = context.read<OrderRepository>();

      // Get new items before updating
      final newItems = _getNewItems();
      debugPrint('📋 [PROCESS] Detected ${newItems.length} new items');
      debugPrint('📋 [PROCESS] Current order status: $_orderDishStatus');

      Map<String, dynamic> updateResponse;

      if (widget.isAddItemsMode && newItems.isNotEmpty) {
        // Use the add items API for add items mode
        final addItemsData = newItems.map((item) {
          final itemData = <String, dynamic>{
            'product_id': item.productId,
            'qty': item.quantity,
          };

          // Add notes if not empty
          if (item.note.isNotEmpty) {
            itemData['notes'] = item.note;
          }

          // Add variant_id if the item has variants
          // For single variant, just use the option_id
          if (item.selectedVariants != null &&
              item.selectedVariants!.isNotEmpty) {
            // If multiple variants, just use the first one (or combine them)
            // For now, taking the first variant option_id
            final firstVariantId = item.selectedVariants!.values.first;
            itemData['variant_id'] = firstVariantId;
            debugPrint(
              '📦 Item ${item.productName} has variant_id: $firstVariantId',
            );
          }

          return itemData;
        }).toList();

        debugPrint('📤 Adding items using new batch API: $addItemsData');
        updateResponse = await repository.addItemsToOrder(
          widget.orderId,
          addItemsData,
        );

        // Store the added items response for printing later
        debugPrint(
          '📋 [ADD ITEMS RESPONSE] Items added: ${updateResponse['data']}',
        );
      } else {
        // Check if order is PROCESSING - only send order data, no order_details
        if (_orderDishStatus == 'PROCESSING') {
          // For PROCESSING orders, only send order information (transfer meja)
          final orderData = {
            'order': {
              'customer_name': _customerNameController.text,
              'customer_phone': _customerPhoneController.text,
              'table_number': _tableNumberController.text,
              'notes': _notesController.text,
            },
            // No order_details for PROCESSING status
          };

          debugPrint(
            '📤 Updating PROCESSING order (transfer meja) - only order data',
          );
          debugPrint('📋 Request payload: $orderData');
          updateResponse = await repository.updateOrder(
            widget.orderId,
            orderData,
          );
        } else {
          // Full order update (PENDING/RECEIVED)
          final orderData = {
            'order': {
              'customer_name': _customerNameController.text,
              'customer_phone': _customerPhoneController.text,
              'table_number': _tableNumberController.text,
              'notes': _notesController.text,
              'referral_code': _referralCodeController.text,
              'order_method': _orderMethod,
              'promo_code': _promoCodeController.text,
            },
            'order_details': _cart.values.map((item) {
              return {
                'product_id': item.productId,
                'quantity': item.quantity,
                'note': item.note,
              };
            }).toList(),
          };

          debugPrint('📤 Updating order using full API (PENDING/RECEIVED)');
          debugPrint('📋 Request payload: $orderData');
          updateResponse = await repository.updateOrder(
            widget.orderId,
            orderData,
          );
        }
      }

      // Get total_amount
      int updatedTotalAmount;

      if (widget.isAddItemsMode && newItems.isNotEmpty) {
        // Add items API: fetch refreshed order detail to get the new total
        final updatedOrder = await repository.getOrderDetail(widget.orderId);
        final updatedOrderDetail = OrderDetail.fromJson(updatedOrder['data']);
        updatedTotalAmount = updatedOrderDetail.totalAmount;
        debugPrint('💰 Total from refreshed order: $updatedTotalAmount');

        // IMPORTANT: Enrich newItems with category_name from full order detail
        debugPrint(
          '📋 [ENRICH] Enriching ${newItems.length} new items with category_name...',
        );
        final allItems = (updatedOrder['data']['items'] as List?) ?? [];

        debugPrint(
          '📋 [ENRICH] Total items in API response: ${allItems.length}',
        );

        // Track which items have been matched to handle duplicate products with different variants
        final matchedIndices = <int>{};

        for (var newItem in newItems) {
          debugPrint(
            '🔍 [ENRICH] Looking for: ${newItem.productName} (productId: ${newItem.productId}, qty: ${newItem.quantity}, note: "${newItem.note}")',
          );

          // Find matching item from API response
          // Match by: product_id + qty + notes (most reliable since they're unique per add request)
          int? matchingIndex;
          for (int i = 0; i < allItems.length; i++) {
            if (matchedIndices.contains(i)) continue; // Skip already matched

            final apiItem = allItems[i];
            final apiProductId = apiItem['product_id'];
            final apiQty = apiItem['qty'] ?? 1;
            final apiNotes = (apiItem['notes'] ?? '').toString().trim();
            final newItemNotes = newItem.note.trim();

            if (apiProductId == newItem.productId &&
                apiQty == newItem.quantity &&
                apiNotes == newItemNotes) {
              matchingIndex = i;
              debugPrint('✅ [ENRICH] Found match at index $i');
              break;
            }
          }

          if (matchingIndex != null) {
            matchedIndices.add(matchingIndex);
            final detailedItem = allItems[matchingIndex];
            newItem.categoryName =
                detailedItem['category_name'] ?? 'Uncategorized';

            // Enrich dengan variants dari API response
            if (detailedItem['variants'] != null &&
                detailedItem['variants'] is List) {
              final variants = (detailedItem['variants'] as List)
                  .map((v) => v is Map ? v : {})
                  .toList();
              // Store variants info - kita akan update CartItem untuk support ini
              // For now, convert to variantNames format
              final variantDisplays = variants
                  .map((v) => '${v['group_name']}: ${v['option_name']}')
                  .where((s) => s.isNotEmpty)
                  .toList();
              debugPrint('✅ [ENRICH] Variants found: $variantDisplays');
            }

            debugPrint(
              '✅ [ENRICH] ${newItem.productName} → category: ${newItem.categoryName}',
            );
          } else {
            debugPrint(
              '⚠️ [ENRICH] No matching item found for ${newItem.productName}',
            );
            newItem.categoryName = 'Uncategorized';
          }
        }
      } else {
        // Parse from updateOrder response
        final responseData = updateResponse['data'];

        if (responseData['order'] != null &&
            responseData['order']['amounts'] != null) {
          // v2 API (nested order)
          final orderAmounts = responseData['order']['amounts'];
          updatedTotalAmount =
              (orderAmounts['grand_total'] as num?)?.toInt() ?? 0;
          debugPrint('💰 Using v2 API grand_total: $updatedTotalAmount');
        } else if (responseData['amounts'] != null) {
          // Direct amounts structure
          updatedTotalAmount =
              (responseData['amounts']['grand_total'] as num?)?.toInt() ??
              (responseData['amounts']['total'] as num?)?.toInt() ??
              0;
          debugPrint('💰 Using direct amounts structure: $updatedTotalAmount');
        } else if (responseData['total_amount'] != null) {
          // Legacy fallback
          updatedTotalAmount =
              (responseData['total_amount'] as num?)?.toInt() ?? 0;
          debugPrint('💰 Using legacy total_amount: $updatedTotalAmount');
        } else {
          // Final fallback to calculated total
          updatedTotalAmount = _total.toInt();
          debugPrint('💰 Using calculated total fallback: $updatedTotalAmount');
        }
      }

      debugPrint('💰 Updated Total Amount: $updatedTotalAmount');

      // Print checker receipt for new items immediately after update
      // Only print if order status is PROCESSING (not PENDING)
      debugPrint(
        '📋 [PRINT CHECK] newItems.isNotEmpty: ${newItems.isNotEmpty}, status: $_orderDishStatus',
      );
      debugPrint(
        '📋 [PRINT CHECK] Status comparison: "$_orderDishStatus" == "PROCESSING" ? ${_orderDishStatus == 'PROCESSING'}',
      );
      if (newItems.isNotEmpty && _orderDishStatus == 'PROCESSING') {
        debugPrint(
          '🖨️ [AUTO PRINT] Order status is PROCESSING - Printing CHECKER receipt for ${newItems.length} new items...',
        );
        await _printCheckerReceiptForNewItems(newItems, updateResponse);
        debugPrint('✅ [AUTO PRINT] CHECKER receipt printed for new items');
      } else if (newItems.isNotEmpty && _orderDishStatus == 'PENDING') {
        debugPrint(
          '⏭️ [AUTO PRINT] Skipping CHECKER receipt print - order status is PENDING',
        );
        debugPrint(
          '📋 [AUTO PRINT] Items akan di-print saat order diproses (status diubah ke PROCESSING)',
        );
      } else {
        debugPrint(
          '📋 [PRINT CHECK] No printing - newItems empty or unexpected status',
        );
        debugPrint(
          '📋 [PRINT CHECK] newItems.isNotEmpty=${newItems.isNotEmpty}, condition passes=${newItems.isNotEmpty && _orderDishStatus == 'PROCESSING'}',
        );
      }

      if (!mounted) return;

      setState(() => _isProcessing = false);

      // Close loading dialog
      Navigator.of(context).pop();

      // For add items mode, just close and return without showing modal
      if (widget.isAddItemsMode) {
        if (!mounted) return;
        Navigator.pop(context, true);
        return;
      }

      // Prepare dialog content for non-add-items mode
      String dialogTitle;
      String statusMessage;
      const String questionMessage =
          'Apakah Anda ingin langsung melakukan pembayaran?';

      // Transfer meja (PROCESSING status)
      if (_orderDishStatus == 'PROCESSING') {
        dialogTitle = 'Transfer Meja Berhasil!';
        statusMessage =
            'Pesanan berhasil dipindahkan ke meja ${_tableNumberController.text}.';
      } else {
        dialogTitle = 'Pesanan Berhasil Diupdate!';
        if (newItems.isNotEmpty) {
          if (_orderDishStatus == 'PENDING') {
            statusMessage =
                'Pesanan berhasil diupdate dengan ${newItems.length} item baru.\n\nItem baru akan dicetak otomatis ke dapur saat pesanan diproses.';
          } else {
            statusMessage =
                'Pesanan berhasil diupdate dengan ${newItems.length} item baru.\n\nCHECKER receipt telah dicetak. Item baru akan dicetak otomatis ke dapur.';
          }
        } else {
          statusMessage = 'Pesanan berhasil diupdate.';
        }
      }

      final shouldPay = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Success Icon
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

                // Title
                Text(
                  dialogTitle,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),

                // Order Info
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
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.black54,
                            ),
                          ),
                          Text(
                            _tableNumberController.text,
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
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.black54,
                            ),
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
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.black54,
                            ),
                          ),
                          Text(
                            NumberFormat.currency(
                              locale: 'id_ID',
                              symbol: 'Rp ',
                              decimalDigits: 0,
                            ).format(updatedTotalAmount),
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

                // Status Message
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
                      Expanded(
                        child: Text(
                          statusMessage,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Question
                const Text(
                  questionMessage,
                  style: TextStyle(fontSize: 15, color: Colors.black87),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),

                // Action Buttons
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

      if (!mounted) return;

      if (shouldPay == true) {
        // Show payment dialog with updated total amount
        await _showPaymentDialog(updatedTotalAmount);
      } else {
        // Just close and return
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        // Close loading dialog if still open
        Navigator.of(context, rootNavigator: true).pop();

        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengupdate pesanan: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showPaymentDialog(int totalAmount) async {
    String? selectedMethod = 'Tunai';
    final amountController = TextEditingController(
      text: totalAmount.toString(),
    );

    final result = await showDialog<Map<String, dynamic>?>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500, maxHeight: 700),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.blue.shade600, Colors.blue.shade400],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.payment,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    const Expanded(
                      child: Text(
                        'Pilih Metode Pembayaran',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(dialogContext, null),
                      icon: const Icon(Icons.close, color: Colors.white),
                      tooltip: 'Tutup',
                    ),
                  ],
                ),
              ),

              // Content
              Flexible(
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Total Amount Display
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.green.shade50,
                                  Colors.green.shade100,
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.green.shade200,
                                width: 2,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.receipt_long,
                                      color: Colors.green.shade700,
                                      size: 24,
                                    ),
                                    const SizedBox(width: 12),
                                    const Text(
                                      'Total Pembayaran',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  NumberFormat.currency(
                                    locale: 'id_ID',
                                    symbol: 'Rp ',
                                    decimalDigits: 0,
                                  ).format(totalAmount),
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Payment Methods Section
                          Row(
                            children: [
                              Icon(
                                Icons.credit_card,
                                color: Colors.blue.shade700,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Pilih Metode',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Payment Method Grid
                          _buildPaymentMethodButton(
                            context: context,
                            method: 'Tunai',
                            icon: Icons.money,
                            color: Colors.green,
                            isSelected: selectedMethod == 'Tunai',
                            onTap: () {
                              setState(() {
                                selectedMethod = 'Tunai';
                                if (amountController.text.isEmpty) {
                                  amountController.text = totalAmount
                                      .toString();
                                }
                              });
                            },
                          ),
                          const SizedBox(height: 12),

                          Row(
                            children: [
                              Expanded(
                                child: _buildPaymentMethodButton(
                                  context: context,
                                  method: 'Debit',
                                  icon: Icons.credit_card,
                                  color: Colors.blue,
                                  isSelected: selectedMethod == 'Debit',
                                  onTap: () {
                                    setState(() {
                                      selectedMethod = 'Debit';
                                      amountController.text = totalAmount
                                          .toString();
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildPaymentMethodButton(
                                  context: context,
                                  method: 'Credit',
                                  icon: Icons.credit_score,
                                  color: Colors.orange,
                                  isSelected: selectedMethod == 'Credit',
                                  onTap: () {
                                    setState(() {
                                      selectedMethod = 'Credit';
                                      amountController.text = totalAmount
                                          .toString();
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          Row(
                            children: [
                              Expanded(
                                child: _buildPaymentMethodButton(
                                  context: context,
                                  method: 'QRIS Sibayar',
                                  icon: Icons.qr_code_scanner,
                                  color: Colors.purple,
                                  isSelected: selectedMethod == 'QrisSibayar',
                                  onTap: () {
                                    setState(() {
                                      selectedMethod = 'QrisSibayar';
                                      amountController.text = totalAmount
                                          .toString();
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildPaymentMethodButton(
                                  context: context,
                                  method: 'QRIS BCA',
                                  icon: Icons.qr_code_2,
                                  color: Colors.indigo,
                                  isSelected: selectedMethod == 'QrisBCA',
                                  onTap: () {
                                    setState(() {
                                      selectedMethod = 'QrisBCA';
                                      amountController.text = totalAmount
                                          .toString();
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          Row(
                            children: [
                              Expanded(
                                child: _buildPaymentMethodButton(
                                  context: context,
                                  method: 'Gopay',
                                  icon: Icons.account_balance_wallet,
                                  color: Colors.teal,
                                  isSelected: selectedMethod == 'Gopay',
                                  onTap: () {
                                    setState(() {
                                      selectedMethod = 'Gopay';
                                      amountController.text = totalAmount
                                          .toString();
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildPaymentMethodButton(
                                  context: context,
                                  method: 'OVO',
                                  icon: Icons.wallet,
                                  color: Colors.deepPurple,
                                  isSelected: selectedMethod == 'Ovo',
                                  onTap: () {
                                    setState(() {
                                      selectedMethod = 'Ovo';
                                      amountController.text = totalAmount
                                          .toString();
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          Row(
                            children: [
                              Expanded(
                                child: _buildPaymentMethodButton(
                                  context: context,
                                  method: 'ShopeePay',
                                  icon: Icons.shopping_bag,
                                  color: Colors.deepOrange,
                                  isSelected: selectedMethod == 'ShopeePay',
                                  onTap: () {
                                    setState(() {
                                      selectedMethod = 'ShopeePay';
                                      amountController.text = totalAmount
                                          .toString();
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildPaymentMethodButton(
                                  context: context,
                                  method: 'Transfer',
                                  icon: Icons.account_balance,
                                  color: Colors.blueGrey,
                                  isSelected: selectedMethod == 'Transfer',
                                  onTap: () {
                                    setState(() {
                                      selectedMethod = 'Transfer';
                                      amountController.text = totalAmount
                                          .toString();
                                    });
                                  },
                                ),
                              ),
                            ],
                          ),

                          // Cash Input Section
                          if (selectedMethod == 'Tunai') ...[
                            const SizedBox(height: 24),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.blue.shade200),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.attach_money,
                                        color: Colors.blue.shade700,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Jumlah Uang Diterima',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blue.shade700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: amountController,
                                    decoration: InputDecoration(
                                      labelText: 'Jumlah Uang',
                                      prefixText: 'Rp ',
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      filled: true,
                                      fillColor: Colors.white,
                                      helperText:
                                          'Masukkan jumlah uang yang diterima',
                                    ),
                                    keyboardType: TextInputType.number,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (amountController.text.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Builder(
                                      builder: (context) {
                                        final amount =
                                            int.tryParse(
                                              amountController.text,
                                            ) ??
                                            0;
                                        final change = amount - totalAmount;
                                        return Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: change >= 0
                                                ? Colors.green.shade50
                                                : Colors.red.shade50,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: change >= 0
                                                  ? Colors.green.shade300
                                                  : Colors.red.shade300,
                                              width: 2,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                change >= 0
                                                    ? Icons.check_circle
                                                    : Icons.warning,
                                                color: change >= 0
                                                    ? Colors.green.shade700
                                                    : Colors.red.shade700,
                                                size: 24,
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      change >= 0
                                                          ? 'Kembalian'
                                                          : 'Uang Kurang',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: change >= 0
                                                            ? Colors
                                                                  .green
                                                                  .shade700
                                                            : Colors
                                                                  .red
                                                                  .shade700,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                    Text(
                                                      NumberFormat.currency(
                                                        locale: 'id_ID',
                                                        symbol: 'Rp ',
                                                        decimalDigits: 0,
                                                      ).format(change.abs()),
                                                      style: TextStyle(
                                                        fontSize: 18,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: change >= 0
                                                            ? Colors
                                                                  .green
                                                                  .shade700
                                                            : Colors
                                                                  .red
                                                                  .shade700,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),

              // Footer Actions
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  border: Border(top: BorderSide(color: Colors.grey.shade300)),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(dialogContext, null),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          side: BorderSide(
                            color: Colors.grey.shade400,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Batal',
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
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () {
                          final amount = int.tryParse(amountController.text);
                          if (amount == null || amount <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Jumlah uang tidak valid'),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }
                          if (selectedMethod == 'Tunai' &&
                              amount < totalAmount) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Jumlah uang kurang dari total'),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }
                          Navigator.pop(dialogContext, {
                            'method': selectedMethod,
                            'amount': amount,
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green.shade600,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.check_circle, size: 22),
                            SizedBox(width: 8),
                            Text(
                              'Konfirmasi Pembayaran',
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
              ),
            ],
          ),
        ),
      ),
    );

    if (result != null) {
      await _initiatePayment(result['method'], result['amount']);
    } else {
      // User cancelled payment, just close the edit page
      if (!mounted) return;
      Navigator.pop(context, true);
    }
  }

  Future<void> _initiatePayment(String method, int amount) async {
    if (!mounted) return;
    final repository = context.read<OrderRepository>();

    try {
      // Initiate payment (backend already supports QrisSibayar and QrisBCA)
      await repository.initiatePayment(widget.orderId, method, amount);

      if (!mounted) return;

      // Show success message with change amount if cash payment
      if (method == 'Tunai') {
        // Calculate change amount for cash payments since API doesn't return it
        int changeAmount = 0;
        try {
          final preview = await repository.previewPayment(widget.orderId, null);
          if (!mounted) return;
          final actualTotal =
              (preview['grand_total'] as num?)?.toInt() ?? amount;
          changeAmount = amount - actualTotal;
        } catch (e) {
          debugPrint('❌ Failed to get preview for change calculation: $e');
          changeAmount = 0;
        }

        if (changeAmount > 0) {
          final currencyFormat = NumberFormat.currency(
            locale: 'id_ID',
            symbol: 'Rp ',
            decimalDigits: 0,
          );
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Pembayaran berhasil! Kembalian: ${currencyFormat.format(changeAmount)}',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 4),
            ),
          );
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pembayaran berhasil!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pembayaran berhasil!'),
            backgroundColor: Colors.green,
          ),
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memproses pembayaran: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp',
      decimalDigits: 0,
    );

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            widget.isAddItemsMode ? 'Tambah Pesanan' : 'Edit Pesanan',
          ),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            widget.isAddItemsMode ? 'Tambah Pesanan' : 'Edit Pesanan',
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text(_errorMessage!),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  setState(() {
                    _isLoading = true;
                    _errorMessage = null;
                  });
                  _loadOrderDetail();
                },
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Consumer<LanguageProvider>(
          builder: (context, languageProvider, _) {
            final locale = languageProvider.currentLanguage;
            return Text(
              widget.isAddItemsMode
                  ? AppLocalizations.get('add_items_title', locale)
                  : _orderDishStatus == 'PROCESSING'
                  ? AppLocalizations.get('transfer_table_title', locale)
                  : AppLocalizations.get('edit_order_title', locale),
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
        ],
      ),
      body: Row(
        children: [
          // Left Column - Products
          Expanded(flex: 2, child: _buildProductsSection(currencyFormat)),
          // Middle Column - Order Items
          Expanded(flex: 2, child: _buildOrderItemsSection(currencyFormat)),
          // Right Column - Payment
          Expanded(
            flex: 2,
            child: Container(
              decoration: BoxDecoration(
                border: Border(left: BorderSide(color: Colors.grey[300]!)),
              ),
              child: _buildPaymentSection(currencyFormat),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductsSection(NumberFormat currencyFormat) {
    // Disable product section if order is being processed AND not in add items mode
    final isProcessingOrder =
        _orderDishStatus == 'PROCESSING' && !widget.isAddItemsMode;

    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;

        return Container(
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: Colors.grey[300]!)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          AppLocalizations.get('products', locale),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (isProcessingOrder) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orange[100],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.orange[300]!),
                            ),
                            child: Text(
                              'DIPROSES - Tidak dapat menambah produk',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.orange[700],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _searchController,
                      enabled: !isProcessingOrder,
                      decoration: InputDecoration(
                        hintText: isProcessingOrder
                            ? AppLocalizations.get(
                                'cannot_add_products',
                                locale,
                              )
                            : AppLocalizations.get('search_products', locale),
                        prefixIcon: Icon(
                          Icons.search,
                          color: isProcessingOrder ? Colors.grey : null,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        filled: isProcessingOrder,
                        fillColor: isProcessingOrder ? Colors.grey[100] : null,
                      ),
                      onChanged: isProcessingOrder
                          ? null
                          : (value) {
                              context.read<ProductBloc>().add(
                                LoadProducts(
                                  search: value.isEmpty ? null : value,
                                ),
                              );
                            },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: isProcessingOrder
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 64,
                              color: Colors.orange[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Pesanan Sedang Diproses',
                              style: TextStyle(
                                color: Colors.orange[700],
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tidak dapat menambah produk\nsaat pesanan sedang diproses',
                              style: TextStyle(color: Colors.grey[600]),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : BlocBuilder<ProductBloc, ProductState>(
                        builder: (context, state) {
                          if (state is ProductLoading) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          } else if (state is ProductLoaded) {
                            if (state.products.isEmpty) {
                              return Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.inventory_2_outlined,
                                      size: 64,
                                      color: Colors.grey[400],
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'Tidak ada produk',
                                      style: TextStyle(color: Colors.grey[600]),
                                    ),
                                  ],
                                ),
                              );
                            }

                            // Pre-cache all product image URLs
                            _cacheProductImages(state.products);

                            // Group products by category
                            final Map<String, List<Product>>
                            productsByCategory = {};
                            for (var product in state.products) {
                              if (!productsByCategory.containsKey(
                                product.categoryName,
                              )) {
                                productsByCategory[product.categoryName] = [];
                              }
                              productsByCategory[product.categoryName]!.add(
                                product,
                              );
                            }

                            // Sort categories alphabetically
                            final sortedCategories =
                                productsByCategory.keys.toList()..sort();

                            // Show category grid
                            return GridView.builder(
                              padding: const EdgeInsets.all(12),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 3,
                                    childAspectRatio: 1.0,
                                    crossAxisSpacing: 8,
                                    mainAxisSpacing: 8,
                                  ),
                              itemCount: sortedCategories.length,
                              itemBuilder: (context, index) {
                                final categoryName = sortedCategories[index];
                                final products =
                                    productsByCategory[categoryName]!;

                                return InkWell(
                                  onTap: isProcessingOrder
                                      ? null
                                      : () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  CategoryProductsEditPage(
                                                    categoryName: categoryName,
                                                    products: products,
                                                    currencyFormat:
                                                        currencyFormat,
                                                    onAddToCart: _addToCart,
                                                    onRemoveFromCart:
                                                        _removeFromCart,
                                                  ),
                                            ),
                                          );
                                        },
                                  child: Card(
                                    elevation: 1,
                                    color: Colors.grey[50],
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(
                                        color: Colors.grey[200]!,
                                        width: 1,
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(8),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(6),
                                            decoration: BoxDecoration(
                                              color: Colors.blue[50],
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Icon(
                                              Icons.restaurant_menu,
                                              size: 24,
                                              color: Colors.blue[700],
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Flexible(
                                            child: Text(
                                              categoryName,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                              ),
                                              textAlign: TextAlign.center,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${products.length} produk',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.grey[600],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          }
                          return const SizedBox();
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOrderItemsSection(NumberFormat currencyFormat) {
    final isProcessingOrder =
        _orderDishStatus == 'PROCESSING' && !widget.isAddItemsMode;

    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;

        return Container(
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: Colors.grey[300]!)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Text(
                      AppLocalizations.get('order_list', locale),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (isProcessingOrder) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.orange[100],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.orange[300]!),
                        ),
                        child: Text(
                          'DIPROSES - Qty tidak dapat diubah',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange[700],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: _cart.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.shopping_cart_outlined,
                              size: 64,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              AppLocalizations.get('no_orders', locale),
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _cart.length,
                        itemBuilder: (context, index) {
                          final cartItem = _cart.values.elementAt(index);
                          return _buildOrderItemCard(cartItem, currencyFormat);
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOrderItemCard(CartItem cartItem, NumberFormat currencyFormat) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;

        return _buildOrderItemCardContent(cartItem, currencyFormat, locale);
      },
    );
  }

  Widget _buildOrderItemCardContent(
    CartItem cartItem,
    NumberFormat currencyFormat,
    String locale,
  ) {
    debugPrint('🔍 Building card for: ${cartItem.productName}');
    debugPrint('   - Variants: ${cartItem.selectedVariants}');
    debugPrint('   - Variant names: ${cartItem.variantNames}');
    debugPrint('   - Display text: ${cartItem.getVariantDisplayText()}');

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row with image and item details
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: cartItem.imageUrl.isNotEmpty
                          ? Image.network(
                              cartItem.imageUrl,
                              width: 50,
                              height: 50,
                              fit: BoxFit.cover,
                              loadingBuilder:
                                  (context, child, loadingProgress) {
                                    if (loadingProgress == null) return child;
                                    return Container(
                                      width: 50,
                                      height: 50,
                                      color: Colors.grey[200],
                                      child: const Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    );
                                  },
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  width: 50,
                                  height: 50,
                                  color: Colors.grey[200],
                                  child: const Icon(
                                    Icons.broken_image,
                                    color: Colors.grey,
                                    size: 20,
                                  ),
                                );
                              },
                            )
                          : Container(
                              width: 50,
                              height: 50,
                              color: Colors.grey[200],
                              child: const Icon(
                                Icons.image,
                                color: Colors.grey,
                                size: 20,
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  cartItem.productName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (widget.isAddItemsMode) ...[
                                const SizedBox(width: 4),
                                () {
                                  final key = _getCartItemKey(cartItem);
                                  final originalQty =
                                      _originalItemQuantities[key] ?? 0;
                                  final currentQty = cartItem.quantity;
                                  final addedQty = currentQty - originalQty;

                                  if (originalQty > 0 && addedQty > 0) {
                                    // Item with both original and added quantities
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.orange[100],
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.orange[300]!,
                                        ),
                                      ),
                                      child: Text(
                                        '$originalQty+$addedQty',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.orange[700],
                                        ),
                                      ),
                                    );
                                  } else if (originalQty == 0) {
                                    // New item
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.green[100],
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.green[300]!,
                                        ),
                                      ),
                                      child: Text(
                                        'BARU',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green[700],
                                        ),
                                      ),
                                    );
                                  } else {
                                    // Original item only
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.blue[100],
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: Colors.blue[300]!,
                                        ),
                                      ),
                                      child: Text(
                                        'ASLI',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blue[700],
                                        ),
                                      ),
                                    );
                                  }
                                }(),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            currencyFormat.format(cartItem.unitPrice),
                            style: const TextStyle(
                              color: Colors.blue,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                // Display variant info below the row if available
                if (cartItem.variantNames != null &&
                    cartItem.variantNames!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(
                      left: 62,
                    ), // Align with product name (after image)
                    child: Text(
                      cartItem.getVariantDisplayText(),
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[600],
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                // Bottom row with quantity controls and delete button
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey[300]!),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed:
                                (_orderDishStatus == 'PROCESSING' &&
                                    !widget.isAddItemsMode)
                                ? null
                                : () {
                                    final key = _getCartItemKey(cartItem);
                                    final originalQty =
                                        _originalItemQuantities[key] ?? 0;
                                    final currentQty = cartItem.quantity;

                                    // In add items mode, don't allow reducing below original quantity
                                    if (widget.isAddItemsMode &&
                                        currentQty <= originalQty) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Tidak dapat mengurangi qty item yang sudah ada. Gunakan tombol hapus untuk menghapus seluruh item.',
                                              ),
                                              backgroundColor: Colors.orange,
                                              duration: Duration(seconds: 3),
                                            ),
                                          );
                                      return;
                                    }

                                    _removeFromCart(cartItem.productId);
                                  },
                            icon: Icon(
                              Icons.remove,
                              size: 16,
                              color: () {
                                if (_orderDishStatus == 'PROCESSING' &&
                                    !widget.isAddItemsMode) {
                                  return Colors.grey[400];
                                }
                                final key = _getCartItemKey(cartItem);
                                final originalQty =
                                    _originalItemQuantities[key] ?? 0;
                                final currentQty = cartItem.quantity;

                                // In add items mode, show disabled color if at minimum
                                if (widget.isAddItemsMode &&
                                    currentQty <= originalQty) {
                                  return Colors.grey[400];
                                }
                                return Colors.black;
                              }(),
                            ),
                            padding: const EdgeInsets.all(4),
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor: () {
                                if (_orderDishStatus == 'PROCESSING' &&
                                    !widget.isAddItemsMode) {
                                  return Colors.grey[200];
                                }
                                final key = _getCartItemKey(cartItem);
                                final originalQty =
                                    _originalItemQuantities[key] ?? 0;
                                final currentQty = cartItem.quantity;

                                // In add items mode, show different background if at minimum
                                if (widget.isAddItemsMode &&
                                    currentQty <= originalQty) {
                                  return Colors.grey[200];
                                }
                                return Colors.grey[100];
                              }(),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              '${cartItem.quantity}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed:
                                (_orderDishStatus == 'PROCESSING' &&
                                    !widget.isAddItemsMode)
                                ? null
                                : () {
                                    setState(() {
                                      cartItem.quantity++;
                                    });
                                  },
                            icon: const Icon(Icons.add, size: 16),
                            padding: const EdgeInsets.all(4),
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor:
                                  (_orderDishStatus == 'PROCESSING' &&
                                      !widget.isAddItemsMode)
                                  ? Colors.grey[300]
                                  : Colors.blue,
                              foregroundColor:
                                  (_orderDishStatus == 'PROCESSING' &&
                                      !widget.isAddItemsMode)
                                  ? Colors.grey[500]
                                  : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Add delete button for original items in add items mode
                    if (widget.isAddItemsMode) ...[
                      const SizedBox(width: 8),
                      () {
                        final key = _getCartItemKey(cartItem);
                        final originalQty = _originalItemQuantities[key] ?? 0;

                        // Show delete button only for original items
                        if (originalQty > 0) {
                          return IconButton(
                            onPressed: () {
                              // Show confirmation dialog
                              showDialog(
                                context: context,
                                builder: (dialogContext) => AlertDialog(
                                  title: const Text('Hapus Item'),
                                  content: Text(
                                    'Apakah Anda yakin ingin menghapus "${cartItem.productName}" dari pesanan?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext),
                                      child: const Text('Batal'),
                                    ),
                                    ElevatedButton(
                                      onPressed: () {
                                        setState(() {
                                          final key = _getCartItemKey(cartItem);
                                          _cart.remove(key);
                                        });
                                        Navigator.pop(dialogContext);
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              '${cartItem.productName} dihapus dari pesanan',
                                            ),
                                            backgroundColor: Colors.green,
                                          ),
                                        );
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red,
                                        foregroundColor: Colors.white,
                                      ),
                                      child: const Text('Hapus'),
                                    ),
                                  ],
                                ),
                              );
                            },
                            icon: const Icon(Icons.delete, size: 16),
                            padding: const EdgeInsets.all(4),
                            constraints: const BoxConstraints(
                              minWidth: 32,
                              minHeight: 32,
                            ),
                            style: IconButton.styleFrom(
                              backgroundColor: Colors.red[100],
                              foregroundColor: Colors.red[700],
                            ),
                            tooltip: 'Hapus item dari pesanan',
                          );
                        }
                        return const SizedBox.shrink();
                      }(),
                    ],
                  ],
                ),
              ],
            ),
            if (cartItem.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    Text(
                      AppLocalizations.get('note_label', locale),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        cartItem.note,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed:
                  (_orderDishStatus == 'PROCESSING' && !widget.isAddItemsMode)
                  ? null
                  : () => _showNoteDialog(cartItem),
              icon: Icon(
                Icons.edit,
                size: 14,
                color:
                    (_orderDishStatus == 'PROCESSING' && !widget.isAddItemsMode)
                    ? Colors.grey
                    : null,
              ),
              label: Text(
                cartItem.note.isEmpty
                    ? AppLocalizations.get('add_note', locale)
                    : AppLocalizations.get('edit_note', locale),
                style: TextStyle(
                  fontSize: 12,
                  color:
                      (_orderDishStatus == 'PROCESSING' &&
                          !widget.isAddItemsMode)
                      ? Colors.grey
                      : null,
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor:
                    (_orderDishStatus == 'PROCESSING' && !widget.isAddItemsMode)
                    ? Colors.grey
                    : Colors.blue,
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentSection(NumberFormat currencyFormat) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        final locale = languageProvider.currentLanguage;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.get('order_details', locale),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _customerNameController,
                            enabled: !widget.isAddItemsMode,
                            decoration: InputDecoration(
                              labelText: widget.isAddItemsMode
                                  ? AppLocalizations.get(
                                      'customer_name',
                                      locale,
                                    )
                                  : '${AppLocalizations.get('customer_name', locale)} *',
                              border: const OutlineInputBorder(),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              filled: widget.isAddItemsMode,
                              fillColor: widget.isAddItemsMode
                                  ? Colors.grey[100]
                                  : null,
                              hintText: widget.isAddItemsMode
                                  ? AppLocalizations.get(
                                      'cannot_add_products',
                                      locale,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _customerPhoneController,
                            enabled: !widget.isAddItemsMode,
                            decoration: InputDecoration(
                              labelText: widget.isAddItemsMode
                                  ? AppLocalizations.get(
                                      'customer_phone',
                                      locale,
                                    )
                                  : '${AppLocalizations.get('customer_phone', locale)} *',
                              border: const OutlineInputBorder(),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              filled: widget.isAddItemsMode,
                              fillColor: widget.isAddItemsMode
                                  ? Colors.grey[100]
                                  : null,
                              hintText: widget.isAddItemsMode
                                  ? AppLocalizations.get(
                                      'cannot_add_products',
                                      locale,
                                    )
                                  : null,
                            ),
                            keyboardType: TextInputType.phone,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _tableNumberController,
                            enabled: !widget.isAddItemsMode,
                            decoration: InputDecoration(
                              labelText:
                                  '${AppLocalizations.get('table_number', locale)} *',
                              border: const OutlineInputBorder(),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              filled: widget.isAddItemsMode,
                              fillColor: widget.isAddItemsMode
                                  ? Colors.grey[100]
                                  : null,
                              hintText: widget.isAddItemsMode
                                  ? AppLocalizations.get(
                                      'cannot_add_products',
                                      locale,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _notesController,
                            enabled: !widget.isAddItemsMode,
                            decoration: InputDecoration(
                              labelText: AppLocalizations.get('notes', locale),
                              border: const OutlineInputBorder(),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              filled: widget.isAddItemsMode,
                              fillColor: widget.isAddItemsMode
                                  ? Colors.grey[100]
                                  : null,
                              hintText: widget.isAddItemsMode
                                  ? AppLocalizations.get(
                                      'cannot_add_products',
                                      locale,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _promoCodeController,
                      enabled: !widget.isAddItemsMode,
                      decoration: InputDecoration(
                        labelText: AppLocalizations.get('promo_code', locale),
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        filled: widget.isAddItemsMode,
                        fillColor: widget.isAddItemsMode
                            ? Colors.grey[100]
                            : null,
                        hintText: widget.isAddItemsMode
                            ? AppLocalizations.get(
                                'cannot_add_products',
                                locale,
                              )
                            : null,
                        suffixIcon: widget.isAddItemsMode
                            ? null
                            : TextButton(
                                onPressed: _validatePromoCode,
                                child: Text(
                                  AppLocalizations.get('apply', locale),
                                ),
                              ),
                      ),
                      onChanged: widget.isAddItemsMode
                          ? null
                          : (_) {
                              if (_appliedPromo != null) {
                                setState(() {
                                  _appliedPromo = null;
                                });
                              }
                            },
                    ),
                    if (_appliedPromo != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _appliedPromo!.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      _appliedPromo!.description,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[700],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (!widget.isAddItemsMode)
                                IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () {
                                    setState(() {
                                      _appliedPromo = null;
                                      _promoCodeController.clear();
                                    });
                                  },
                                  style: IconButton.styleFrom(
                                    backgroundColor: Colors.red.withValues(
                                      alpha: 0.1,
                                    ),
                                    foregroundColor: Colors.red,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _referralCodeController,
                      enabled:
                          !widget.isAddItemsMode &&
                          !(_orderDishStatus == 'PROCESSING' &&
                              !widget.isAddItemsMode),
                      decoration: InputDecoration(
                        labelText: AppLocalizations.get(
                          'referral_code',
                          locale,
                        ),
                        hintText: widget.isAddItemsMode
                            ? AppLocalizations.get(
                                'cannot_add_products',
                                locale,
                              )
                            : (_orderDishStatus == 'PROCESSING' &&
                                  !widget.isAddItemsMode)
                            ? AppLocalizations.get('processing', locale)
                            : AppLocalizations.get('enter_promo', locale),
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        filled:
                            widget.isAddItemsMode ||
                            (_orderDishStatus == 'PROCESSING' &&
                                !widget.isAddItemsMode),
                        fillColor:
                            (widget.isAddItemsMode ||
                                (_orderDishStatus == 'PROCESSING' &&
                                    !widget.isAddItemsMode))
                            ? Colors.grey[100]
                            : null,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          AppLocalizations.get('order_method', locale),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        if (_orderDishStatus == 'PROCESSING' &&
                            !widget.isAddItemsMode) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              AppLocalizations.get(
                                'order_method_locked',
                                locale,
                              ),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey[600],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed:
                                (_orderDishStatus == 'PROCESSING' &&
                                    !widget.isAddItemsMode)
                                ? null
                                : () =>
                                      setState(() => _orderMethod = 'DINE_IN'),
                            icon: const Icon(Icons.restaurant),
                            label: Text(
                              AppLocalizations.get('dine_in', locale),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  (_orderDishStatus == 'PROCESSING' &&
                                      !widget.isAddItemsMode)
                                  ? Colors.grey[300]
                                  : _orderMethod == 'DINE_IN'
                                  ? Colors.blue
                                  : Colors.grey[300],
                              foregroundColor:
                                  (_orderDishStatus == 'PROCESSING' &&
                                      !widget.isAddItemsMode)
                                  ? Colors.grey[500]
                                  : _orderMethod == 'DINE_IN'
                                  ? Colors.white
                                  : Colors.black,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed:
                                (_orderDishStatus == 'PROCESSING' &&
                                    !widget.isAddItemsMode)
                                ? null
                                : () => setState(
                                    () => _orderMethod = 'TAKE_AWAY',
                                  ),
                            icon: const Icon(Icons.shopping_bag),
                            label: Text(
                              AppLocalizations.get('take_away', locale),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  (_orderDishStatus == 'PROCESSING' &&
                                      !widget.isAddItemsMode)
                                  ? Colors.grey[300]
                                  : _orderMethod == 'TAKE_AWAY'
                                  ? Colors.blue
                                  : Colors.grey[300],
                              foregroundColor:
                                  (_orderDishStatus == 'PROCESSING' &&
                                      !widget.isAddItemsMode)
                                  ? Colors.grey[500]
                                  : _orderMethod == 'TAKE_AWAY'
                                  ? Colors.white
                                  : Colors.black,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    BlocBuilder<TaxBloc, TaxState>(
                      builder: (context, taxState) {
                        if (taxState is TaxLoaded &&
                            taxState.taxRules.isNotEmpty) {
                          // Update active taxes from loaded taxes
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              final newTaxes = taxState.taxRules
                                  .map(
                                    (tax) => {
                                      'name': tax.name,
                                      'percentage': tax.rate,
                                    },
                                  )
                                  .toList();

                              if (_activeTaxes.length != newTaxes.length ||
                                  !_activeTaxes.every(
                                    (t) => newTaxes.any(
                                      (nt) =>
                                          nt['name'] == t['name'] &&
                                          nt['percentage'] == t['percentage'],
                                    ),
                                  )) {
                                setState(() {
                                  _activeTaxes = newTaxes;
                                });
                              }
                            }
                          });
                        }

                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    AppLocalizations.get('subtotal', locale),
                                  ),
                                  Text(currencyFormat.format(_subtotal)),
                                ],
                              ),
                              if (_discountAmount > 0) ...[
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Diskon (${_appliedPromo!.name})'),
                                    Text(
                                      '- ${currencyFormat.format(_discountAmount)}',
                                      style: const TextStyle(color: Colors.red),
                                    ),
                                  ],
                                ),
                              ],
                              ..._applicableTaxes.map((tax) {
                                final taxAmount =
                                    _subtotalAfterDiscount *
                                    (tax['percentage'] / 100);
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${tax['name']} (${tax['percentage']}%)',
                                      ),
                                      Text(currencyFormat.format(taxAmount)),
                                    ],
                                  ),
                                );
                              }),
                              const Divider(),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    AppLocalizations.get('total', locale),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    currencyFormat.format(_total),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _isProcessing
                                ? null
                                : () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            child: Text(
                              AppLocalizations.get(
                                'cancel',
                                locale,
                              ).toUpperCase(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: _isProcessing ? null : _processPayment,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                            child: _isProcessing
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    widget.isAddItemsMode
                                        ? AppLocalizations.get(
                                            'add_items_title',
                                            locale,
                                          ).toUpperCase()
                                        : _orderDishStatus == 'PROCESSING'
                                        ? AppLocalizations.get(
                                            'transfer_table_title',
                                            locale,
                                          ).toUpperCase()
                                        : AppLocalizations.get(
                                            'save',
                                            locale,
                                          ).toUpperCase(),
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// Category Products Page for Edit Order
class CategoryProductsEditPage extends StatefulWidget {
  final String categoryName;
  final List<Product> products;
  final NumberFormat currencyFormat;
  final Function(Product, {Map<String, String>? selectedVariants}) onAddToCart;
  final Function(String) onRemoveFromCart;

  const CategoryProductsEditPage({
    super.key,
    required this.categoryName,
    required this.products,
    required this.currencyFormat,
    required this.onAddToCart,
    required this.onRemoveFromCart,
  });

  @override
  State<CategoryProductsEditPage> createState() =>
      _CategoryProductsEditPageState();
}

class _CategoryProductsEditPageState extends State<CategoryProductsEditPage>
    with SingleTickerProviderStateMixin {
  final Map<String, int> _localCart = {};
  TabController? _tabController;
  List<String> subCategoryNames = [];
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _initializeSubCategories();
  }

  void _initializeSubCategories() {
    // Extract subcategories from product categoryName
    // Format bisa jadi: "Sate - Daging", "Sate - Seafood", atau "Sate" (tanpa sub)
    final subCategories = <String>{};

    for (var product in widget.products) {
      final parts = product.categoryName.split(' - ');
      if (parts.length > 1) {
        // Ada sub-kategori (format: "Parent - Sub")
        subCategories.add(parts[1].trim());
      }
    }

    setState(() {
      subCategoryNames = subCategories.toList()..sort();

      // Only create tabs if there are subcategories
      if (subCategoryNames.isNotEmpty) {
        _tabController = TabController(
          length: 1 + subCategoryNames.length, // 1 for "Semua" + subcategories
          vsync: this,
        );
        _tabController!.addListener(() {
          if (_tabController!.indexIsChanging) {
            setState(() {
              _selectedTabIndex = _tabController!.index;
            });
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  void _showImagePreview(BuildContext context, String imageUrl) {
    final RenderBox renderBox = context.findRenderObject() as RenderBox;
    final position = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;

    // Calculate position: center horizontally, above the item vertically
    final screenSize = MediaQuery.of(context).size;
    final dialogWidth = 300.0;
    final dialogHeight = 350.0;

    final leftPos = (position.dx + size.width / 2) - (dialogWidth / 2);
    final topPos = (position.dy - dialogHeight - 10).clamp(
      0.0,
      screenSize.height - dialogHeight,
    );

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.3),
      builder: (BuildContext context) {
        return Stack(
          fit: StackFit.expand,
          children: [
            // Barrier to close on tap
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: const SizedBox.expand(),
            ),
            // Positioned preview dialog
            Positioned(
              top: topPos,
              left: leftPos.clamp(0.0, screenSize.width - dialogWidth),
              child: Container(
                width: dialogWidth,
                height: dialogHeight,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.5),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Image dengan zoom capability - no padding
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: InteractiveViewer(
                        panEnabled: true,
                        boundaryMargin: const EdgeInsets.all(50),
                        minScale: 0.5,
                        maxScale: 3.0,
                        child: Image.network(
                          imageUrl,
                          fit: BoxFit.contain,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Center(
                              child: CircularProgressIndicator(
                                value:
                                    loadingProgress.expectedTotalBytes != null
                                    ? loadingProgress.cumulativeBytesLoaded /
                                          loadingProgress.expectedTotalBytes!
                                    : null,
                              ),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) {
                            return const Center(
                              child: Icon(
                                Icons.broken_image,
                                size: 40,
                                color: Colors.grey,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    // Close button
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.7),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  List<Product> _getFilteredProducts() {
    if (_tabController == null || _selectedTabIndex == 0) {
      // No tabs or "Semua" tab - show all products
      return widget.products;
    } else {
      // Specific subcategory tab
      final subCategoryName = subCategoryNames[_selectedTabIndex - 1];
      return widget.products.where((p) {
        // Check if categoryName ends with " - SubCategoryName"
        return p.categoryName.endsWith(' - $subCategoryName');
      }).toList();
    }
  }

  void _handleAddToCart(
    Product product, {
    Map<String, String>? selectedVariants,
  }) {
    setState(() {
      _localCart[product.id] = (_localCart[product.id] ?? 0) + 1;
    });
    widget.onAddToCart(product, selectedVariants: selectedVariants);
  }

  void _showVariantDialog(Product product) {
    // Selected variants for each group
    final Map<String, String?> selectedVariants = {};
    int quantity = 1; // Add quantity state

    // Filter out duplicate variant groups (keep only first occurrence)
    final uniqueVariants = product.variants.fold<List<VariantGroup>>([], (
      uniqueGroups,
      group,
    ) {
      // Check if this group already exists (by name and options)
      final isDuplicate = uniqueGroups.any((g) {
        if (g.name != group.name) return false;
        // Also check if options are identical
        if (g.options.length != group.options.length) return false;
        // Compare option names
        return g.options
            .map((o) => o.name)
            .toSet()
            .containsAll(group.options.map((o) => o.name));
      });
      if (!isDuplicate) {
        uniqueGroups.add(group);
      }
      return uniqueGroups;
    });

    // Initialize with default selections (using unique variants only)
    for (var group in uniqueVariants) {
      // Find default option
      final defaultOption = group.options.firstWhere(
        (o) => o.isDefault,
        orElse: () => group.options.first,
      );
      selectedVariants[group.id] = defaultOption.id;
    }

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          // Filter out duplicate variant groups (keep only first occurrence)
          final uniqueVariants = product.variants.fold<List<VariantGroup>>([], (
            uniqueGroups,
            group,
          ) {
            final isDuplicate = uniqueGroups.any((g) => g.name == group.name);
            if (!isDuplicate) {
              uniqueGroups.add(group);
            }
            return uniqueGroups;
          });

          // Calculate total price with variant adjustments (using unique variants only)
          num totalPrice = product.basePrice;
          for (var group in uniqueVariants) {
            final selectedOptionId = selectedVariants[group.id];
            if (selectedOptionId != null) {
              final option = group.options.firstWhere(
                (o) => o.id == selectedOptionId,
              );
              totalPrice += option.priceAdjustment;
            }
          }

          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            product.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(dialogContext),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  // Variant groups
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Filter out duplicate variant groups (keep only first occurrence)
                          ...product.variants
                              .fold<List<VariantGroup>>([], (
                                uniqueGroups,
                                group,
                              ) {
                                // Check if this group already exists (by name and options)
                                final isDuplicate = uniqueGroups.any((g) {
                                  if (g.name != group.name) return false;
                                  // Also check if options are identical
                                  if (g.options.length != group.options.length)
                                    return false;
                                  // Compare option names
                                  return g.options
                                      .map((o) => o.name)
                                      .toSet()
                                      .containsAll(
                                        group.options.map((o) => o.name),
                                      );
                                });
                                if (!isDuplicate) {
                                  uniqueGroups.add(group);
                                }
                                return uniqueGroups;
                              })
                              .map((group) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        group.name.toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ...group.options
                                          .fold<List<VariantOption>>([], (
                                            uniqueOptions,
                                            option,
                                          ) {
                                            // Check if this option ID already exists
                                            final isDuplicate = uniqueOptions
                                                .any((o) => o.id == option.id);
                                            if (!isDuplicate) {
                                              uniqueOptions.add(option);
                                            }
                                            return uniqueOptions;
                                          })
                                          .map((option) {
                                            final isSelected =
                                                selectedVariants[group.id] ==
                                                option.id;

                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 8,
                                              ),
                                              child: InkWell(
                                                onTap: option.isActive
                                                    ? () {
                                                        setDialogState(() {
                                                          selectedVariants[group
                                                                  .id] =
                                                              option.id;
                                                        });
                                                      }
                                                    : null,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 16,
                                                        vertical: 12,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: isSelected
                                                        ? Colors.red.shade50
                                                        : Colors.grey.shade100,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                    border: Border.all(
                                                      color: isSelected
                                                          ? Colors.red
                                                          : Colors.transparent,
                                                      width: 2,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          option.name,
                                                          style: TextStyle(
                                                            fontSize: 14,
                                                            color:
                                                                option.isActive
                                                                ? Colors.black
                                                                : Colors.grey,
                                                            fontWeight:
                                                                isSelected
                                                                ? FontWeight
                                                                      .w600
                                                                : FontWeight
                                                                      .normal,
                                                          ),
                                                        ),
                                                      ),
                                                      if (option
                                                              .priceAdjustment !=
                                                          0)
                                                        Text(
                                                          '+${widget.currencyFormat.format(option.priceAdjustment)}',
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            color: Colors
                                                                .grey[600],
                                                            fontWeight:
                                                                isSelected
                                                                ? FontWeight
                                                                      .w600
                                                                : FontWeight
                                                                      .normal,
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          })
                                          .toList(),
                                    ],
                                  ),
                                );
                              })
                              .toList(),
                          // Quantity selector
                          const SizedBox(height: 8),
                          const Text(
                            'QUANTITY',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  onPressed: quantity > 1
                                      ? () {
                                          setDialogState(() {
                                            quantity--;
                                          });
                                        }
                                      : null,
                                  icon: const Icon(Icons.remove, size: 20),
                                  padding: const EdgeInsets.all(8),
                                  constraints: const BoxConstraints(),
                                  style: IconButton.styleFrom(
                                    backgroundColor: quantity > 1
                                        ? Colors.grey[100]
                                        : Colors.grey[200],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                  ),
                                  child: Text(
                                    '$quantity',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    setDialogState(() {
                                      quantity++;
                                    });
                                  },
                                  icon: const Icon(Icons.add, size: 20),
                                  padding: const EdgeInsets.all(8),
                                  constraints: const BoxConstraints(),
                                  style: IconButton.styleFrom(
                                    backgroundColor: Colors.red,
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  // Footer buttons
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              side: BorderSide(color: Colors.grey.shade400),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              // Convert nullable map to non-nullable for passing
                              final Map<String, String> variantsToPass = {};
                              selectedVariants.forEach((key, value) {
                                if (value != null) {
                                  variantsToPass[key] = value;
                                }
                              });

                              // Add to cart with variants multiple times based on quantity
                              for (int i = 0; i < quantity; i++) {
                                _handleAddToCart(
                                  product,
                                  selectedVariants: variantsToPass,
                                );
                              }
                              Navigator.pop(dialogContext);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text(
                              'Add to Cart',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _handleRemoveFromCart(Product product) {
    if ((_localCart[product.id] ?? 0) > 0) {
      setState(() {
        _localCart[product.id] = _localCart[product.id]! - 1;
        if (_localCart[product.id] == 0) {
          _localCart.remove(product.id);
        }
      });
      widget.onRemoveFromCart(product.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredProducts = _getFilteredProducts();
    final sortedProducts = List<Product>.from(filteredProducts);
    sortedProducts.sort((a, b) {
      if (a.isAvailable && !b.isAvailable) return -1;
      if (!a.isAvailable && b.isAvailable) return 1;
      return a.name.compareTo(b.name);
    });

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.categoryName),
        bottom: _tabController != null
            ? TabBar(
                controller: _tabController,
                isScrollable: true,
                tabs: [
                  const Tab(text: 'Semua'),
                  ...subCategoryNames.map((name) => Tab(text: name)).toList(),
                ],
              )
            : null,
      ),
      body: _buildProductGrid(sortedProducts),
    );
  }

  Widget _buildProductGrid(List<Product> products) {
    if (products.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'Tidak ada produk dalam kategori ini',
              style: TextStyle(color: Colors.grey[600]),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        int crossAxisCount;

        if (screenWidth > 1200) {
          crossAxisCount = 6;
        } else if (screenWidth > 900) {
          crossAxisCount = 5;
        } else if (screenWidth > 600) {
          crossAxisCount = 4;
        } else {
          crossAxisCount = 3;
        }

        return GridView.builder(
          padding: const EdgeInsets.all(8),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 1.0,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: products.length,
          itemBuilder: (context, index) {
            final product = products[index];
            final quantity = _localCart[product.id] ?? 0;

            return Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 3,
                        child: InkWell(
                          onTap: product.imageUrl.isNotEmpty
                              ? () => showDialog(
                                  context: context,
                                  barrierColor: Colors.black.withOpacity(0.3),
                                  builder: (BuildContext dialogContext) {
                                    return Dialog(
                                      backgroundColor: Colors.black,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Container(
                                        width: 300,
                                        height: 350,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: InteractiveViewer(
                                                panEnabled: true,
                                                boundaryMargin:
                                                    const EdgeInsets.all(50),
                                                minScale: 0.5,
                                                maxScale: 3.0,
                                                child: Image.network(
                                                  product.imageUrl,
                                                  fit: BoxFit.contain,
                                                  loadingBuilder: (context, child, loadingProgress) {
                                                    if (loadingProgress == null)
                                                      return child;
                                                    return Center(
                                                      child: CircularProgressIndicator(
                                                        value:
                                                            loadingProgress
                                                                    .expectedTotalBytes !=
                                                                null
                                                            ? loadingProgress
                                                                      .cumulativeBytesLoaded /
                                                                  loadingProgress
                                                                      .expectedTotalBytes!
                                                            : null,
                                                      ),
                                                    );
                                                  },
                                                  errorBuilder:
                                                      (
                                                        context,
                                                        error,
                                                        stackTrace,
                                                      ) {
                                                        return const Center(
                                                          child: Icon(
                                                            Icons.broken_image,
                                                            size: 40,
                                                            color: Colors.grey,
                                                          ),
                                                        );
                                                      },
                                                ),
                                              ),
                                            ),
                                            Positioned(
                                              top: 8,
                                              right: 8,
                                              child: GestureDetector(
                                                onTap: () => Navigator.pop(
                                                  dialogContext,
                                                ),
                                                child: Container(
                                                  padding: const EdgeInsets.all(
                                                    6,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black
                                                        .withOpacity(0.7),
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: const Icon(
                                                    Icons.close,
                                                    color: Colors.white,
                                                    size: 20,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                )
                              : null,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(12),
                            ),
                            child: product.imageUrl.isNotEmpty
                                ? Image.network(
                                    product.imageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Container(
                                        color: Colors.grey[300],
                                        child: const Center(
                                          child: Icon(
                                            Icons.broken_image,
                                            size: 30,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      );
                                    },
                                  )
                                : Container(
                                    color: Colors.grey[300],
                                    child: const Center(
                                      child: Icon(
                                        Icons.image,
                                        size: 30,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(6.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                product.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  color: product.isAvailable
                                      ? Colors.black
                                      : Colors.grey,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                widget.currencyFormat.format(product.basePrice),
                                style: TextStyle(
                                  color: product.isAvailable
                                      ? Colors.blue
                                      : Colors.grey,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  // SOLD OUT overlay
                  if (!product.isAvailable)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'SOLD OUT',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  // Quantity badge (top right)
                  if (product.isAvailable && quantity > 0)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$quantity',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                  // Add/Remove button (bottom right)
                  if (product.isAvailable)
                    Positioned(
                      bottom: 4,
                      right: 4,
                      child: quantity > 0
                          ? // Show quantity controls when quantity > 0
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.blue,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.2),
                                    blurRadius: 3,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      setState(() {
                                        if (quantity > 1) {
                                          _localCart[product.id] = quantity - 1;
                                        } else {
                                          _localCart.remove(product.id);
                                        }
                                      });
                                      widget.onRemoveFromCart(product.id);
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(
                                        Icons.remove,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    child: Text(
                                      '$quantity',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () {
                                      // Check if product has variants
                                      if (product.variants.isNotEmpty) {
                                        _showVariantDialog(product);
                                      } else {
                                        _handleAddToCart(product);
                                      }
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.all(6),
                                      child: Icon(
                                        Icons.add,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : // Show add button when quantity = 0
                            InkWell(
                              onTap: () {
                                // Check if product has variants
                                if (product.variants.isNotEmpty) {
                                  _showVariantDialog(product);
                                } else {
                                  _handleAddToCart(product);
                                }
                              },
                              borderRadius: BorderRadius.circular(16),
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.blue,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.2,
                                      ),
                                      blurRadius: 3,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.add,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
