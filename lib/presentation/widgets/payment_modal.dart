import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/order/order_detail.dart';
import '../../data/repositories/voucher_repository.dart';
import '../../data/models/voucher/voucher_validation_response.dart';

/// Format angka ke Rupiah, contoh: 57750 -> "Rp 57.750"
String formatRp(num value, {bool withPrefix = true}) {
  final negative = value < 0;
  final digits = value.abs().round().toString();
  final buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  final text = buffer.toString();
  return '${negative ? '- ' : ''}${withPrefix ? 'Rp ' : ''}$text';
}

// ───────────────────────── Model Metode Pembayaran ─────────────────────────
class PaymentMethod {
  final String code;
  final String label;
  final IconData icon;
  final bool isCash; // butuh input uang diterima & kembalian
  final bool isFree; // complimentary: tagihan jadi 0

  const PaymentMethod(
    this.code,
    this.label,
    this.icon, {
    this.isCash = false,
    this.isFree = false,
  });
}

/// Daftar metode pembayaran. Sesuaikan `code` dengan kode yang dipakai API.
const kPaymentMethods = [
  PaymentMethod('cash', 'Cash', Icons.payments_outlined, isCash: true),
  PaymentMethod('qris', 'QRIS', Icons.qr_code_2),
  PaymentMethod(
    'complimentary',
    'Complimentary (Gratis)',
    Icons.card_giftcard,
    isFree: true,
  ),
  PaymentMethod('tranfer', 'Transfer', Icons.delivery_dining),
  PaymentMethod('ovo', 'OVO', Icons.delivery_dining),
  PaymentMethod('gofood', 'GoFood', Icons.delivery_dining),
  PaymentMethod('grabfood', 'GrabFood', Icons.delivery_dining),
  PaymentMethod('shopeefood', 'ShopeeFood', Icons.delivery_dining),
  PaymentMethod('kartu_kredit', 'Kartu Kredit', Icons.credit_card),
  PaymentMethod('debit', 'Debit', Icons.credit_card),
];

Future<void> showPaymentModal(
  BuildContext context, {
  required OrderDetail orderDetail,
  Future<void> Function(
    PaymentMethod method,
    double received,
    String? promoCode,
    double payable,
  )?
  onPay,
  void Function(
    PaymentMethod method,
    double amount,
    double received,
    double changeAmount,
  )?
  onPaymentSuccess,
  List<PaymentMethod> methods = kPaymentMethods,
  String? initialPromoCode,
  String? initialPromoName,
}) {
  return showDialog(
    context: context,
    barrierDismissible: true,
    builder: (_) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: PaymentModal(
          orderDetail: orderDetail,
          onPay: onPay,
          onPaymentSuccess: onPaymentSuccess,
          methods: methods,
          initialPromoCode: initialPromoCode,
          initialPromoName: initialPromoName,
        ),
      ),
    ),
  );
}

class PaymentModal extends StatefulWidget {
  final OrderDetail orderDetail;
  final Future<void> Function(
    PaymentMethod method,
    double received,
    String? promoCode,
    double payable,
  )?
  onPay;
  final void Function(
    PaymentMethod method,
    double amount,
    double received,
    double changeAmount,
  )?
  onPaymentSuccess;
  final List<PaymentMethod> methods;
  final String? initialPromoCode;
  final String? initialPromoName;

  const PaymentModal({
    super.key,
    required this.orderDetail,
    this.onPay,
    this.onPaymentSuccess,
    this.methods = kPaymentMethods,
    this.initialPromoCode,
    this.initialPromoName,
  });

  @override
  State<PaymentModal> createState() => _PaymentModalState();
}

class _PaymentModalState extends State<PaymentModal> {
  static const _green = Color(0xFF22C55E);
  static const _greenDark = Color(0xFF16A34A);
  static const _red = Color(0xFFDC2626);
  static const _quickAmounts = [50000, 100000, 200000, 500000];

  late final TextEditingController _receivedCtrl;
  bool _isLoadingPromos = false;
  bool _isValidatingPromo = false;
  List<dynamic> _availablePromos = [];
  dynamic _selectedPromo;
  String? _appliedPromoCode;
  String? _appliedPromoName;
  double _appliedPromoDiscount = 0;
  bool _isAutoAppliedPromo =
      false; // Track if promo was auto-applied (not manually selected)

