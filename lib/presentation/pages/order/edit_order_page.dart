import 'dart:convert';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:provider/provider.dart';

// Localization
import '../../../core/localization/app_localizations.dart';
import '../../../core/providers/language_provider.dart';

import '../../../data/models/order/order_detail.dart';
import '../../../data/repositories/order_repository.dart';
import '../../../data/repositories/promotion_repository.dart';
import '../../../data/repositories/printer_repository.dart';
import '../../../data/repositories/qr_code_repository.dart';
import '../../../data/repositories/voucher_repository.dart';
import '../../../core/services/checker_formatter.dart';
import '../../../core/services/image_printer_service.dart';
import '../../../core/services/network_printer_service.dart';
import '../../../data/models/printer/printer_config.dart';
import '../../../data/models/voucher/voucher_model.dart';
import '../../../data/models/tables/qr_code_model.dart';
import '../../bloc/product/product_bloc.dart';
import '../../bloc/product/product_event.dart';
import '../../bloc/product/product_state.dart';
import '../../bloc/tax/tax_bloc.dart';
import '../../bloc/tax/tax_event.dart';
import '../../bloc/tax/tax_state.dart';
import '../../../data/models/product/product_response.dart';
import '../../../data/models/promotion/promo_validation_response.dart';
import 'widgets/products_section.dart';
import 'widgets/order_list_section.dart';
import 'widgets/payment_section_localized.dart';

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

/// Item khusus untuk keperluan cetak (checker & kitchen).
/// Cart di halaman ini memakai `CartItem` yang sama dengan CreateOrderPage.
class _PrintItem {
  final String productId;
  final String productName;
  String categoryName;
  final String imageUrl;
  int quantity;
  final int unitPrice;
  String note;
  final Map<String, String>? selectedVariants;
  final List<String>? variantNames;