  // Default Cash. Set ke null agar default "-- Pilih Metode Pembayaran --".
  PaymentMethod? _method;

  double get _subtotal => widget.orderDetail.baseAmount.toDouble();
  double get _discount =>
      (widget.orderDetail.discountAmount.toDouble() + _appliedPromoDiscount);
  double get _adjustment => widget.orderDetail.adjustmentAmount.toDouble();
  double get _serviceCharge {
    // Extract service charge from taxes
    double sc = 0;
    double scRate = 0;
    for (var tax in widget.orderDetail.taxes) {
      if (tax.name.toLowerCase().contains('service') ||
          tax.name.toLowerCase().contains('sc')) {
        sc += tax.amount.toDouble();
        scRate += tax.rate.toDouble();
      }
    }

    // If ANY discount exists, recalculate SC based on discounted base (LOCAL CALCULATION)
    if (_discount > 0 && scRate > 0) {
      final baseAfterDiscount = _subtotal - _discount;
      final recalculatedSc = baseAfterDiscount * (scRate / 100);
      debugPrint(
        '🔧 [SC RECALC] Original: $sc, Rate: $scRate%, Base before: $_subtotal, Discount: $_discount, Base after discount: $baseAfterDiscount, Recalculated: $recalculatedSc',
      );
      return recalculatedSc;
    }

    return sc;
  }

  double get _tax {
    // Extract only actual tax (excluding service charge)
    double tax = 0;
    double taxRate = 0;
    for (var tax_item in widget.orderDetail.taxes) {
      if (!tax_item.name.toLowerCase().contains('service') &&
          !tax_item.name.toLowerCase().contains('sc')) {
        tax += tax_item.amount.toDouble();
        taxRate += tax_item.rate.toDouble();
      }
    }

    // If ANY discount exists, recalculate tax based on discounted base + SC
    // Tax should be calculated on (base + SC), not just base
    if (_discount > 0 && taxRate > 0) {
      final baseAfterDiscount = _subtotal - _discount;
      // Tax is calculated on base + service charge
      final baseForTax = baseAfterDiscount + _serviceCharge;
      final recalculatedTax = baseForTax * (taxRate / 100);
      debugPrint(
        '🔧 [TAX RECALC] Original: $tax, Rate: $taxRate%, Base before discount: $_subtotal, Discount: $_discount, Base after discount: $baseAfterDiscount, SC: $_serviceCharge, Base for tax (after SC): $baseForTax, Recalculated: $recalculatedTax',
      );
      return recalculatedTax;
    }

    return tax;
  }

  /// Calculate total manually: Subtotal - Discount + Adjustment + ServiceCharge + Tax
  double get _calculatedTotal {
    return _subtotal - _discount + _adjustment + _serviceCharge + _tax;
  }

  /// Use calculated total for display
  /// When promo is applied locally, use calculated total (API hasn't updated yet)
  /// Otherwise use API total
  double get _total {
    final apiTotal = widget.orderDetail.totalAmount.toDouble();

    // If we have applied promo locally, use calculated total
    if (_appliedPromoDiscount > 0) {
      debugPrint(
        '💰 Using CALCULATED total (promo applied locally): $_calculatedTotal',
      );
      return _calculatedTotal;
    }

    // Otherwise use API total
    debugPrint(
      '💰 Total Calculation: Subtotal($_subtotal) - Discount($_discount) + Adj($_adjustment) + SC($_serviceCharge) + Tax($_tax) = Calculated($_calculatedTotal) vs API($apiTotal)',
    );
    return apiTotal > 0 ? apiTotal : _calculatedTotal;
  }

  // Extract voucher name from notes if exists
  String? get _voucherName {
    final notes = widget.orderDetail.notes;
    if (notes.contains('Voucher:')) {
      final match = RegExp(r'Voucher:\s*(\w+)').firstMatch(notes);
      return match?.group(1);
    }
    return null;
  }

  bool get _isCash => _method?.isCash ?? false;
  bool get _isFree => _method?.isFree ?? false;

  /// Nominal yang ditampilkan di button (0 jika complimentary).
  double get _payable => _isFree ? 0 : _total;

  /// Nominal yang dikirim ke API (selalu total, bahkan untuk complimentary).
  double get _amountToSend => _total;

  /// Cash: dari input. Non-tunai: nominal pas.
  double get _received => _isCash
      ? (double.tryParse(_receivedCtrl.text.replaceAll('.', '')) ?? 0)
      : _payable;

  double get _change => _received - _payable;

  @override
  void initState() {
    super.initState();
    _method = widget.methods.isNotEmpty ? widget.methods.first : null;
    _receivedCtrl = TextEditingController(
      text: formatRp(100000, withPrefix: false),
    );

    // If initialPromoCode is provided, mark it as applied
    if (widget.initialPromoCode != null &&
        widget.initialPromoCode!.isNotEmpty) {
      _appliedPromoCode = widget.initialPromoCode;
      _appliedPromoName = widget.initialPromoName ?? 'Diskon';
      _isAutoAppliedPromo = true;
      debugPrint(
        '✅ Payment Modal: initialPromoCode set to: ${widget.initialPromoCode}',
      );
    }

    // Also check if order has discount (split bill with voucher applied)
    final hasDiscount = widget.orderDetail.discountAmount > 0;
    if (hasDiscount && _appliedPromoCode == null) {
      _appliedPromoCode = 'VOUCHER_APPLIED';
      _appliedPromoName = 'Diskon Voucher';
      _isAutoAppliedPromo = true;
      debugPrint(
        '✅ Payment Modal: Voucher discount detected - Amount: ${widget.orderDetail.discountAmount}',
      );
    }

    // Load available promo codes after widget is mounted
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAvailablePromos();
    });
  }

  @override
  void dispose() {
    _receivedCtrl.dispose();
    super.dispose();
  }

  void _setReceived(num value) {
    setState(() {
      _receivedCtrl.text = formatRp(value, withPrefix: false);
    });
  }

  Future<void> _loadAvailablePromos() async {
    if (!mounted) return;
    setState(() => _isLoadingPromos = true);

    try {
      final voucherRepo = context.read<VoucherRepository>();

      debugPrint('📝 Loading available vouchers...');
      final vouchers = await voucherRepo.getVouchers();

      if (!mounted) return;

      debugPrint('📋 Loaded ${vouchers.length} vouchers');

      setState(() {
        _availablePromos = vouchers;
      });

      if (vouchers.isEmpty) {
        debugPrint('⚠️ No active vouchers available');
      }
    } catch (e) {
      debugPrint('❌ Error loading vouchers: $e');
      if (!mounted) return;

      // Show error to user
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error loading vouchers: $e'),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 3),
        ),
      );

      setState(() {
        _availablePromos = [];
      });
    } finally {
      if (mounted) {
        setState(() => _isLoadingPromos = false);
      }
    }
  }

  Future<void> _applySelectedPromo() async {
    if (_selectedPromo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih promo terlebih dahulu')),
      );
      return;
    }

    setState(() => _isValidatingPromo = true);

    try {
      final promoCode = _selectedPromo.code;
      final promoName = _selectedPromo.name;

      // Build cart data for validation
      final cartItems = widget.orderDetail.items.map((item) {
        return {
          'product_id': item.productId,
          'category_id': item.categoryId ?? '',
          'quantity': item.quantity,
          'price': item.unitPrice.toStringAsFixed(2),
        };
      }).toList();

      final cartData = {
        'subtotal': widget.orderDetail.baseAmount,
        'items': cartItems,
      };

      debugPrint('📡 Validating voucher: $promoCode');
      debugPrint('📋 Cart data: $cartData');

      // Validate voucher with API
      final voucherRepo = context.read<VoucherRepository>();
      final response = await voucherRepo.validateVoucher(
        code: promoCode,
        cart: cartData,
      );

      if (!mounted) return;

      if (response.success && response.data != null) {
        final discount = (response.data!.discount as num).toDouble();
        final finalTotal = (response.data!.finalTotal as num).toDouble();
        final applicableItems = response.data!.applicableItemsCount;

        debugPrint('✅ Voucher validated successfully');
        debugPrint('💰 Discount: $discount');
        debugPrint('💰 Applicable items: $applicableItems');
        debugPrint('💰 Final total: $finalTotal');

        setState(() {
          _appliedPromoCode = promoCode;
          _appliedPromoName = promoName;
          _appliedPromoDiscount = discount;
          _isAutoAppliedPromo = false; // User manually selected promo
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Promo "$promoName" berhasil diterapkan!\n'
              'Potongan: ${formatRp(discount)}\n'
              'Item yang berlaku: $applicableItems',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );

        // Extra debug after setState completes
        WidgetsBinding.instance.addPostFrameCallback((_) {
          debugPrint(
            '📋 [AFTER REBUILD] _total: $_total, _payable: $_payable, _appliedPromoDiscount: $_appliedPromoDiscount',
          );
        });
      } else {
        throw Exception(response.message);
      }
    } catch (e) {
      debugPrint('❌ Error validating voucher: $e');
      if (!mounted) return;
      setState(() {
        _appliedPromoCode = null;
        _appliedPromoName = null;
        _appliedPromoDiscount = 0;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isValidatingPromo = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final canPay = _method != null && (_isCash ? _received >= _payable : true);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context),
          const SizedBox(height: 16),
          // Main content in ROW: left side (invoice) | right side (payment)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // LEFT SIDE: Bill only
              Expanded(child: _buildBillBox()),
              const SizedBox(width: 20),
              // RIGHT SIDE: Payment method, Promo, Payment input & Buttons
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildPaymentMethod(),
                    const SizedBox(height: 14),
                    _buildPromoSection(),
                    const SizedBox(height: 14),
                    if (_isCash) ...[
                      _buildReceivedInput(),
                      const SizedBox(height: 12),
                      _buildChangeBox(),
                      const SizedBox(height: 14),
                      _buildQuickAmounts(),
                    ] else if (_method != null) ...[
                      _buildNonCashInfo(),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Divider(height: 1),
          const SizedBox(height: 14),
          _buildActions(context, canPay),
        ],
      ),
    );
  }

  // ───────────────────────── Header ─────────────────────────
  Widget _buildHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'Pembayaran',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        InkWell(
          onTap: () => Navigator.of(context).pop(),
          borderRadius: BorderRadius.circular(20),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(Icons.close, size: 20, color: Colors.black54),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── Rincian Tagihan ─────────────────────────
  Widget _buildBillBox() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        border: Border.all(color: const Color(0xFFFBBF24)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RINCIAN TAGIHAN',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: Color(0xFF92400E),
            ),
          ),
          const SizedBox(height: 10),
          _billRow('Subtotal', formatRp(_subtotal)),
          _billRow(
            'Diskon',
            _discount > 0 ? '- ${formatRp(_discount)}' : 'Rp 0',
            valueColor: _discount > 0 ? _red : Colors.grey,
          ),
          _billRow('Service Charge (5%)', formatRp(_serviceCharge)),
          _billRow('Pajak/PB1 (10%)', formatRp(_tax)),
          if (_adjustment != 0)
            _billRow(
              'Penyesuaian',
              _adjustment > 0
                  ? formatRp(_adjustment)
                  : '- ${formatRp(_adjustment.abs())}',
              valueColor: _adjustment > 0 ? _greenDark : _red,
            ),
          if (_isFree)
            _billRow(
              'Complimentary',
              '- ${formatRp(_total)}',
              valueColor: _red,
            ),
          // Show applied promo/discount as a ROW inside bill box
          if (_appliedPromoCode != null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, thickness: 1, color: Color(0xFFFBBF24)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          Icons.check,
                          size: 14,
                          color: _isAutoAppliedPromo
                              ? const Color(0xFF92400E)
                              : _greenDark,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _isAutoAppliedPromo
                              ? 'Diskon kode booking'
                              : 'Promo diterapkan',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _isAutoAppliedPromo
                                ? const Color(0xFF92400E)
                                : _greenDark,
                          ),
                        ),
                        if (_appliedPromoName != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _isAutoAppliedPromo
                                  ? const Color(0xFF92400E)
                                  : _greenDark,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              'Voucher $_appliedPromoName',
                              style: const TextStyle(
                                fontSize: 8,
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    formatRp(
                      _appliedPromoDiscount > 0
                          ? _appliedPromoDiscount
                          : (_discount),
                    ),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: _red,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, thickness: 1, color: Color(0xFFFBBF24)),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'TOTAL',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
              ),
              Text(
                formatRp(_total),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _billRow(
    String label,
    String value, {
    Color? valueColor,
    String? badge,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Text(label, style: const TextStyle(fontSize: 12)),
              if (badge != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDBEAFE),
                    border: Border.all(color: const Color(0xFF93C5FD)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      fontSize: 8,
                      color: Color(0xFF1D4ED8),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── Metode Pembayaran ─────────────────────────
  Widget _buildPaymentMethod() {
    final borderColor = _method == null ? _red : const Color(0xFF3B82F6);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Metode Pembayaran', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        InputDecorator(
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 4,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: borderColor),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: borderColor),
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<PaymentMethod>(
              value: _method,
              isExpanded: true,
              dropdownColor: Colors.white,
              icon: const Icon(Icons.keyboard_arrow_down),
              hint: const Text(
                '-- Pilih Metode Pembayaran --',
                style: TextStyle(fontSize: 13),
              ),
              items: widget.methods
                  .map(
                    (m) => DropdownMenuItem<PaymentMethod>(
                      value: m,
                      child: Row(
                        children: [
                          Icon(m.icon, size: 18, color: Colors.black54),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              m.label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (m) => setState(() => _method = m),
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── Kode Promo ─────────────────────────
  Widget _buildPromoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Kode Promo', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        if (_appliedPromoCode == null)
          // Dropdown to select promo
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_isLoadingPromos)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F4F6),
                    border: Border.all(color: const Color(0xFFD1D5DB)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 8),
                      Text('Memuat promo tersedia...'),
                    ],
                  ),
                )
              else if (_availablePromos.isEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    border: Border.all(color: const Color(0xFFFBBF24)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info, size: 14, color: Color(0xFF92400E)),
                      SizedBox(width: 8),
                      Text(
                        'Promo tidak tersedia. Gunakan kode booking untuk diskon.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ],
                  ),
                )
              else
                // Show dropdown when promos available
                InputDecorator(
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<dynamic>(
                      value: _selectedPromo,
                      isExpanded: true,
                      dropdownColor: Colors.white,
                      icon: const Icon(Icons.keyboard_arrow_down),
                      hint: const Text(
                        '-- Pilih Promo --',
                        style: TextStyle(fontSize: 13),
                      ),
                      items: _availablePromos
                          .map(
                            (promo) => DropdownMenuItem<dynamic>(
                              value: promo,
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.local_offer,
                                    size: 16,
                                    color: Color(0xFF16A34A),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          promo.name,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.black87,
                                          ),
                                        ),
                                        Text(
                                          promo.code,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: Colors.black54,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _isValidatingPromo
                          ? null
                          : (promo) => setState(() => _selectedPromo = promo),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              SizedBox(
                height: 40,
                child: ElevatedButton(
                  onPressed: (_selectedPromo == null || _isValidatingPromo)
                      ? null
                      : _applySelectedPromo,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF22C55E),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFFBBF7D0),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  child: _isValidatingPromo
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : const Text(
                          'Pakai',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          )
        else
        // Show ONLY ONE discount/promo section
        if (_appliedPromoCode != null) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _isAutoAppliedPromo
                  ? const Color(0xFFFEF3C7)
                  : Colors.green[50],
              border: Border.all(
                color: _isAutoAppliedPromo
                    ? const Color(0xFFFBBF24)
                    : Colors.green[200]!,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.check,
                            size: 14,
                            color: _isAutoAppliedPromo
                                ? const Color(0xFF92400E)
                                : _greenDark,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _isAutoAppliedPromo
                                ? 'Diskon kode booking'
                                : 'Promo berhasil diterapkan',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _isAutoAppliedPromo
                                  ? const Color(0xFF92400E)
                                  : _greenDark,
                            ),
                          ),
                          if (_appliedPromoName != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _isAutoAppliedPromo
                                    ? const Color(0xFF92400E)
                                    : _greenDark,
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                'Voucher $_appliedPromoName',
                                style: const TextStyle(
                                  fontSize: 8,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      formatRp(
                        _appliedPromoDiscount > 0
                            ? _appliedPromoDiscount
                            : (_discount),
                      ),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _red,
                      ),
                    ),
                  ],
                ),
                if (!_isAutoAppliedPromo) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => setState(() {
                      _appliedPromoCode = null;
                      _appliedPromoName = null;
                      _appliedPromoDiscount = 0;
                      _selectedPromo = null;
                      _isAutoAppliedPromo = false;
                    }),
                    icon: const Icon(Icons.close, size: 14),
                    label: const Text(
                      'Hapus Promo',
                      style: TextStyle(fontSize: 10),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _red,
                      side: const BorderSide(color: _red),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ───────────────────────── Uang Diterima (Cash) ─────────────────────────
  Widget _buildReceivedInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Uang Diterima', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        TextField(
          controller: _receivedCtrl,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            _ThousandsFormatter(),
          ],
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            prefixText: 'Rp  ',
            prefixStyle: const TextStyle(fontSize: 13, color: Colors.black87),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Color(0xFFD1D5DB)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: _green, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────── Kembalian (Cash) ─────────────────────────
  Widget _buildChangeBox() {
    final enough = _change >= 0;
    final color = enough ? _greenDark : _red;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: enough ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
        border: Border.all(color: enough ? _green : _red),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            enough ? 'Kembali:' : 'Kurang:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
          Text(
            formatRp(_change.abs()),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────── Nominal Cepat (Cash) ─────────────────────────
  Widget _buildQuickAmounts() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Nominal Cepat:', style: TextStyle(fontSize: 11)),
        const SizedBox(height: 6),
        Row(
          children: [
            for (int i = 0; i < _quickAmounts.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: SizedBox(
                  height: 32,
                  child: OutlinedButton(
                    onPressed: () => _setReceived(_quickAmounts[i]),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.black87,
                      side: const BorderSide(color: Color(0xFFD1D5DB)),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    child: Text(
                      formatRp(_quickAmounts[i]),
                      style: const TextStyle(fontSize: 9),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  // ───────────────────────── Info Non-Tunai ─────────────────────────
  Widget _buildNonCashInfo() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        _isFree
            ? 'Pesanan ditandai gratis (complimentary).'
            : 'Pembayaran non-tunai, nominal sesuai total tagihan.',
        style: const TextStyle(fontSize: 11),
      ),
    );
  }

  // ───────────────────────── Aksi ─────────────────────────
  Widget _buildActions(BuildContext context, bool canPay) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 44,
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.black87,
                backgroundColor: const Color(0xFFF3F4F6),
                side: const BorderSide(color: Color(0xFFD1D5DB)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Kembali', style: TextStyle(fontSize: 13)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: SizedBox(
            height: 44,
            child: ElevatedButton(
              onPressed: canPay
                  ? () async {
                      try {
                        // Log values BEFORE sending
                        debugPrint(
                          '🔵 [PAYMENT BUTTON CLICKED] _total: $_total, _payable: $_payable, _amountToSend: $_amountToSend, _appliedPromoDiscount: $_appliedPromoDiscount, _appliedPromoCode: $_appliedPromoCode',
                        );

                        // Call onPay and WAIT for it to complete
                        // Send _amountToSend (actual amount) instead of _payable (display amount)
                        // Only send promo code if it was NEWLY selected (not auto-applied from order)
                        final promoCodeToSend = _isAutoAppliedPromo
                            ? null
                            : _appliedPromoCode;

                        await widget.onPay?.call(
                          _method!,
                          _received,
                          promoCodeToSend,
                          _amountToSend,
                        );

                        debugPrint(
                          '✅ [PAYMENT SENT] Sent _amountToSend: $_amountToSend to API',
                        );

                        // Only trigger success callback after onPay succeeds
                        widget.onPaymentSuccess?.call(
                          _method!,
                          _amountToSend,
                          _received,
                          _change,
                        );

                        Navigator.of(context).pop();
                      } catch (e) {
                        // Error is handled by the onPay handler
                        debugPrint('❌ Payment error in modal: $e');
                      }
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFBBF7D0),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                'Bayar ${formatRp(_amountToSend)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Menambahkan pemisah ribuan "." saat mengetik.
class _ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) return newValue;
    final formatted = formatRp(int.parse(newValue.text), withPrefix: false);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