  _PrintItem({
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

  String generateKey() {
    if (selectedVariants == null || selectedVariants!.isEmpty) {
      return '$productId|$note';
    }
    final sortedKeys = selectedVariants!.keys.toList()..sort();
    final v = sortedKeys.map((k) => '$k:${selectedVariants![k]}').join('|');
    return '${productId}_$v|$note';
  }
}

class _PayOpt {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _PayOpt(this.label, this.value, this.icon, this.color);
}

class _PaymentOrderPageState extends State<PaymentOrderPage> {
  bool _isLoading = true;
  String? _errorMessage;
  String _orderMethod = 'DINE_IN';
  bool _isProcessing = false;
  List<Map<String, dynamic>> _activeTaxes = [];
  PromoValidation? _appliedPromo;

  final _customerNameController = TextEditingController();
  final _customerPhoneController = TextEditingController();
  final _tableSearchController = TextEditingController();
  final _promoCodeController = TextEditingController();
  final _referralCodeController = TextEditingController();
  final _notesController = TextEditingController();

  // Cart memakai CartItem yang sama dengan CreateOrderPage
  final Map<String, CartItem> _cart = {};

  // Qty awal item di order (untuk mendeteksi item baru)
  final Map<String, int> _originalItemQuantities = {};

  String _orderDishStatus = 'PENDING';

  // Order yang sudah di-load, dipakai mengisi cart setelah produk ter-load
  OrderDetail? _orderDetail;
  bool _cartHydrated = false;
  final List<String> _unresolvedItems = [];

  // Table (sama seperti CreateOrderPage)
  List<QrCodeModel> _tables = [];
  List<QrCodeModel> _filteredTables = [];
  String? _selectedTableNumber;
  String? _selectedTableId;
  bool _isLoadingTables = false;
  final FocusNode _tableFocusNode = FocusNode();
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  Timer? _tableFilterDebounce;

  // Voucher (sama seperti CreateOrderPage)
  List<VoucherModel> _vouchers = [];
  bool _isLoadingVouchers = false;
  String? _selectedVoucherCode;

  /// Order PROCESSING di mode edit biasa = hanya boleh transfer meja / ubah info
  bool get _isLocked =>
      _orderDishStatus == 'PROCESSING' && !widget.isAddItemsMode;

  @override
  void initState() {
    super.initState();
    context.read<ProductBloc>().add(const LoadProducts());
    context.read<TaxBloc>().add(const LoadActiveTaxes());
    _loadOrderDetail();
    _loadTables();
    _loadVouchers();

    _tableFocusNode.addListener(() {
      if (_tableFocusNode.hasFocus && _filteredTables.isNotEmpty) {
        _showOverlay();
      } else if (!_tableFocusNode.hasFocus) {
        _removeOverlay();
      }
    });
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

  void _snack(String msg, Color color, {int seconds = 3}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        duration: Duration(seconds: seconds),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // LOAD DATA
  // ---------------------------------------------------------------------------

  Future<void> _loadOrderDetail() async {
    try {
      final repository = context.read<OrderRepository>();
      final response = await repository.getOrderDetail(widget.orderId);
      debugPrint('📥 Order Detail Response: ${response['data']}');

      final orderDetail = OrderDetail.fromJson(response['data']);
      if (!mounted) return;

      _orderDetail = orderDetail;
      _customerNameController.text = orderDetail.customerName;
      _customerPhoneController.text = orderDetail.customerPhone;
      _notesController.text = orderDetail.notes;
      _promoCodeController.text = orderDetail.promoCode;
      _referralCodeController.text = orderDetail.referralCode;
      _orderMethod = orderDetail.orderMethod;
      _orderDishStatus = (orderDetail.dishStatus).toUpperCase();
      debugPrint('📊 Order Dish Status: $_orderDishStatus');

      // Kalau produk sudah ter-load duluan
      final productState = context.read<ProductBloc>().state;
      if (productState is ProductLoaded) {
        _hydrateCart(productState.products);
      }

      setState(() {
        _applyTableFromOrder(orderDetail.tableNumber);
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

  /// Isi cart dari item order setelah list produk tersedia.
  void _hydrateCart(List<Product> products) {
    final detail = _orderDetail;
    if (detail == null || _cartHydrated) return;
    _cartHydrated = true;

    final byId = {for (final p in products) p.id: p};
    _cart.clear();
    _originalItemQuantities.clear();
    _unresolvedItems.clear();

    for (final item in detail.items) {
      final status = item.status.toUpperCase();
      if (status == 'CANCELLED' || status == 'VOIDED' || status == 'VOID') {
        debugPrint('⏭️ Skipping cancelled/void item: ${item.productName}');
        continue;
      }

      final product = byId[item.productId];
      if (product == null) {
        debugPrint('⚠️ Product not found for item: ${item.productName}');
        _unresolvedItems.add(item.productName);
        continue;
      }

      Map<String, String>? variants;
      if (item.variants != null && item.variants!.isNotEmpty) {
        variants = {for (final v in item.variants!) v.groupId: v.optionId};
      }

      final cleanNote = item.note
          .replaceAll(RegExp(r'\n?\[(?:CANCELLED|QTY REDUCED).*?\].*'), '')
          .trim();

      // Generate cart key with note included
      var key = _generateCartKey(product.id, variants, cleanNote);

      if (_cart.containsKey(key)) {
        _cart[key]!.quantity += item.quantity;
        _originalItemQuantities[key] =
            (_originalItemQuantities[key] ?? 0) + item.quantity;
      } else {
        final ci = CartItem(product: product, selectedVariants: variants);
        ci.quantity = item.quantity;
        ci.note = cleanNote;
        _cart[key] = ci;
        _originalItemQuantities[key] = item.quantity;
      }
    }

    debugPrint(
      '📋 Hydrated cart: ${_cart.length} items, unresolved: ${_unresolvedItems.length}',
    );
    if (mounted) setState(() {});
  }

  void _applyTableFromOrder(String tableNumber) {
    if (tableNumber.isEmpty) return;
    _selectedTableNumber = tableNumber;
    _tableSearchController.text = tableNumber;
    final match = _tables.where((t) => t.tableNumber == tableNumber);
    if (match.isNotEmpty) _selectedTableId = match.first.id;
  }

  Future<void> _loadTables() async {
    setState(() => _isLoadingTables = true);
    try {
      final qrCodeRepository = context.read<QrCodeRepository>();
      final response = await qrCodeRepository.getQrCodes(page: 1, limit: 100);

      if (mounted) {
        setState(() {
          _tables = response.qrcodes;
          _filteredTables = response.qrcodes;
          _isLoadingTables = false;
          if (_orderDetail != null && _selectedTableId == null) {
            _applyTableFromOrder(_orderDetail!.tableNumber);
          }
        });
      }
      debugPrint('✅ Loaded ${_tables.length} tables');
    } catch (e) {
      if (mounted) setState(() => _isLoadingTables = false);
      debugPrint('❌ Failed to load tables: $e');
      _snack(_cleanError(e, 'Gagal memuat data meja'), Colors.red);
    }
  }

  Future<void> _loadVouchers() async {
    setState(() => _isLoadingVouchers = true);
    try {
      final voucherRepository = context.read<VoucherRepository>();
      final vouchers = await voucherRepository.getVouchers();
      final active = vouchers.where((v) => v.isActive != 0).toList();

      if (mounted) {
        setState(() {
          _vouchers = active;
          _isLoadingVouchers = false;
        });
      }
      debugPrint('✅ Loaded ${active.length} active vouchers');
    } catch (e) {
      if (mounted) setState(() => _isLoadingVouchers = false);
      debugPrint('❌ Failed to load vouchers: $e');
      _snack(_cleanError(e, 'Gagal memuat kode promo'), Colors.red);
    }
  }

  String _cleanError(Object e, String fallback) {
    final s = e.toString();
    if (s.contains('Exception: ')) {
      final parts = s.split('Exception: ');
      if (parts.length > 1) return parts[1].trim();
    }
    return s.isEmpty ? fallback : s;
  }

  // ---------------------------------------------------------------------------
  // TABLE OVERLAY (sama seperti CreateOrderPage)
  // ---------------------------------------------------------------------------

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  // ignore: unused_element
  void _filterTables(String query) {
    _tableFilterDebounce?.cancel();
    _tableFilterDebounce = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      setState(() {
        if (query.isEmpty) {
          _filteredTables = _tables;
        } else {
          _filteredTables = _tables
              .where(
                (t) =>
                    t.tableNumber.toLowerCase().contains(query.toLowerCase()),
              )
              .toList();
        }
      });
      if (_filteredTables.isNotEmpty) {
        _showOverlay();
      } else {
        _removeOverlay();
      }
    });
  }

  void _selectTable(String tableNumber) {
    final match = _tables.where((t) => t.tableNumber == tableNumber);
    setState(() {
      _selectedTableNumber = tableNumber;
      if (match.isNotEmpty) _selectedTableId = match.first.id;
      _tableSearchController.text = tableNumber;
    });
    _removeOverlay();
    _tableFocusNode.unfocus();
  }

  void _showOverlay() {
    _removeOverlay();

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
                        onTap: () => _selectTable(table.tableNumber),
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
  }

  // ---------------------------------------------------------------------------
  // CART
  // ---------------------------------------------------------------------------

  String _generateCartKey(
    String productId,
    Map<String, String>? v,
    String note,
  ) {
    final buffer = StringBuffer(productId);

    // Add variants to key if present
    if (v != null && v.isNotEmpty) {
      final keys = v.keys.toList()..sort();
      final variantString = keys.map((k) => '$k:${v[k]}').join('|');
      buffer.write('_v:$variantString');
    }

    // Add note to key (normalized to handle empty string vs null)
    final normalizedNote = note.trim();
    if (normalizedNote.isNotEmpty) {
      buffer.write('_n:$normalizedNote');
    }

    return buffer.toString();
  }

  void _addToCart(Product product, {Map<String, String>? selectedVariants}) {
    if (_isLocked) {
      _snack(
        'Pesanan sedang diproses, tidak dapat menambah produk',
        Colors.orange,
      );
      return;
    }
    if (!product.isAvailable || product.stockQty <= 0) {
      _snack('Produk tidak tersedia atau terjual habis', Colors.orange);
      return;
    }

    // Generate cart key with empty note initially (item tanpa notes)
    final key = _generateCartKey(product.id, selectedVariants, '');
    setState(() {
      if (_cart.containsKey(key)) {
        // Item dengan product dan variant yang sama, tanpa notes -> increment quantity
        _cart[key]!.quantity++;
      } else {
        // Item baru tanpa notes
        _cart[key] = CartItem(
          product: product,
          selectedVariants: selectedVariants,
        );
      }
    });
  }

  void _removeFromCart(String cartKey) {
    final item = _cart[cartKey];
    if (item == null || _isLocked) return;

    final originalQty = _originalItemQuantities[cartKey] ?? 0;
    if (widget.isAddItemsMode && item.quantity <= originalQty) {
      _snack('Tidak dapat mengurangi qty item yang sudah ada.', Colors.orange);
      return;
    }

    setState(() {
      if (item.quantity > 1) {
        item.quantity--;
      } else {
        _cart.remove(cartKey);
      }
    });
  }

  void _showNoteDialog(CartItem cartItem) {
    final noteController = TextEditingController(text: cartItem.note);
    showDialog(
      context: context,
      builder: (dialogContext) => Consumer<LanguageProvider>(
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
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(AppLocalizations.get('cancel', locale)),
              ),
              ElevatedButton(
                onPressed: () {
                  final newNote = noteController.text.trim();
                  final oldNote = cartItem.note.trim();

                  // Jika notes berubah, maka perlu regenerate cart key
                  if (newNote != oldNote) {
                    setState(() {
                      // Find old cart key
                      String? oldCartKey;
                      for (var entry in _cart.entries) {
                        if (entry.value == cartItem) {
                          oldCartKey = entry.key;
                          break;
                        }
                      }

                      if (oldCartKey != null) {
                        // Remove old entry
                        _cart.remove(oldCartKey);

                        // Generate new cart key with new note
                        final newCartKey = _generateCartKey(
                          cartItem.product.id,
                          cartItem.selectedVariants,
                          newNote,
                        );

                        // Check if item with same product, variant, and note already exists
                        if (_cart.containsKey(newCartKey)) {
                          // Merge quantities
                          _cart[newCartKey]!.quantity += cartItem.quantity;
                        } else {
                          // Create new entry with new note
                          cartItem.note = newNote;
                          _cart[newCartKey] = cartItem;
                        }
                      }
                    });
                  }

                  Navigator.pop(dialogContext);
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

  // Harga satuan termasuk adjustment varian
  num _unitPrice(CartItem item) {
    num price = item.product.basePrice;
    final sel = item.selectedVariants;
    if (sel == null) return price;
    for (final g in item.product.variants) {
      final optId = sel[g.id];
      if (optId == null) continue;
      final opts = g.options.where((o) => o.id == optId);
      if (opts.isNotEmpty) price += opts.first.priceAdjustment;
    }
    return price;
  }

  List<String>? _variantNames(CartItem item) {
    final sel = item.selectedVariants;
    if (sel == null || sel.isEmpty) return null;
    final names = <String>[];
    for (final g in item.product.variants) {
      final optId = sel[g.id];
      if (optId == null) continue;
      final opts = g.options.where((o) => o.id == optId);
      if (opts.isNotEmpty) names.add(opts.first.name);
    }
    return names;
  }

  double get _subtotal =>
      _cart.values.fold(0.0, (s, i) => s + _unitPrice(i) * i.quantity);

  double get _discountAmount {
    if (_appliedPromo == null) return 0.0;
    return _appliedPromo!.calculateDiscount(_subtotal).toDouble();
  }

  double get _subtotalAfterDiscount => _subtotal - _discountAmount;

  double get _taxAmount {
    double total = 0;
    for (var tax in _activeTaxes) {
      if (_orderMethod == 'TAKE_AWAY' && tax['name'] == 'Service Charge') {
        continue;
      }
      total += _subtotalAfterDiscount * (tax['percentage'] / 100);
    }
    return total;
  }

  double get _total => _subtotalAfterDiscount + _taxAmount;

  List<_PrintItem> _getNewItems() {
    final result = <_PrintItem>[];
    _cart.forEach((key, item) {
      final added = item.quantity - (_originalItemQuantities[key] ?? 0);
      if (added <= 0) return;
      result.add(
        _PrintItem(
          productId: item.product.id,
          productName: item.product.name,
          categoryName: item.product.categoryName,
          imageUrl: item.product.imageUrl,
          quantity: added,
          unitPrice: _unitPrice(item).toInt(),
          note: item.note,
          selectedVariants: item.selectedVariants,
          variantNames: _variantNames(item),
        ),
      );
    });
    return result;
  }

  // ---------------------------------------------------------------------------
  // PROMO
  // ---------------------------------------------------------------------------

  Future<void> _validatePromoCode() async {
    if (_isLocked || widget.isAddItemsMode) return;

    final code = _promoCodeController.text.trim();
    if (code.isEmpty) {
      _snack('Masukkan kode promo terlebih dahulu', Colors.orange);
      return;
    }

    try {
      final repository = context.read<PromotionRepository>();
      final cartData = {
        'subtotal': _subtotal.toInt(),
        'items': _cart.values
            .map((i) => {'product_id': i.product.id, 'quantity': i.quantity})
            .toList(),
      };

      final response = await repository.validatePromoCode(code, cart: cartData);
      if (!mounted) return;

      if (response.success && response.data != null) {
        setState(() => _appliedPromo = response.data);
        _snack(
          '✅ Promo diterapkan: ${response.data!.name}',
          Colors.green,
          seconds: 2,
        );
      } else {
        setState(() => _appliedPromo = null);
        _snack(response.message, Colors.red);
      }
    } catch (e) {
      if (!mounted) return;
      _snack('❌ Promo tidak valid: ${_cleanError(e, '')}', Colors.red);
    }
  }

  // ---------------------------------------------------------------------------
  // PRINTING
  // ---------------------------------------------------------------------------

  Future<void> _printCheckerReceiptForNewItems(
    List<_PrintItem> newItems,
    dynamic updateResponse,
  ) async {
    try {
      debugPrint(
        '📋 [PRINT CHECKER] Starting printer receipt for ${newItems.length} new items',
      );

      final printerRepo = PrinterRepository();
      final cashierPrinter = await printerRepo.getCashierPrinter();

      if (cashierPrinter == null) {
        debugPrint('⚠️ [PRINT CHECKER] Cashier printer is NULL');
        return;
      }
      if (!cashierPrinter.isEnabled) {
        debugPrint('⚠️ [PRINT CHECKER] Cashier printer is DISABLED');
        return;
      }

      final printOptions = [1, 2, 3];
      if (!mounted) return;

      int selectedPrintCount = 1;

      final result = await showDialog<int>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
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
                      onTap: () =>
                          setDialogState(() => selectedPrintCount = count),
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
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, selectedPrintCount),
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

      // Items untuk print - HANYA items yang baru ditambahkan
      List<dynamic> itemsForPrinting = [];

      if (widget.isAddItemsMode &&
          updateResponse != null &&
          updateResponse['data'] != null) {
        itemsForPrinting = updateResponse['data'] as List;
      } else {
        itemsForPrinting = newItems.map((item) {
          return {
            'category_name': item.categoryName,
            'product_name': item.productName,
            'qty': item.quantity,
            'variants': item.variantNames ?? [],
            'notes': item.note,
          };
        }).toList();
      }

      int successCount = 0;
      final tableNumber = (_selectedTableNumber ?? '').isEmpty
          ? 'N/A'
          : _selectedTableNumber!;

      for (int printCount = 1; printCount <= selectedPrintCount; printCount++) {
        final itemList = itemsForPrinting.map<Map<String, dynamic>>((item) {
          if (item is Map) {
            return {
              'category_name': item['category_name'] ?? 'Lainnya',
              'product_name': item['product_name'] ?? 'Unknown',
              'qty': item['qty'] ?? 0,
              'variants': item['variants'] ?? [],
              'notes': item['notes'],
            };
          }
          return {
            'category_name': 'Lainnya',
            'product_name': 'Unknown',
            'qty': 0,
            'variants': [],
            'notes': null,
          };
        }).toList();

        final checkerText = CheckerFormatter.formatCheckerSummaryWithMandarin(
          orderNumber: widget.orderId,
          tableNumber: tableNumber,
          items: itemList,
          orderTime: _orderDetail?.createdAt != null
              ? DateTime.parse(_orderDetail!.createdAt)
              : DateTime.now(),
          isAddedItems: true,
          customerName: _orderDetail?.customerName,
        );

        final imageData = await ImagePrinterService.convertCheckerToImage(
          checkerText: checkerText,
          paperWidthMm: double.parse(cashierPrinter.paperWidth),
          dpiScale: 1.5,
        );

        if (imageData == null) {
          debugPrint(
            '❌ [PRINT CHECKER $printCount/$selectedPrintCount] Image failed, fallback to text',
          );
          final data = _textToPrinterBytes(checkerText);
          final success = await _sendToKitchenPrinter(cashierPrinter, data);
          if (success) successCount++;
          continue;
        }

        final success = await NetworkPrinterService.sendImageToPrinter(
          printerIp: cashierPrinter.ip,
          printerPort: int.parse(cashierPrinter.port),
          imageData: imageData,
          cutPaper: true,
          copies: 1,
        );

        if (success) {
          successCount++;
        } else {
          debugPrint(
            '❌ [PRINT CHECKER $printCount/$selectedPrintCount] FAILED',
          );
        }
      }

      debugPrint('🍳 [KITCHEN PRINT] Starting kitchen print for new items...');
      await _printToKitchenPrintersForNewItems(newItems, updateResponse);

      _snack(
        '✅ Print checker berhasil: $successCount/$selectedPrintCount kali',
        Colors.green,
      );
    } catch (e) {
      debugPrint('❌ [PRINT CHECKER ERROR] Error printing checker: $e');
      debugPrint('❌ [PRINT CHECKER ERROR] Stack trace: ${StackTrace.current}');
      _snack('❌ Error saat print: ${e.toString()}', Colors.red);
    }
  }

  /// Print new items ke kitchen printers sesuai kategori
  Future<void> _printToKitchenPrintersForNewItems(
    List<_PrintItem> newItems,
    dynamic updateResponse,
  ) async {
    try {
      final printerRepo = PrinterRepository();

      if (newItems.isEmpty) {
        debugPrint('⚠️ [KITCHEN] Tidak ada items untuk diprint');
        return;
      }

      // GROUP items by product + variant + note
      final Map<String, _PrintItem> groupedItems = {};
      for (var item in newItems) {
        final key = item.generateKey();
        if (groupedItems.containsKey(key)) {
          groupedItems[key]!.quantity += item.quantity;
        } else {
          groupedItems[key] = item;
        }
      }
      final uniqueItems = groupedItems.values.toList();

      final availablePrinters = await printerRepo.getActiveKitchenPrinters();
      if (availablePrinters.isEmpty) {
        debugPrint('ℹ️ [KITCHEN] Tidak ada kitchen printer di device ini');
        return;
      }

      final tableNumber = (_selectedTableNumber ?? '').isEmpty
          ? 'N/A'
          : _selectedTableNumber!;

      int totalPrinted = 0;
      int totalSkipped = 0;

      for (var item in uniqueItems) {
        final categoryName = item.categoryName.trim();
        final productName = item.productName;
        final qty = item.quantity;
        final notes = item.note;

        PrinterConfig? matchingPrinter;

        if (categoryName == 'Uncategorized' || categoryName.isEmpty) {
          matchingPrinter = availablePrinters.first;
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

        if (matchingPrinter == null) {
          totalSkipped++;
          debugPrint(
            '⏭️ [KITCHEN SKIP] No matching printer for category: $categoryName',
          );
          continue;
        }

        totalPrinted++;

        try {
          // Variants lengkap dari API response
          List<dynamic>? itemVariants;
          if (widget.isAddItemsMode &&
              updateResponse != null &&
              updateResponse['data'] != null) {
            final addedItems = updateResponse['data'] as List;
            try {
              final matchedApiItem = addedItems.firstWhere(
                (apiItem) =>
                    apiItem['product_name']?.toString().toLowerCase() ==
                        productName.toLowerCase() &&
                    apiItem['qty'] == qty,
              );
              itemVariants = matchedApiItem['variants'];
            } catch (e) {
              debugPrint('🍳 [KITCHEN VARIANTS] No matching item in response');
            }
          }

          // Parse createdAt dari _orderDetail
          DateTime orderTime = DateTime.now();
          if (_orderDetail != null && _orderDetail!.createdAt.isNotEmpty) {
            try {
              orderTime = DateTime.parse(_orderDetail!.createdAt);
            } catch (e) {
              debugPrint(
                '⚠️ [CHECKER] Failed to parse createdAt: ${e.toString()}',
              );
            }
          }

          final checkerReceipt = CheckerFormatter.formatItemCheckerWithMandarin(
            orderNumber: widget.orderId,
            tableNumber: tableNumber,
            itemNumber: totalPrinted,
            categoryName: categoryName,
            productName: productName,
            quantity: qty,
            orderTime: orderTime,
            variants: itemVariants ?? item.variantNames,
            notes: notes.isNotEmpty ? notes : null,
            isAddedItems: true,
            customerName: _orderDetail?.customerName,
          );

          final imageData = await ImagePrinterService.convertCheckerToImage(
            checkerText: checkerReceipt,
            paperWidthMm: double.parse(matchingPrinter.paperWidth),
            dpiScale: 1.5,
          );

          if (imageData == null) {
            final data = _textToPrinterBytes(checkerReceipt);
            await _sendToKitchenPrinter(matchingPrinter, data);
            continue;
          }

          final success = await NetworkPrinterService.sendImageToPrinter(
            printerIp: matchingPrinter.ip,
            printerPort: int.parse(matchingPrinter.port),
            imageData: imageData,
            cutPaper: true,
            copies: 1,
          );

          if (!success) {
            debugPrint(
              '❌ [KITCHEN FAILED] Failed to print item $totalPrinted to ${matchingPrinter.name}',
            );
          }
        } catch (e) {
          debugPrint('❌ [KITCHEN ITEM ERROR] Error printing item: $e');
        }
      }

      debugPrint(
        '🎯 [KITCHEN END] Total printed: $totalPrinted items, Skipped: $totalSkipped items',
      );
    } catch (e) {
      debugPrint('❌ [KITCHEN ERROR] Error in kitchen printing: $e');
    }
  }

  /// Send data ke printer via socket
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
      socket.add(data);
      await socket.flush();
      await socket.close();
      return true;
    } catch (e) {
      debugPrint(
        '❌ [SOCKET ERROR] ${printer.name} (${printer.ip}:${printer.port}): $e',
      );
      return false;
    } finally {
      socket?.destroy();
    }
  }

  /// Convert text ke bytes thermal printer (ESC/POS)
  List<int> _textToPrinterBytes(String text) {
    const esc = 0x1B;
    const gs = 0x1D;
    final List<int> bytes = [];

    bytes.addAll([esc, 0x40]); // ESC @ - Initialize

    final cleanText = text.replaceAll(
      RegExp(r'\[IMAGE_START\].*?\[IMAGE_END\]', dotAll: true),
      '',
    );

    bytes.addAll(cleanText.codeUnits);
    bytes.addAll([0x0A, 0x0A, 0x0A]);
    bytes.addAll([gs, 0x56, 0x00]); // Cut

    return bytes;
  }

  // ---------------------------------------------------------------------------
  // SAVE / UPDATE ORDER
  // ---------------------------------------------------------------------------

  Future<void> _processPayment() async {
    if (_isProcessing) return;

    // Validasi - untuk add items mode, nama customer dan no WA opsional
    if (!widget.isAddItemsMode) {
      if (_customerNameController.text.isEmpty) {
        _snack('Nama customer harus diisi', Colors.red);
        return;
      }
      if (_customerPhoneController.text.isEmpty) {
        _snack('Nomor WA harus diisi', Colors.red);
        return;
      }
    }
    if (_selectedTableNumber == null || _selectedTableNumber!.isEmpty) {
      _snack('Nomor meja harus dipilih', Colors.red);
      return;
    }
    if (_orderDishStatus != 'PROCESSING' && _cart.isEmpty) {
      _snack('Keranjang masih kosong', Colors.red);
      return;
    }
    // Cegah save penuh yang diam-diam menghapus item yang produknya tidak ditemukan
    if (!widget.isAddItemsMode &&
        _orderDishStatus != 'PROCESSING' &&
        _unresolvedItems.isNotEmpty) {
      _snack(
        'Produk tidak ditemukan di daftar: ${_unresolvedItems.join(", ")}',
        Colors.red,
      );
      return;
    }
    if (widget.isAddItemsMode && _getNewItems().isEmpty) {
      _snack('Belum ada item baru yang ditambahkan', Colors.orange);
      return;
    }

    setState(() => _isProcessing = true);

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

      final newItems = _getNewItems();
      debugPrint('📋 [PROCESS] Detected ${newItems.length} new items');
      debugPrint('📋 [PROCESS] Current order status: $_orderDishStatus');

      Map<String, dynamic> updateResponse;

      if (widget.isAddItemsMode && newItems.isNotEmpty) {
        final addItemsData = newItems.map((item) {
          final itemData = <String, dynamic>{
            'product_id': item.productId,
            'qty': item.quantity,
          };
          if (item.note.isNotEmpty) itemData['notes'] = item.note;
          if (item.selectedVariants != null &&
              item.selectedVariants!.isNotEmpty) {
            itemData['variant_id'] = item.selectedVariants!.values.first;
          }
          return itemData;
        }).toList();

        debugPrint('📤 Adding items using batch API: $addItemsData');
        updateResponse = await repository.addItemsToOrder(
          widget.orderId,
          addItemsData,
        );
      } else if (_orderDishStatus == 'PROCESSING') {
        // PROCESSING: hanya kirim info order (transfer meja)
        final orderData = {
          'order': {
            if (_selectedTableId != null) 'table_id': _selectedTableId,
            'customer_name': _customerNameController.text,
            'customer_phone': _customerPhoneController.text,
            'table_number': _selectedTableNumber,
            'notes': _notesController.text,
          },
        };
        debugPrint('📤 Updating PROCESSING order (transfer meja): $orderData');
        updateResponse = await repository.updateOrder(
          widget.orderId,
          orderData,
        );
      } else {
        // Full update (PENDING/RECEIVED)
        final orderData = {
          'order': {
            if (_selectedTableId != null) 'table_id': _selectedTableId,
            'customer_name': _customerNameController.text,
            'customer_phone': _customerPhoneController.text,
            'table_number': _selectedTableNumber,
            'notes': _notesController.text,
            'referral_code': _referralCodeController.text,
            'order_method': _orderMethod,
            'promo_code': _promoCodeController.text,
          },
          'order_details': _cart.values.map((item) {
            final d = <String, dynamic>{
              'product_id': item.product.id,
              'quantity': item.quantity,
              'note': item.note,
            };
            if (item.selectedVariants != null &&
                item.selectedVariants!.isNotEmpty) {
              d['variants'] = item.selectedVariants!.entries
                  .map((e) => {'group_id': e.key, 'option_id': e.value})
                  .toList();
            }
            return d;
          }).toList(),
        };
        debugPrint('📤 Updating order using full API: $orderData');
        updateResponse = await repository.updateOrder(
          widget.orderId,
          orderData,
        );
      }

      // Total amount
      int updatedTotalAmount;

      if (widget.isAddItemsMode && newItems.isNotEmpty) {
        final updatedOrder = await repository.getOrderDetail(widget.orderId);
        final updatedOrderDetail = OrderDetail.fromJson(updatedOrder['data']);
        updatedTotalAmount = updatedOrderDetail.totalAmount;

        // Enrich newItems dengan category_name dari order detail
        final allItems = (updatedOrder['data']['items'] as List?) ?? [];
        final matchedIndices = <int>{};

        for (var newItem in newItems) {
          int? matchingIndex;
          for (int i = 0; i < allItems.length; i++) {
            if (matchedIndices.contains(i)) continue;
            final apiItem = allItems[i];
            final apiNotes = (apiItem['notes'] ?? '').toString().trim();
            if (apiItem['product_id'] == newItem.productId &&
                (apiItem['qty'] ?? 1) == newItem.quantity &&
                apiNotes == newItem.note.trim()) {
              matchingIndex = i;
              break;
            }
          }

          if (matchingIndex != null) {
            matchedIndices.add(matchingIndex);
            newItem.categoryName =
                allItems[matchingIndex]['category_name'] ?? 'Uncategorized';
          } else {
            newItem.categoryName = 'Uncategorized';
          }
        }
      } else {
        final responseData = updateResponse['data'];

        if (responseData['order'] != null &&
            responseData['order']['amounts'] != null) {
          final orderAmounts = responseData['order']['amounts'];
          updatedTotalAmount =
              (orderAmounts['grand_total'] as num?)?.toInt() ?? 0;
        } else if (responseData['amounts'] != null) {
          updatedTotalAmount =
              (responseData['amounts']['grand_total'] as num?)?.toInt() ??
              (responseData['amounts']['total'] as num?)?.toInt() ??
              0;
        } else if (responseData['grand_total'] != null) {
          updatedTotalAmount =
              double.tryParse(responseData['grand_total'].toString())
                  ?.toInt() ??
              0;
        } else if (responseData['total_amount'] != null) {
          updatedTotalAmount =
              (responseData['total_amount'] as num?)?.toInt() ?? 0;
        } else {
          updatedTotalAmount = _total.toInt();
        }
      }

      debugPrint('💰 Updated Total Amount: $updatedTotalAmount');

      // Print checker hanya jika status PROCESSING
      if (newItems.isNotEmpty && _orderDishStatus == 'PROCESSING') {
        await _printCheckerReceiptForNewItems(newItems, updateResponse);
      } else if (newItems.isNotEmpty && _orderDishStatus == 'PENDING') {
        debugPrint('⏭️ [AUTO PRINT] Skipped - order status is PENDING');
      }

      if (!mounted) return;

      setState(() => _isProcessing = false);
      Navigator.of(context).pop(); // close loading dialog

      // Add items mode: langsung kembali
      if (widget.isAddItemsMode) {
        if (!mounted) return;
        Navigator.pop(context, true);
        return;
      }

      String dialogTitle;
      String statusMessage;

      if (_orderDishStatus == 'PROCESSING') {
        dialogTitle = 'Transfer Meja Berhasil!';
        statusMessage =
            'Pesanan berhasil dipindahkan ke meja $_selectedTableNumber.';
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

      final shouldPay = await _showSuccessDialog(
        title: dialogTitle,
        statusMessage: statusMessage,
        totalAmount: updatedTotalAmount,
      );

      if (!mounted) return;

      if (shouldPay == true) {
        await _showPaymentDialog(updatedTotalAmount);
      } else {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        setState(() => _isProcessing = false);
        _snack(
          'Gagal mengupdate pesanan: ${e.toString()}',
          Colors.red,
          seconds: 5,
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // DIALOGS
  // ---------------------------------------------------------------------------

  Widget _infoRow(String label, String value, {Widget? valueWidget}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 15, color: Colors.black54),
        ),
        Flexible(
          child:
              valueWidget ??
              Text(
                value,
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
    );
  }

  Future<bool?> _showSuccessDialog({
    required String title,
    required String statusMessage,
    required int totalAmount,
  }) {
    final fmt = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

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
              Text(
                title,
                style: const TextStyle(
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
                    _infoRow('Meja:', _selectedTableNumber ?? '-'),
                    const SizedBox(height: 8),
                    _infoRow('Customer:', _customerNameController.text),
                    const SizedBox(height: 8),
                    _infoRow(
                      'Total:',
                      '',
                      valueWidget: Text(
                        fmt.format(totalAmount),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.green.shade700,
                        ),
                      ),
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

  Widget _buildPaymentMethodButton({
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

  Future<void> _showPaymentDialog(int totalAmount) async {
    String selectedMethod = 'Tunai';
    final amountController = TextEditingController(
      text: totalAmount.toString(),
    );
    final fmt = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    const cashOpt = _PayOpt('Tunai', 'Tunai', Icons.money, Colors.green);
    const otherOpts = <_PayOpt>[
      _PayOpt('Debit', 'Debit', Icons.credit_card, Colors.blue),
      _PayOpt('Credit', 'Credit', Icons.credit_score, Colors.orange),
      _PayOpt(
        'QRIS Sibayar',
        'QrisSibayar',
        Icons.qr_code_scanner,
        Colors.purple,
      ),
      _PayOpt('QRIS BCA', 'QrisBCA', Icons.qr_code_2, Colors.indigo),
      _PayOpt('Gopay', 'Gopay', Icons.account_balance_wallet, Colors.teal),
      _PayOpt('OVO', 'Ovo', Icons.wallet, Colors.deepPurple),
      _PayOpt('ShopeePay', 'ShopeePay', Icons.shopping_bag, Colors.deepOrange),
      _PayOpt('Transfer', 'Transfer', Icons.account_balance, Colors.blueGrey),
    ];

    final result = await showDialog<Map<String, dynamic>?>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500, maxHeight: 700),
          child: StatefulBuilder(
            builder: (context, setDialogState) {
              Widget optButton(_PayOpt o) => _buildPaymentMethodButton(
                method: o.label,
                icon: o.icon,
                color: o.color,
                isSelected: selectedMethod == o.value,
                onTap: () {
                  setDialogState(() {
                    selectedMethod = o.value;
                    if (o.value != 'Tunai' || amountController.text.isEmpty) {
                      amountController.text = totalAmount.toString();
                    }
                  });
                },
              );

              final rows = <Widget>[];
              for (int i = 0; i < otherOpts.length; i += 2) {
                rows.add(const SizedBox(height: 12));
                rows.add(
                  Row(
                    children: [
                      Expanded(child: optButton(otherOpts[i])),
                      const SizedBox(width: 12),
                      Expanded(
                        child: i + 1 < otherOpts.length
                            ? optButton(otherOpts[i + 1])
                            : const SizedBox(),
                      ),
                    ],
                  ),
                );
              }

              return Column(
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
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.green.shade50,
                                  Colors.green.shade100,
                                ],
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
                                  fmt.format(totalAmount),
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
                          optButton(cashOpt),
                          ...rows,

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
                                    onChanged: (_) => setDialogState(() {}),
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
                                        final ok = change >= 0;
                                        final c = ok
                                            ? Colors.green
                                            : Colors.red;
                                        return Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: c.shade50,
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            border: Border.all(
                                              color: c.shade300,
                                              width: 2,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                ok
                                                    ? Icons.check_circle
                                                    : Icons.warning,
                                                color: c.shade700,
                                                size: 24,
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      ok
                                                          ? 'Kembalian'
                                                          : 'Uang Kurang',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: c.shade700,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                    Text(
                                                      fmt.format(change.abs()),
                                                      style: TextStyle(
                                                        fontSize: 18,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color: c.shade700,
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
                    ),
                  ),

                  // Footer
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      border: Border(
                        top: BorderSide(color: Colors.grey.shade300),
                      ),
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
                              final amount = int.tryParse(
                                amountController.text,
                              );
                              if (amount == null || amount <= 0) {
                                _snack('Jumlah uang tidak valid', Colors.red);
                                return;
                              }
                              if (selectedMethod == 'Tunai' &&
                                  amount < totalAmount) {
                                _snack(
                                  'Jumlah uang kurang dari total',
                                  Colors.red,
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
              );
            },
          ),
        ),
      ),
    );

    amountController.dispose();

    if (result != null) {
      await _initiatePayment(result['method'], result['amount']);
    } else {
      if (!mounted) return;
      Navigator.pop(context, true);
    }
  }

  Future<void> _initiatePayment(String method, int amount) async {
    if (!mounted) return;
    final repository = context.read<OrderRepository>();

    try {
      await repository.initiatePayment(widget.orderId, method, amount);
      if (!mounted) return;

      if (method == 'Tunai') {
        int changeAmount = 0;
        try {
          final preview = await repository.previewPayment(widget.orderId, null);
          if (!mounted) return;
          final actualTotal =
              (preview['grand_total'] as num?)?.toInt() ?? amount;
          changeAmount = amount - actualTotal;
        } catch (e) {
          debugPrint('❌ Failed to get preview for change calculation: $e');
        }

        if (changeAmount > 0) {
          final fmt = NumberFormat.currency(
            locale: 'id_ID',
            symbol: 'Rp ',
            decimalDigits: 0,
          );
          _snack(
            'Pembayaran berhasil! Kembalian: ${fmt.format(changeAmount)}',
            Colors.green,
            seconds: 4,
          );
        } else {
          _snack('Pembayaran berhasil!', Colors.green);
        }
      } else {
        _snack('Pembayaran berhasil!', Colors.green);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _snack('Gagal memproses pembayaran: ${e.toString()}', Colors.red);
      Navigator.pop(context, true);
    }
  }

  // ---------------------------------------------------------------------------
  // BUILD
  // ---------------------------------------------------------------------------

  String _pageTitle(String locale) {
    if (widget.isAddItemsMode) {
      return AppLocalizations.get('add_items_title', locale);
    }
    if (_orderDishStatus == 'PROCESSING') {
      return AppLocalizations.get('transfer_table_title', locale);
    }
    return AppLocalizations.get('edit_order_title', locale);
  }

  String _submitLabel(String locale) {
    if (widget.isAddItemsMode) {
      return AppLocalizations.get('add_items_title', locale).toUpperCase();
    }
    if (_orderDishStatus == 'PROCESSING') {
      return AppLocalizations.get('transfer_table_title', locale).toUpperCase();
    }
    return AppLocalizations.get('save', locale).toUpperCase();
  }

  Widget _languageButton() {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, _) {
        return PopupMenuButton<String>(
          icon: const Icon(Icons.language),
          tooltip: 'Pilih Bahasa',
          onSelected: (String value) {
            final langCode = value == '中文 (Traditional)' ? 'zh' : 'id';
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
                children: [Text('🇨🇳'), SizedBox(width: 12), Text('繁體中文')],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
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
          builder: (context, lp, _) => Text(_pageTitle(lp.currentLanguage)),
        ),
        actions: [_languageButton()],
      ),
      body: MultiBlocListener(
        listeners: [
          BlocListener<ProductBloc, ProductState>(
            listener: (context, state) {
              if (state is ProductLoaded) _hydrateCart(state.products);
            },
          ),
          BlocListener<TaxBloc, TaxState>(
            listener: (context, state) {
              if (state is TaxLoaded) {
                setState(() {
                  _activeTaxes = state.taxRules
                      .map((t) => {'name': t.name, 'percentage': t.rate})
                      .toList();
                });
              }
            },
          ),
        ],
        child: Consumer<LanguageProvider>(
          builder: (context, languageProvider, _) {
            return Row(
              children: [
                // Produk (dikunci saat PROCESSING / transfer meja)
                Expanded(
                  flex: 2,
                  child: IgnorePointer(
                    ignoring: _isLocked,
                    child: Opacity(
                      opacity: _isLocked ? 0.5 : 1,
                      child: ProductsSection(
                        onAddToCart: _addToCart,
                        onRemoveFromCart: _removeFromCart,
                      ),
                    ),
                  ),
                ),
                // Daftar order
                Expanded(
                  flex: 2,
                  child: IgnorePointer(
                    ignoring: _isLocked,
                    child: Opacity(
                      opacity: _isLocked ? 0.5 : 1,
                      child: OrderListSection(
                        cart: _cart,
                        appliedPromo: _appliedPromo,
                        onAddToCart: _addToCart,
                        onRemoveFromCart: _removeFromCart,
                        onShowNoteDialog: _showNoteDialog,
                      ),
                    ),
                  ),
                ),
                // Detail / pembayaran (dikunci di mode tambah item)
                Expanded(
                  flex: 2,
                  child: IgnorePointer(
                    ignoring: widget.isAddItemsMode,
                    child: Opacity(
                      opacity: widget.isAddItemsMode ? 0.6 : 1,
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
                        isCreatingOrder: _isProcessing,
                        vouchers: _vouchers,
                        isLoadingVouchers: _isLoadingVouchers,
                        selectedVoucherCode: _selectedVoucherCode,
                        onOrderMethodChanged: (method) {
                          if (_isLocked) return;
                          setState(() => _orderMethod = method);
                        },
                        onValidatePromoCode: _validatePromoCode,
                        onRemovePromo: () {
                          if (_isLocked) return;
                          setState(() {
                            _appliedPromo = null;
                            _promoCodeController.clear();
                            _selectedVoucherCode = null;
                          });
                        },
                        onVoucherChanged: (code) {
                          if (_isLocked) return;
                          setState(() {
                            _selectedVoucherCode = code;
                            _promoCodeController.text = code ?? '';
                          });
                        },
                        onTableSearchChanged: (value) {
                          final match = _tables.where(
                            (t) => t.tableNumber == value,
                          );
                          setState(() {
                            _selectedTableNumber = value;
                            if (match.isNotEmpty) {
                              _selectedTableId = match.first.id;
                            }
                            _tableSearchController.text = value;
                          });
                        },
                        onCreateOrder: () {
                          if (!_isProcessing) _processPayment();
                        },
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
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
        child: Consumer<LanguageProvider>(
          builder: (context, lp, _) {
            final locale = lp.currentLanguage;
            return Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isProcessing
                        ? null
                        : () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: Colors.grey.shade400),
                    ),
                    child: Text(
                      AppLocalizations.get('cancel', locale).toUpperCase(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isProcessing ? null : _processPayment,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isProcessing
                          ? Colors.grey
                          : Colors.blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      disabledBackgroundColor: Colors.grey[400],
                      disabledForegroundColor: Colors.white,
                    ),
                    child: _isProcessing
                        ? const SizedBox(
                            height: 20,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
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
                        : Text(
                            _submitLabel(locale),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
