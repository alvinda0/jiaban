import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';

import '../../data/models/order/order_detail.dart';
import '../../data/models/order/split_bill_model.dart';
import '../../data/repositories/order_repository.dart';
import '../../data/repositories/printer_repository.dart';
import '../../data/repositories/store_repository.dart';
import '../../data/repositories/voucher_repository.dart';
import '../../data/models/printer/printer_config.dart';
import '../../core/services/receipt_formatter.dart';
import '../../core/network/dio_client.dart';
import 'payment_modal.dart' as payment_modal;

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

enum SplitMode { nominal, item }

class SplitBillDialog extends StatefulWidget {
  final OrderDetail orderDetail;
  final OrderRepository repository;

  /// Nomor invoice yang tampil di bawah judul (mis. INV-20261107-0001).
  final String? invoiceNumber;

  /// Total diskon order (Rp). Isi dari data order Anda.
  final num discountAmount;

  /// Service charge (0.05 = 5%) dan PB1 (0.10 = 10%).
  final double serviceChargeRate;
  final double taxRate;

  /// Existing splits if order is already split (for edit mode)
  final List<SplitBillModel>? existingSplits;

  const SplitBillDialog({
    super.key,
    required this.orderDetail,
    required this.repository,
    this.invoiceNumber,
    this.discountAmount = 0,
    this.serviceChargeRate = 0.05,
    this.taxRate = 0.10,
    this.existingSplits,
  });

  @override
  State<SplitBillDialog> createState() => _SplitBillDialogState();
}

class _Bill {
  String name;
  final TextEditingController nominalCtrl = TextEditingController();

  /// orderDetailId -> quantity (dipakai di mode Per Item)
  final Map<String, int> qty = {};

  _Bill(this.name);

  int get nominal => int.tryParse(nominalCtrl.text) ?? 0;

  void dispose() => nominalCtrl.dispose();
}

class _Calc {
  final int subtotal;
  final int discount;
  final int sc;
  final int pb1;
  final int total;
  const _Calc(this.subtotal, this.discount, this.sc, this.pb1, this.total);
}

class _SplitBillDialogState extends State<SplitBillDialog> {
  // ---------- Palet warna ----------
  static const _bg = Color(0xFFF4F5F7);
  static const _ink = Color(0xFF111827);
  static const _muted = Color(0xFF6B7280);
  static const _line = Color(0xFFE5E7EB);
  static const _success = Color(0xFF059669);
  static const _danger = Color(0xFFDC2626);
  static const _warning = Color(0xFFD97706);

  static const _billColors = <Color>[
    Color(0xFF2563EB),
    Color(0xFF059669),
    Color(0xFFD97706),
    Color(0xFF7C3AED),
    Color(0xFFDB2777),
    Color(0xFF0891B2),
  ];

  Color _billColor(int index) => _billColors[index % _billColors.length];

  Color _tint(Color c, [int alpha = 22]) =>
      Color.alphaBlend(c.withAlpha(alpha), Colors.white);

  SplitMode _mode = SplitMode.nominal;
  final List<_Bill> _bills = [];
  bool _isSaving = false;
  bool _isEditMode = false; // Start with view mode if existingSplits exist

  // Store last payment details for printing receipt
  double? _lastTenderedAmount;
  double? _lastChangeAmount;

  // ---------- Perhitungan order ----------

  int get _orderSubtotal {
    final consolidatedItems = _getConsolidatedItems();
    return consolidatedItems.fold<int>(
      0,
      (sum, i) => sum + (i.quantity.toInt() * i.unitPrice.toInt()),
    );
  }

  int get _discount => widget.discountAmount.toInt();

  int get _afterDiscount {
    final result = _orderSubtotal - _discount;
    return result < 0 ? 0 : result; // Prevent negative discount
  }

  double get _discountRatio =>
      _orderSubtotal > 0 ? _afterDiscount / _orderSubtotal : 1;

  double get _factor {
    final result = (1 + widget.serviceChargeRate) * (1 + widget.taxRate);
    return result.isFinite && result > 0 ? result : 1; // Prevent invalid factor
  }

  int get _grandTotal {
    if (_afterDiscount <= 0) return 0; // Prevent Infinity
    final result = (_afterDiscount * _factor).toDouble();
    return result.isFinite ? result.round() : 0;
  }

  int get _billsTotal => _bills.fold<int>(0, (s, b) => s + _calc(b).total);

  _Calc _calc(_Bill bill) {
    if (_mode == SplitMode.nominal) {
      // Per Nominal: user input total akhir, kita reverse calculate
      // Total = (Subtotal - Diskon + SC + Tax)
      // Total = ((Subtotal - Diskon) * (1 + SC_rate)) * (1 + Tax_rate)

      debugPrint('🔍 _calc nominal mode for bill "${bill.name}"');
      debugPrint('   _grandTotal: $_grandTotal, _factor: $_factor');

      // Guard against invalid grandTotal
      if (_grandTotal <= 0 || !_grandTotal.isFinite) {
        debugPrint('⚠️ Invalid grandTotal, returning zero calc');
        return _Calc(0, 0, 0, 0, bill.nominal);
      }

      // Hitung berapa porsi bill ini dari grand total
      final billRatio = bill.nominal / _grandTotal;
      debugPrint('   billRatio: $billRatio');

      if (!billRatio.isFinite || billRatio < 0 || billRatio > 1.5) {
        debugPrint('⚠️ Invalid billRatio: $billRatio');
        return _Calc(0, 0, 0, 0, bill.nominal);
      }

      // Hitung diskon proporsional
      final billDiscount = (_discount * billRatio).round();

      // Subtotal sebelum diskon (reverse dari nominal)
      final subtotalAfterDiscount = bill.nominal / _factor;
      final rawSubtotal = (_orderSubtotal * billRatio).round();

      debugPrint(
        '   billDiscount: $billDiscount, subtotalAfterDiscount: $subtotalAfterDiscount',
      );

      // SC dan Tax
      final sc = (subtotalAfterDiscount * widget.serviceChargeRate).round();
      final pb1 = ((subtotalAfterDiscount + sc) * widget.taxRate).round();

      // Ensure values are finite
      return _Calc(
        rawSubtotal,
        billDiscount,
        sc.isFinite ? sc : 0,
        pb1.isFinite ? pb1 : 0,
        bill.nominal,
      );
    }

    // Per Item: hitung subtotal raw dari items
    int rawSubtotal = 0;
    final consolidatedItems = _getConsolidatedItems();

    debugPrint('🔍 Calculating bill "${bill.name}" (Per Item mode)');
    debugPrint('   bill.qty map: ${bill.qty}');
    debugPrint('   consolidated items: ${consolidatedItems.length}');

    for (final item in consolidatedItems) {
      final itemId = item.id.toString();
      final qty = bill.qty[itemId] ?? 0;
      final itemSubtotal = qty * item.unitPrice.toInt();

      debugPrint(
        '   - Item ${item.productName} (id=$itemId): qty=$qty, unitPrice=${item.unitPrice}, subtotal=$itemSubtotal',
      );

      rawSubtotal += itemSubtotal;
    }

    debugPrint('   -> rawSubtotal: $rawSubtotal');
    debugPrint('   -> _orderSubtotal: $_orderSubtotal, _discount: $_discount');

    // Guard against division by zero
    int billDiscount = 0;
    if (_orderSubtotal > 0 && rawSubtotal > 0) {
      final discountVal = (rawSubtotal / _orderSubtotal * _discount);
      billDiscount = discountVal.isFinite ? discountVal.round() : 0;
      debugPrint(
        '   -> discountVal: $discountVal, billDiscount: $billDiscount',
      );
    } else {
      debugPrint('   -> _orderSubtotal or rawSubtotal is 0, no discount');
    }

    // Subtotal setelah diskon
    final subtotalAfterDiscount = (rawSubtotal - billDiscount).abs();

    // Hitung SC dan Tax - ensure non-negative
    final sc = subtotalAfterDiscount > 0
        ? (subtotalAfterDiscount * widget.serviceChargeRate).round()
        : 0;
    final pb1 = subtotalAfterDiscount > 0
        ? ((subtotalAfterDiscount + sc) * widget.taxRate).round()
        : 0;
    final total = subtotalAfterDiscount + sc + pb1;

    debugPrint(
      '   -> discount: $billDiscount, SC: $sc, PB1: $pb1, total: $total',
    );

    // Final guard: ensure all values are valid integers
    if (!total.isFinite || total < 0) {
      debugPrint('❌ Invalid total calculated: $total');
      return _Calc(rawSubtotal, billDiscount, sc, pb1, total.abs());
    }

    return _Calc(rawSubtotal, billDiscount, sc, pb1, total);
  }

  int _distributed(String itemId) =>
      _bills.fold<int>(0, (s, b) => s + (b.qty[itemId] ?? 0));

  int _undistributedItemCount() {
    int count = 0;
    final consolidatedItems = _getConsolidatedItems();
    for (final item in consolidatedItems) {
      if (_distributed(item.id.toString()) != item.quantity.toInt()) count++;
    }
    return count;
  }

  /// Get consolidated items - merge items with same product and variants
  List<OrderDetailItem> _getConsolidatedItems() {
    final Map<String, OrderDetailItem> consolidatedMap = {};

    for (final item in widget.orderDetail.items) {
      // Create a key based on product + variants
      final variantKey = item.variants != null && item.variants!.isNotEmpty
          ? item.variants!
                .map((v) => '${v.groupName}:${v.optionName}')
                .join('|')
          : '';
      final key = '${item.id}|$variantKey';

      if (consolidatedMap.containsKey(key)) {
        // Merge: add quantity to existing item
        final existing = consolidatedMap[key]!;
        consolidatedMap[key] = OrderDetailItem(
          id: existing.id,
          productId: existing.productId,
          productName: existing.productName,
          categoryId: existing.categoryId,
          categoryName: existing.categoryName,
          quantity: existing.quantity + item.quantity,
          unitPrice: existing.unitPrice,
          totalPrice: existing.totalPrice + item.totalPrice,
          hpp: existing.hpp,
          note: existing.note,
          imageUrl: existing.imageUrl,
          status: existing.status,
          cancelReason: existing.cancelReason,
          cancelledAt: existing.cancelledAt,
          mergedFromOrderNumber: existing.mergedFromOrderNumber,
          variants: existing.variants,
        );
      } else {
        // Add new item to map
        consolidatedMap[key] = item;
      }
    }

    return consolidatedMap.values.toList();
  }

  // ---------- Lifecycle ----------

  @override
  void initState() {
    super.initState();

    // Load existing splits if available
    if (widget.existingSplits != null && widget.existingSplits!.isNotEmpty) {
      debugPrint(
        '🔵 Split Dialog: Loading existing ${widget.existingSplits!.length} splits - START IN READ MODE',
      );
      _loadExistingSplits();
      _isEditMode = false; // Start in view mode
    } else {
      // No existing splits - go directly to edit mode
      debugPrint('🟢 Split Dialog: No existing splits - START IN CREATE MODE');
      _bills.add(_Bill('Bill 1'));
      _bills.add(_Bill('Bill 2'));
      _isEditMode = true;
    }

    debugPrint(
      '📊 Split Dialog: _isEditMode = $_isEditMode, _hasExistingSplits = ${widget.existingSplits != null && widget.existingSplits!.isNotEmpty}',
    );
  }

  void _loadExistingSplits() {
    // Clear any existing bills
    _bills.clear();

    // Determine split mode based on first split with items
    // If any split has items → it's Per Item mode
    // If all splits have no items → it's Per Amount mode
    bool hasItems = false;
    for (final split in widget.existingSplits!) {
      if (split.items.isNotEmpty) {
        hasItems = true;
        break;
      }
    }

    _mode = hasItems ? SplitMode.item : SplitMode.nominal;
    debugPrint('🔍 Detected split mode: $_mode (hasItems=$hasItems)');

    for (int i = 0; i < widget.existingSplits!.length; i++) {
      final split = widget.existingSplits![i];
      final bill = _Bill(split.name.isNotEmpty ? split.name : 'Bill ${i + 1}');

      // Load items for this bill (Per Item mode)
      debugPrint(
        '📌 Loading split bill "${bill.name}" with ${split.items.length} items',
      );
      for (final item in split.items) {
        debugPrint(
          '   - orderDetailId: ${item.orderDetailId}, qty: ${item.quantity}',
        );
        bill.qty[item.orderDetailId] = item.quantity;
      }

      // Load nominal amount for Per Nominal mode
      // Use amount (grand_total) which includes SC and tax
      bill.nominalCtrl.text = split.amount.toString();

      _bills.add(bill);
    }

    debugPrint(
      '✅ Loaded ${_bills.length} bills from existing splits (mode=$_mode)',
    );
    debugPrint('📊 Bills data:');
    for (int i = 0; i < _bills.length; i++) {
      final bill = _bills[i];
      debugPrint('   Bill ${i + 1}: ${bill.name}');
      debugPrint('      Nominal: Rp ${bill.nominalCtrl.text}');
      debugPrint('      Items qty map: ${bill.qty}');
    }
  }

  void _enterEditMode() {
    setState(() {
      _isEditMode = true;
    });
  }

  @override
  void dispose() {
    for (final b in _bills) {
      b.dispose();
    }
    super.dispose();
  }

  // ---------- Actions ----------

  void _addBill() {
    setState(() => _bills.add(_Bill('Bill ${_bills.length + 1}')));
  }

  void _removeBill(int index) {
    if (_bills.length <= 2) return;
    setState(() {
      _bills[index].dispose();
      _bills.removeAt(index);
    });
  }

  void _snack(String message, {Color? color}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Future<void> _showPaymentForBill(SplitBillModel split) async {
    try {
      // Get promo code from order if exists
      final promoCode = widget.orderDetail.promoCode;

      // Determine which items to use based on split mode
      late final List<OrderDetailItem> itemsForValidation;
      late final String?
      applicablePromoCode; // Will be null if promo not applicable to this split

      if (_mode == SplitMode.item) {
        // Per Item mode: Filter to only items in this split bill
        final splitItemIds = split.items
            .map((item) => item.orderDetailId)
            .toSet();
        itemsForValidation = widget.orderDetail.items
            .where((item) => splitItemIds.contains(item.id))
            .toList();

        debugPrint(
          '📦 Split "${split.name}" (Per Item mode) contains ${itemsForValidation.length} items',
        );
        for (final item in itemsForValidation) {
          debugPrint('   - ${item.productName} (ID: ${item.id})');
        }

        // For Per Item mode: Check if promo is applicable to this split
        // Only use promo if this split has items with matching category/product scope
        if (promoCode != null && promoCode.isNotEmpty) {
          // Promo code will be validated by payment modal with filtered items
          // If split has NO items matching promo scope, promo will return 0 discount
          applicablePromoCode = promoCode;
          debugPrint(
            '✅ Promo code "$promoCode" will be validated for this split',
          );
        } else {
          applicablePromoCode = null;
        }
      } else {
        // Per Amount (Nominal) mode: Use ALL items from order
        itemsForValidation = widget.orderDetail.items;
        applicablePromoCode =
            promoCode; // Use promo for all splits in nominal mode

        debugPrint(
          '💰 Split "${split.name}" (Per Amount mode) using all ${itemsForValidation.length} items',
        );
        for (final item in itemsForValidation) {
          debugPrint('   - ${item.productName} (ID: ${item.id})');
        }
      }

      // Create a temporary OrderDetail with split bill amount and filtered items
      final billOrderDetail = OrderDetail(
        id: widget.orderDetail.id,
        orderNumber: widget.orderDetail.orderNumber,
        storeId: widget.orderDetail.storeId,
        storeName: widget.orderDetail.storeName,
        customerName: widget.orderDetail.customerName,
        customerPhone: widget.orderDetail.customerPhone,
        tableNumber: widget.orderDetail.tableNumber,
        orderMethod: widget.orderDetail.orderMethod,
        status: widget.orderDetail.status,
        dishStatus: widget.orderDetail.dishStatus,
        baseAmount: split.subtotal.toInt(), // Use split's subtotal
        discountRate: 0, // No recalculation needed
        discountAmount: split.discountAmount.toInt(), // Discount from split
        taxRate: 0, // No recalculation needed
        taxAmount: split.serviceChargeAmount.toInt() + split.taxAmount.toInt(),
        // ✅ FIX: Populate taxes array for payment modal to calculate SC and Tax correctly
        taxes: [
          TaxItem(
            name: 'SC',
            rate:
                widget.serviceChargeRate *
                100, // Convert to percentage (e.g., 0.05 -> 5)
            amount: split.serviceChargeAmount.toInt(),
          ),
          TaxItem(
            name: 'PB1',
            rate:
                widget.taxRate *
                100, // Convert to percentage (e.g., 0.10 -> 10)
            amount: split.taxAmount.toInt(),
          ),
        ],
        adjustmentAmount: 0, // No adjustment for split bills
        totalAmount: split.amount.toInt(), // This is what we pay
        notes: 'Split Bill: ${split.name}',
        promoCode:
            applicablePromoCode ?? '', // ✅ Use applicable promo code or empty
        referralCode: widget.orderDetail.referralCode,
        commissionStatus: widget.orderDetail.commissionStatus,
        createdAt: widget.orderDetail.createdAt,
        items: itemsForValidation, // ✅ Items based on split mode
        paymentMethods: [],
      );

      await payment_modal.showPaymentModal(
        context,
        orderDetail: billOrderDetail,
        initialPromoCode: applicablePromoCode, // ✅ Pass applicable promo code
        onPay: (method, received, promoCode, payable) async {
          await _processBillPayment(
            split,
            method,
            received,
            promoCode,
            payable,
          );
        },
        onPaymentSuccess: (method, amount, received, changeAmount) async {
          debugPrint('✅ Payment success callback triggered');

          try {
            // ✅ FETCH UPDATED BILL DATA FROM API BEFORE PRINTING
            debugPrint('🔄 Fetching updated bill data from API...');
            final detailResponse = await widget.repository.getOrderDetail(
              widget.orderDetail.id,
            );

            if (detailResponse['success'] == true &&
                detailResponse['data'] != null) {
              final data = detailResponse['data'] as Map<String, dynamic>;
              final bills = data['bills'] as List<dynamic>?;

              if (bills != null && bills.isNotEmpty) {
                // Find the updated bill data
                final updatedBillData = bills.firstWhere(
                  (b) => b['id'] == split.id,
                  orElse: () => null,
                );

                if (updatedBillData != null) {
                  debugPrint('✅ Found updated bill data from API');

                  // Parse updated amounts
                  int parseAmount(dynamic value) {
                    if (value == null) return 0;
                    if (value is num) return value.toInt();
                    if (value is String) {
                      final doubleValue = double.tryParse(value);
                      return doubleValue?.toInt() ?? 0;
                    }
                    return 0;
                  }

                  // Create updated split model with fresh data from API
                  final updatedSplit = SplitBillModel(
                    id: updatedBillData['id'] ?? split.id,
                    name: updatedBillData['label'] ?? split.name,
                    status: updatedBillData['status'] ?? split.status,
                    subtotal: parseAmount(updatedBillData['subtotal']),
                    discountAmount: parseAmount(
                      updatedBillData['discount_total'],
                    ),
                    serviceChargeAmount: parseAmount(
                      updatedBillData['service_charge_total'],
                    ),
                    taxAmount: parseAmount(updatedBillData['tax_total']),
                    amount: parseAmount(updatedBillData['grand_total']),
                    paidAmount: parseAmount(updatedBillData['paid_total']),
                    complimentary: split.complimentary,
                    notes: split.notes,
                    items: split.items, // Keep existing items
                    payments: split.payments, // Keep existing payments
                  );

                  debugPrint('💰 Updated bill amounts from API:');
                  debugPrint('   Subtotal: ${updatedSplit.subtotal}');
                  debugPrint('   Discount: ${updatedSplit.discountAmount}');
                  debugPrint('   SC: ${updatedSplit.serviceChargeAmount}');
                  debugPrint('   Tax: ${updatedSplit.taxAmount}');
                  debugPrint('   Total: ${updatedSplit.amount}');

                  // Print receipt with UPDATED data
                  await _printReceiptForBill(
                    updatedSplit,
                    method,
                    tenderedAmount: received,
                    changeAmount: changeAmount,
                  );
                } else {
                  debugPrint(
                    '⚠️ Bill not found in API response, using original data',
                  );
                  await _printReceiptForBill(
                    split,
                    method,
                    tenderedAmount: received,
                    changeAmount: changeAmount,
                  );
                }
              } else {
                debugPrint('⚠️ No bills in API response, using original data');
                await _printReceiptForBill(
                  split,
                  method,
                  tenderedAmount: received,
                  changeAmount: changeAmount,
                );
              }
            } else {
              debugPrint('⚠️ API fetch failed, using original data');
              await _printReceiptForBill(
                split,
                method,
                tenderedAmount: received,
                changeAmount: changeAmount,
              );
            }
          } catch (e) {
            debugPrint('⚠️ Error fetching updated data: $e');
            // Fallback: print with original data
            try {
              await _printReceiptForBill(
                split,
                method,
                tenderedAmount: received,
                changeAmount: changeAmount,
              );
            } catch (printError) {
              debugPrint('⚠️ Print failed: $printError');
            }
          }

          // After payment success and print, close the split bill dialog and reload
          if (mounted) {
            await Future.delayed(const Duration(milliseconds: 500));
            if (mounted) {
              // Return true to signal that table should be reloaded
              Navigator.of(context).pop(true);
            }
          }
        },
      );
    } catch (e) {
      debugPrint('❌ Error showing payment modal: $e');
      _snack('Error: ${e.toString()}', color: _danger);
    }
  }

  Future<void> _processBillPayment(
    SplitBillModel split,
    payment_modal.PaymentMethod method,
    double received,
    String? promoCode,
    double
    payable, // ✅ Now receive the actual payable amount from payment modal
  ) async {
    try {
      final tenderedAmount = method.isCash ? received : payable;
      var changeAmount = tenderedAmount - payable;

      // Guard against invalid change amounts (Infinity, NaN, negative for cash)
      if (!changeAmount.isFinite) {
        debugPrint('❌ Invalid change amount: $changeAmount');
        _snack('❌ Nilai pembayaran tidak valid', color: _danger);
        return;
      }

      // For cash payments, ensure change is not negative
      if (method.isCash && changeAmount < 0) {
        debugPrint(
          '❌ Insufficient cash: paid $tenderedAmount, required $payable',
        );
        _snack(
          '❌ Uang tidak cukup! Kurang Rp ${formatRp((-changeAmount).toInt())}',
          color: _danger,
        );
        return;
      }

      // Ensure change is never negative (for non-cash, change should be 0)
      if (changeAmount < 0) {
        changeAmount = 0;
      }

      // Store for printing receipt
      _lastTenderedAmount = tenderedAmount;
      _lastChangeAmount = changeAmount;

      debugPrint('💳 Processing payment for bill ${split.id}');
      debugPrint('   Method: ${method.code}');
      debugPrint('   Amount: $payable');
      debugPrint('   Tendered: $tenderedAmount');
      debugPrint('   Change: $changeAmount');
      debugPrint('   Promo Code: $promoCode');

      await widget.repository.addPayment(
        orderId: widget.orderDetail.id,
        paymentMethodId: method.code,
        amount: payable.toStringAsFixed(2),
        tenderedAmount: tenderedAmount.toInt(),
        changeAmount: changeAmount.toInt(),
        billId: split.id, // Pass bill_id for split payment
        voucherCode: promoCode, // Pass promo code as voucher
      );

      if (!mounted) return;

      // Show success message
      _snack('✅ Pembayaran ${split.name} berhasil!', color: _success);

      // Don't close here - let the onPaymentSuccess callback handle closing
      // Just process the payment and return
    } catch (e) {
      debugPrint('❌ Error processing bill payment: $e');
      if (!mounted) return;
      _snack(
        'Error: ${e.toString().replaceAll('Exception: ', '')}',
        color: _danger,
      );
      rethrow; // 👈 Important: re-throw so onPaymentSuccess tidak dipanggil
    }
  }

  Widget _buildBillSummary(SplitBillModel split) {
    // Use values directly from API response - don't recalculate!
    // Backend sudah calculate dengan benar dengan voucher discount applied

    int billSubtotal = split.subtotal.toInt();
    int billDiscount = split.discountAmount.toInt();
    int billSC = split.serviceChargeAmount.toInt();
    int billTax = split.taxAmount.toInt();
    int billTotal = split.amount.toInt();

    return Column(
      children: [
        _viewAmountRow('Subtotal', billSubtotal),
        _viewAmountRow('Diskon', billDiscount, color: _danger),
        _viewAmountRow('Service Charge', billSC),
        _viewAmountRow('Tax', billTax),
        const Divider(height: 12),
        _viewAmountRow('Total', billTotal, bold: true),
      ],
    );
  }

  Future<void> _printBill(SplitBillModel split) async {
    try {
      // If bill already has payments, use those details for printing
      double? tenderedAmount;
      double? changeAmount;

      if (split.payments.isNotEmpty) {
        // Use payment details from the first cash payment
        final cashPayment = split.payments.firstWhere(
          (p) =>
              p.paymentMethodType.toLowerCase() == 'cash' ||
              p.paymentMethodType.toLowerCase() == 'tunai',
          orElse: () => split.payments.first,
        );
        tenderedAmount = cashPayment.tenderedAmount?.toDouble();
        changeAmount = cashPayment.changeAmount?.toDouble();
      } else {
        // Bill not paid yet - ask for cash amount before printing
        double? cashAmount = await showDialog<double>(
          context: context,
          builder: (context) =>
              _CashAmountDialog(billAmount: split.amount.toDouble()),
        );

        if (cashAmount == null || cashAmount < split.amount) {
          _snack('⚠️ Uang tidak cukup', color: _warning);
          return;
        }

        tenderedAmount = cashAmount;
        changeAmount = cashAmount - split.amount;
      }

      final printerRepo = PrinterRepository();

      // Get cashier printer
      final cashierPrinter = await printerRepo.getCashierPrinter();
      if (cashierPrinter == null || !cashierPrinter.isEnabled) {
        _snack('⚠️ Printer tidak tersedia', color: Colors.orange);
        return;
      }

      // Get store details for receipt header
      String? storeAddress;
      String? storePhone;
      String? storeLogoUrl;
      try {
        final storeRepo = StoreRepository(dioClient: DioClient());
        final store = await storeRepo.getStoreDetails();
        storeAddress = store.address;
        storePhone = store.phone;
        storeLogoUrl = store.logoUrl;
      } catch (e) {
        debugPrint('⚠️ Could not fetch store details: $e');
      }

      // Convert split bill items to CartItemData
      final cartItems = <CartItemData>[];

      // ✅ FIX: Only add items if split has items (Per Item mode)
      // For Per Amount mode, split.items is empty, so we don't show detailed items
      if (split.items.isNotEmpty) {
        debugPrint(
          '📄 Adding ${split.items.length} items to receipt (Per Item mode)',
        );
        for (final splitItem in split.items) {
          // Try to find the corresponding item in orderDetail for variants
          OrderDetailItem? orderItem;
          try {
            orderItem = widget.orderDetail.items.firstWhere(
              (item) => item.id.toString() == splitItem.orderDetailId,
            );
          } catch (e) {
            // Item not found - use splitItem data instead
            debugPrint(
              '⚠️ Item not found in orderDetail: ${splitItem.orderDetailId}',
            );
            orderItem = null;
          }

          // Add item to cart - prefer orderItem for product name, fallback to splitItem
          final productName =
              orderItem?.productName ?? splitItem.productName ?? 'Unknown Item';

          cartItems.add(
            CartItemData(
              name: productName,
              quantity: splitItem.quantity,
              price: splitItem.unitPrice.toDouble(),
              variants: orderItem?.variants
                  ?.map(
                    (v) => {'option_name': '${v.groupName}: ${v.optionName}'},
                  )
                  .toList(),
            ),
          );
        }
      } else {
        debugPrint('💰 No items to add - Per Amount mode (split nominal)');
      }

      // Debug: Log split bill details before printing
      debugPrint('🖨️ [RECEIPT DEBUG] Printing bill for ${split.name}');
      debugPrint('   Subtotal: ${split.subtotal}');
      debugPrint('   Discount: ${split.discountAmount}');
      debugPrint('   SC: ${split.serviceChargeAmount}');
      debugPrint('   Tax: ${split.taxAmount}');
      debugPrint('   Total: ${split.amount}');
      debugPrint('   Items count: ${cartItems.length}');

      // Format payment receipt using ReceiptFormatter with detailed items
      final receiptText = ReceiptFormatter.formatPaymentReceipt(
        orderId: widget.orderDetail.orderNumber,
        paymentTime: DateTime.parse(widget.orderDetail.createdAt),
        totalAmount: split.amount.toDouble(),
        paymentMethod: 'CASH', // ✅ Changed from 'CETAK' to 'CASH'
        storeName: widget.orderDetail.storeName,
        storeAddress: storeAddress,
        storePhone: storePhone,
        logoUrl: storeLogoUrl,
        orderMethod: widget.orderDetail.orderMethod,
        tableNumber: widget.orderDetail.tableNumber,
        customerName: widget.orderDetail.customerName,
        customerPhone: widget.orderDetail.customerPhone,
        billLabel: split.name, // ✅ Add bill label (e.g., "Bill 1")
        items: cartItems,
        subtotal: split.subtotal.toDouble(),
        discount: split.discountAmount.toDouble(),
        serviceCharge: split.serviceChargeAmount.toDouble(),
        tax: split.taxAmount.toDouble(),
        tenderedAmount: tenderedAmount, // ✅ Pass cash amount received
        changeAmount: changeAmount, // ✅ Pass change amount
      );

      // Convert to ESC/POS bytes (with image processing)
      debugPrint('🖨️ [SPLIT PRINT] Converting receipt to ESC/POS format...');
      final bytes = await _textToPrinterBytesWithImage(receiptText);

      // Send to printer via socket
      debugPrint('🖨️ [SPLIT PRINT] Sending to ${cashierPrinter.name}...');
      final success = await _sendToKitchenPrinter(cashierPrinter, bytes);

      if (success) {
        debugPrint('✅ [SPLIT PRINT] Receipt printed successfully');
        _snack('✅ Cetak ${split.name} berhasil!', color: _success);
      } else {
        debugPrint('❌ [SPLIT PRINT] Failed to send to printer');
        _snack('❌ Gagal cetak receipt', color: _danger);
      }
    } catch (e) {
      debugPrint('❌ Error printing bill: $e');
      _snack('❌ Error: ${e.toString()}', color: _danger);
    }
  }

  Future<void> _printReceiptForBill(
    SplitBillModel split,
    payment_modal.PaymentMethod method, {
    double? tenderedAmount,
    double? changeAmount,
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
      try {
        final storeRepo = StoreRepository(dioClient: DioClient());
        final store = await storeRepo.getStoreDetails();
        storeAddress = store.address;
        storePhone = store.phone;
        storeLogoUrl = store.logoUrl;
      } catch (e) {
        debugPrint('⚠️ Could not fetch store details: $e');
      }

      // Convert split bill items to CartItemData
      final cartItems = <CartItemData>[];

      // ✅ FIX: Only add items if split has items (Per Item mode)
      // For Per Amount mode, split.items is empty, so we don't show detailed items
      if (split.items.isNotEmpty) {
        debugPrint(
          '📄 Adding ${split.items.length} items to receipt (Per Item mode)',
        );
        for (final splitItem in split.items) {
          // Try to find the corresponding item in orderDetail for variants
          OrderDetailItem? orderItem;
          try {
            orderItem = widget.orderDetail.items.firstWhere(
              (item) => item.id.toString() == splitItem.orderDetailId,
            );
          } catch (e) {
            // Item not found - use splitItem data instead
            debugPrint(
              '⚠️ Item not found in orderDetail: ${splitItem.orderDetailId}',
            );
            orderItem = null;
          }

          // Add item to cart - prefer orderItem for product name, fallback to splitItem
          final productName =
              orderItem?.productName ?? splitItem.productName ?? 'Unknown Item';

          cartItems.add(
            CartItemData(
              name: productName,
              quantity: splitItem.quantity,
              price: splitItem.unitPrice.toDouble(),
              variants: orderItem?.variants
                  ?.map(
                    (v) => {'option_name': '${v.groupName}: ${v.optionName}'},
                  )
                  .toList(),
            ),
          );
        }
      } else {
        debugPrint('💰 No items to add - Per Amount mode (split nominal)');
      }

      // Debug: Log split bill details before printing
      debugPrint('🖨️ [RECEIPT DEBUG] Printing receipt for ${split.name}');
      debugPrint('   Subtotal: ${split.subtotal}');
      debugPrint('   Discount: ${split.discountAmount}');
      debugPrint('   SC: ${split.serviceChargeAmount}');
      debugPrint('   Tax: ${split.taxAmount}');
      debugPrint('   Total: ${split.amount}');
      debugPrint('   Items count: ${cartItems.length}');

      // Format payment receipt using ReceiptFormatter with detailed items
      final receiptText = ReceiptFormatter.formatPaymentReceipt(
        orderId: widget.orderDetail.orderNumber,
        paymentTime: DateTime.parse(widget.orderDetail.createdAt),
        totalAmount: split.amount
            .toDouble(), // ✅ Use amount (grand_total), not paidAmount
        paymentMethod: method.label,
        storeName: widget.orderDetail.storeName,
        storeAddress: storeAddress,
        storePhone: storePhone,
        logoUrl: storeLogoUrl,
        orderMethod: widget.orderDetail.orderMethod,
        tableNumber: widget.orderDetail.tableNumber,
        customerName: widget.orderDetail.customerName,
        customerPhone: widget.orderDetail.customerPhone,
        billLabel: split.name, // ✅ Add bill label (e.g., "Bill 3")
        items: cartItems,
        subtotal: split.subtotal.toDouble(),
        discount: split.discountAmount.toDouble(),
        serviceCharge: split.serviceChargeAmount.toDouble(),
        tax: split.taxAmount.toDouble(),
        tenderedAmount: tenderedAmount, // ✅ Pass tendered amount
        changeAmount: changeAmount, // ✅ Pass change amount
      );

      // Convert to ESC/POS bytes (with image processing)
      debugPrint('🖨️ [SPLIT PAYMENT] Converting receipt to ESC/POS format...');
      final bytes = await _textToPrinterBytesWithImage(receiptText);

      // Send to printer via socket
      debugPrint('🖨️ [SPLIT PAYMENT] Sending to ${cashierPrinter.name}...');
      final success = await _sendToKitchenPrinter(cashierPrinter, bytes);

      if (success) {
        debugPrint('✅ [SPLIT PAYMENT] Receipt printed successfully');
      } else {
        debugPrint('❌ [SPLIT PAYMENT] Failed to send to printer');
      }
    } catch (e) {
      debugPrint('❌ Error printing receipt: $e');
      rethrow;
    }
  }

  /// Convert text ke bytes untuk thermal printer (ESC/POS commands)
  /// Handles IMAGE_START/IMAGE_END markers by downloading and converting logo
  Future<List<int>> _textToPrinterBytesWithImage(String text) async {
    const esc = 0x1B;
    const gs = 0x1D;
    final List<int> bytes = [];

    // ESC @ - Initialize
    bytes.addAll([esc, 0x40]);

    // ESC ! - Select print mode
    bytes.addAll([esc, 0x21, 0x00]); // Normal mode

    // Parse text and extract IMAGE markers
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

  /// Convert text ke bytes untuk thermal printer (ESC/POS commands) - sync version tanpa image
  List<int> _textToPrinterBytes(String text) {
    const esc = 0x1B;
    const gs = 0x1D;
    final List<int> bytes = [];

    // ESC @ - Initialize
    bytes.addAll([esc, 0x40]);

    // ESC ! - Select print mode
    bytes.addAll([esc, 0x21, 0x00]); // Normal mode

    // Remove image markers from text (diproses async di _textToPrinterBytesWithImage)
    String cleanText = text;
    cleanText = cleanText.replaceAll(
      RegExp(r'\[IMAGE_START\].*?\[IMAGE_END\]', dotAll: true),
      '',
    );

    // Add text
    bytes.addAll(const Utf8Encoder().convert(cleanText));

    // GS V - Cut paper
    bytes.addAll([gs, 0x56, 0x00]); // Partial cut

    // ESC m - Buzzer
    bytes.addAll([esc, 0x69]); // Optional beep

    return bytes;
  }

  /// Send data ke printer via socket
  Future<bool> _sendToKitchenPrinter(
    PrinterConfig printer,
    List<int> data,
  ) async {
    try {
      debugPrint(
        '🔌 [SOCKET] Connecting to ${printer.name} at ${printer.ip}:${printer.port}',
      );

      final socket = await Socket.connect(
        printer.ip,
        int.parse(printer.port),
        timeout: const Duration(seconds: 5),
      );

      debugPrint('🔌 [SOCKET] Connected successfully');
      debugPrint('🔌 [SOCKET] Sending ${data.length} bytes...');

      socket.add(data);
      await socket.flush();
      await socket.close();

      debugPrint('🔌 [SOCKET] Data sent and socket closed');
      return true;
    } catch (e) {
      debugPrint('❌ [SOCKET ERROR] Error: $e');
      return false;
    }
  }

  String? _validate() {
    if (_bills.length < 2) return 'Minimal harus ada 2 bill';

    if (_mode == SplitMode.nominal) {
      if (_bills.any((b) => b.nominal <= 0)) {
        return 'Semua bill harus diisi total lebih dari 0';
      }
      if (_billsTotal != _grandTotal) {
        return 'Total semua bill harus sama dengan ${_formatCurrency(_grandTotal)}';
      }
    } else {
      final consolidatedItems = _getConsolidatedItems();
      for (final item in consolidatedItems) {
        final d = _distributed(item.id.toString());
        final q = item.quantity.toInt();
        if (d != q) {
          return '${item.productName}: $d/$q terdistribusi. Semua quantity harus dibagikan.';
        }
      }
      if (_bills.any((b) => _calc(b).total <= 0)) {
        return 'Setiap bill harus berisi minimal 1 item';
      }
    }
    return null;
  }

  Map<String, dynamic> _buildRequestBody() {
    final splits = _bills.map((bill) {
      final c = _calc(bill);
      final splitData = <String, dynamic>{
        'name': bill.name.isNotEmpty ? bill.name : 'Unnamed Bill',
        'is_complimentary': false,
        'notes': '', // Backend requires this field as String (not nullable)
        'subtotal': c.subtotal,
        'service_charge': c.sc,
        'tax': c.pb1,
        'total': c.total,
        'applied_stage':
            'bill', // Discount applied at bill level, not split level
      };

      if (_mode == SplitMode.item) {
        final consolidatedItems = _getConsolidatedItems();
        splitData['items'] = consolidatedItems
            .where((i) => (bill.qty[i.id.toString()] ?? 0) > 0)
            .map((i) {
              debugPrint('📝 Item ${i.productName}: unitPrice=${i.unitPrice}');
              return <String, dynamic>{
                'order_detail_id': i.id.toString(),
                'quantity': bill.qty[i.id.toString()]!,
                'unit_price': i.unitPrice.toInt(),
              };
            })
            .toList();
        debugPrint('📤 Split "${bill.name}" items: ${splitData['items']}');
      }

      return splitData;
    }).toList();

    final body = {
      'split_by': _mode == SplitMode.nominal ? 'amount' : 'item',
      'splits': splits,
    };
    debugPrint('📤 Request body: ${body.toString()}');
    return body;
  }

  Future<void> _save() async {
    final error = _validate();
    if (error != null) {
      _snack(error, color: _danger);
      return;
    }

    setState(() => _isSaving = true);
    try {
      await widget.repository.createSplits(
        widget.orderDetail.id,
        _buildRequestBody(),
      );
      if (!mounted) return;

      // Show success confirmation dialog with split details
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 450, maxWidth: 600),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Success Icon & Title
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_circle,
                      color: Colors.green[600],
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Split Bill Berhasil Disimpan',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isEditMode
                        ? 'Split bill berhasil diupdate'
                        : 'Split bill berhasil dibuat',
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),

                  // Bills Summary
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[200]!),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ringkasan Split:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: Colors.grey[800],
                          ),
                        ),
                        const SizedBox(height: 12),
                        ..._bills.asMap().entries.map((entry) {
                          final index = entry.key;
                          final bill = entry.value;
                          final c = _calc(bill);
                          return Padding(
                            padding: EdgeInsets.only(
                              bottom: index < _bills.length - 1 ? 8 : 0,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        bill.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                      ),
                                      Text(
                                        '${bill.qty.length} item${bill.qty.length != 1 ? 's' : ''}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[500],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  _formatCurrency(c.total),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: Colors.blue,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Close Button
                  SizedBox(
                    width: double.maxFinite,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(dialogContext); // Close success dialog
                        if (mounted) {
                          Navigator.of(context)
                              .pop(true); // Close split bill dialog
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green[600],
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Tutup',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _snack('Error: $e', color: _danger);
    }
  }

  // ---------- Helpers ----------

  bool get _hasExistingSplits =>
      widget.existingSplits != null && widget.existingSplits!.isNotEmpty;

  String _formatCurrency(num amount) {
    final text = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(amount.abs());
    return amount < 0 ? '-$text' : text;
  }

  String get _scLabel => 'SC (${(widget.serviceChargeRate * 100).round()}%)';
  String get _taxLabel => 'PB1 (${(widget.taxRate * 100).round()}%)';

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    debugPrint(
      '🎨 Split Dialog build: _hasExistingSplits=$_hasExistingSplits, _isEditMode=$_isEditMode',
    );

    // Show view mode if has existing splits and not in edit mode
    if (_hasExistingSplits && !_isEditMode) {
      debugPrint('📖 Showing VIEW MODE');
      return _buildViewMode();
    }

    debugPrint('✏️ Showing EDIT/CREATE MODE');
    // Show edit mode
    return Dialog(
      insetPadding: EdgeInsets.zero,
      backgroundColor: _bg,
      shape: const RoundedRectangleBorder(),
      child: SizedBox.expand(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTopStrip(),
                    _buildBillsHeader(),
                    _buildBillsArea(),
                  ],
                ),
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildViewMode() {
    return Dialog(
      insetPadding: EdgeInsets.zero,
      backgroundColor: _bg,
      shape: const RoundedRectangleBorder(),
      child: SizedBox.expand(
        child: Column(
          children: [
            _buildViewHeader(),
            Expanded(child: _buildViewContent()),
            _buildViewBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildViewHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: _ink,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                color: Colors.white,
                size: 17,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Split Bills',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
            if (widget.invoiceNumber != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  widget.invoiceNumber!,
                  style: const TextStyle(fontSize: 10, color: _muted),
                ),
              ),
            ],
            const Spacer(),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewContent() {
    // Check if order is already paid (full order payment, not per split)
    final isOrderPaid = widget.orderDetail.status.toLowerCase() == 'paid';

    // Get all payments from order detail (like in website: payments prop)
    final allPayments = widget.orderDetail.paymentMethods
        .where(
          (p) =>
              p.status.toLowerCase() == 'paid' ||
              p.status.toLowerCase() == 'completed',
        )
        .toList();

    // Check if order has full payment at order level
    final totalPaid = allPayments.fold<int>(
      0,
      (sum, payment) => sum + (payment.amount ?? 0),
    );
    final hasFullOrderPayment =
        allPayments.isNotEmpty && totalPaid >= _grandTotal;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Order Summary
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ringkasan Order',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 8),
                _viewAmountRow('Subtotal', _orderSubtotal),
                _viewAmountRow('Diskon', -_discount, color: _danger),
                _viewAmountRow('Setelah Diskon', _afterDiscount),
                _viewAmountRow(
                  'SC',
                  (_afterDiscount * widget.serviceChargeRate).round(),
                ),
                _viewAmountRow(
                  'PB1',
                  ((_afterDiscount * (1 + widget.serviceChargeRate)) *
                          widget.taxRate)
                      .round(),
                ),
                const Divider(height: 16),
                _viewAmountRow('Total Order', _grandTotal, bold: true),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Bills List Header
          Row(
            children: [
              const Text(
                'Pembagian Bills',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _ink,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: _ink,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${widget.existingSplits!.length} Bills',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Bills as horizontal cards
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: widget.existingSplits!.asMap().entries.map((entry) {
                final index = entry.key;
                final split = entry.value;
                final color = _billColor(index);

                return Container(
                  width: 280,
                  margin: EdgeInsets.only(
                    right: index < widget.existingSplits!.length - 1 ? 12 : 0,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color, width: 1.5),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0D000000),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Bill Header
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _tint(color, 30),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(11),
                            topRight: Radius.circular(11),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                split.name,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: _ink,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: split.status == 'paid'
                                    ? _success.withAlpha(30)
                                    : Colors.grey.withAlpha(30),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                split.status.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: split.status == 'paid'
                                      ? _success
                                      : _muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Bill Items (if any)
                      if (split.items.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Items:',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _muted,
                                ),
                              ),
                              const SizedBox(height: 6),
                              ...split.items.map((item) {
                                // Find product name from order detail
                                final orderItem = widget.orderDetail.items
                                    .firstWhere(
                                      (oi) => oi.id == item.orderDetailId,
                                      orElse: () =>
                                          widget.orderDetail.items.first,
                                    );

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 4,
                                            height: 4,
                                            decoration: BoxDecoration(
                                              color: color,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              '${item.quantity}x ${orderItem.productName}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: _ink,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                              maxLines: 2,
                                            ),
                                          ),
                                          Text(
                                            _formatCurrency(
                                              item.quantity * item.unitPrice,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: _ink,
                                            ),
                                          ),
                                        ],
                                      ),
                                      // Show variants jika ada - hanya 1 kali per item
                                      if (orderItem.variants != null &&
                                          orderItem.variants!.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            left: 12,
                                            top: 2,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              ...orderItem.variants!
                                                  .take(1)
                                                  .map(
                                                    (v) => Text(
                                                      '  + ${v.groupName}: ${v.optionName}',
                                                      style: const TextStyle(
                                                        fontSize: 9,
                                                        color: Color(
                                                          0xFF6B7280,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ],
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            'Catatan: Items kosong (split nominal)',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey[500],
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),

                      // Bill Amounts
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: const BoxDecoration(
                          color: Color(0xFFF9FAFB),
                          borderRadius: BorderRadius.only(
                            bottomLeft: Radius.circular(11),
                            bottomRight: Radius.circular(11),
                          ),
                        ),
                        child: Column(
                          children: [
                            _buildBillSummary(split),
                            if (split.paidAmount > 0) ...[
                              const Divider(height: 12),
                              _viewAmountRow(
                                'Dibayar',
                                split.paidAmount,
                                color: _success,
                              ),
                            ],
                            const SizedBox(height: 12),

                            // Payment Button and Print Button
                            Row(
                              children: [
                                // Print Button
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () async {
                                      await _printBill(split);
                                    },
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: _ink,
                                      side: const BorderSide(color: _line),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    icon: const Icon(Icons.print, size: 16),
                                    label: const Text(
                                      'Cetak',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // Pay Button
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed:
                                        (isOrderPaid ||
                                            hasFullOrderPayment ||
                                            split.status == 'paid' ||
                                            split.payments.isNotEmpty)
                                        ? null
                                        : () async {
                                            // Show payment modal for this bill
                                            await _showPaymentForBill(split);
                                          },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor:
                                          (isOrderPaid ||
                                              hasFullOrderPayment ||
                                              split.status == 'paid' ||
                                              split.payments.isNotEmpty)
                                          ? Colors.grey[400]
                                          : _success,
                                      foregroundColor: Colors.white,
                                      disabledBackgroundColor: Colors.grey[300],
                                      disabledForegroundColor: Colors.grey[600],
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    icon: Icon(
                                      (isOrderPaid ||
                                              hasFullOrderPayment ||
                                              split.status == 'paid' ||
                                              split.payments.isNotEmpty)
                                          ? Icons.check_circle
                                          : Icons.payment,
                                      size: 16,
                                    ),
                                    label: Text(
                                      (isOrderPaid ||
                                              hasFullOrderPayment ||
                                              split.status == 'paid' ||
                                              split.payments.isNotEmpty)
                                          ? 'Sudah Dibayar'
                                          : 'Bayar',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            // Payment Method Info (display bill payments from backend)
                            if (split.payments.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: _success.withAlpha(20),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: _success.withAlpha(100),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Header: Payment Methods
                                    Row(
                                      children: [
                                        Container(
                                          width: 3,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            color: _success,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '💳 Metode Pembayaran:',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: _success,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),

                                    // Display all payments for this bill
                                    ...split.payments.asMap().entries.map((
                                      entry,
                                    ) {
                                      final paymentIndex = entry.key;
                                      final payment = entry.value;
                                      final isCash =
                                          payment.paymentMethodType
                                                  .toLowerCase() ==
                                              'cash' ||
                                          payment.paymentMethodType
                                                  .toLowerCase() ==
                                              'tunai';

                                      return _buildPaymentMethodItem(
                                        paymentIndex: paymentIndex,
                                        paymentName: payment.paymentMethodName,
                                        amount: payment.amount,
                                        isCash: isCash,
                                        tenderedAmount: payment.tenderedAmount,
                                        changeAmount: payment.changeAmount,
                                        paidAt: payment.paidAt,
                                      );
                                    }).toList(),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _viewAmountRow(
    String label,
    int amount, {
    bool bold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: bold ? 12 : 11,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              color: bold ? _ink : _muted,
            ),
          ),
          Text(
            _formatCurrency(amount),
            style: TextStyle(
              fontSize: bold ? 13 : 11,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: color ?? _ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethodItem({
    required int paymentIndex,
    required String paymentName,
    required int amount,
    required bool isCash,
    int? tenderedAmount,
    int? changeAmount,
    String? paidAt,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (paymentIndex > 0) const SizedBox(height: 12),

        // Payment method name and amount
        Row(
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: _success,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                paymentName,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: _ink,
                ),
              ),
            ),
            Text(
              _formatCurrency(amount),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ],
        ),

        // Cash details (indented)
        if (isCash) ...[
          if (tenderedAmount != null) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 13),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Uang Diterima:',
                    style: TextStyle(fontSize: 9, color: _success),
                  ),
                  Text(
                    _formatCurrency(tenderedAmount),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: _success,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (changeAmount != null && changeAmount > 0) ...[
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.only(left: 13),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Kembalian:',
                    style: TextStyle(fontSize: 9, color: _success),
                  ),
                  Text(
                    _formatCurrency(changeAmount),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: _success,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],

        // Paid timestamp
        if (paidAt != null) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: _success.withAlpha(50))),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle, size: 10, color: _success),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '✓ Paid at $paidAt',
                    style: TextStyle(
                      fontSize: 8,
                      fontStyle: FontStyle.italic,
                      color: _success,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildViewBottomBar() {
    // Disable edit if order is paid or void
    final isOrderPaid = widget.orderDetail.status.toLowerCase() == 'paid';
    final isOrderVoid = widget.orderDetail.status.toLowerCase() == 'void';
    final canEdit = !isOrderPaid && !isOrderVoid;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _line)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _ink,
                  side: const BorderSide(color: _line),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Tutup',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: canEdit ? _enterEditMode : null,
                style: ElevatedButton.styleFrom(
                  elevation: 0,
                  backgroundColor: _warning,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey[300],
                  disabledForegroundColor: Colors.grey[600],
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: const Text(
                  'Edit Split',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _line)),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: _ink,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                _hasExistingSplits && _isEditMode
                    ? Icons.edit_rounded
                    : Icons.call_split_rounded,
                color: Colors.white,
                size: 17,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              _hasExistingSplits && _isEditMode
                  ? 'Edit Split Bill'
                  : 'Split Bill',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: _ink,
              ),
            ),
            if (widget.invoiceNumber != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _bg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  widget.invoiceNumber!,
                  style: const TextStyle(fontSize: 10, color: _muted),
                ),
              ),
            ],
            if (_hasExistingSplits && _isEditMode) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFD97706)),
                ),
                child: const Text(
                  'EDIT MODE',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFD97706),
                  ),
                ),
              ),
            ],
            const Spacer(),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
          ],
        ),
      ),
    );
  }

  // Ringkasan order + toggle metode dalam satu strip
  Widget _buildTopStrip() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Order Summary (sama seperti READ mode)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ringkasan Order',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 8),
                _viewAmountRow('Subtotal', _orderSubtotal),
                _viewAmountRow('Diskon', -_discount, color: _danger),
                _viewAmountRow('Setelah Diskon', _afterDiscount),
                _viewAmountRow(
                  'SC',
                  (_afterDiscount * widget.serviceChargeRate).round(),
                ),
                _viewAmountRow(
                  'PB1',
                  ((_afterDiscount * (1 + widget.serviceChargeRate)) *
                          widget.taxRate)
                      .round(),
                ),
                const Divider(height: 16),
                _viewAmountRow('Total Order', _grandTotal, bold: true),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Mode Toggle
          _buildModeToggle(),
        ],
      ),
    );
  }

  Widget _buildModeToggle() {
    Widget segment(String label, IconData icon, SplitMode mode) {
      final selected = _mode == mode;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _mode = mode),
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 36,
            decoration: BoxDecoration(
              color: selected ? _ink : Colors.transparent,
              borderRadius: BorderRadius.circular(7),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: selected ? Colors.white : _muted),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : _muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          segment('Per Nominal', Icons.payments_outlined, SplitMode.nominal),
          const SizedBox(width: 3),
          segment('Per Item', Icons.restaurant_menu_rounded, SplitMode.item),
        ],
      ),
    );
  }

  Widget _buildBillsHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        children: [
          const Text(
            'Pembagian Bills',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _ink,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: _ink,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${_bills.length} Bills',
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const Spacer(),
          SizedBox(
            height: 28,
            child: OutlinedButton.icon(
              onPressed: _addBill,
              icon: const Icon(Icons.add_rounded, size: 14),
              label: const Text(
                'Tambah Bill',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _ink,
                backgroundColor: Colors.white,
                side: const BorderSide(color: _ink),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Kartu bill disusun horizontal scrollable seperti READ mode
  Widget _buildBillsArea() {
    return SizedBox(
      height: 400, // Fixed height untuk cards
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _bills.asMap().entries.map((entry) {
            final index = entry.key;
            final bill = entry.value;

            return Container(
              width: 280,
              margin: EdgeInsets.only(
                right: index < _bills.length - 1 ? 12 : 0,
              ),
              child: _buildBillCard(index, bill),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildBillCard(int index, _Bill bill) {
    final c = _calc(bill);
    final color = _billColor(index);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Bill Header
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _tint(color, 30),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(11),
                topRight: Radius.circular(11),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    key: ObjectKey(bill),
                    initialValue: bill.name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Nama bill',
                      hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: (v) => bill.name = v,
                  ),
                ),
                if (_bills.length > 2)
                  IconButton(
                    onPressed: () => _removeBill(index),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: _danger,
                    ),
                    tooltip: 'Hapus Bill',
                  ),
              ],
            ),
          ),

          // Bill Input/Content
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: _mode == SplitMode.nominal
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total (dengan SC & PB1)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: bill.nominalCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                        decoration: _inputDecoration(hint: '0').copyWith(
                          prefixText: 'Rp ',
                          prefixStyle: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _muted,
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  )
                : SizedBox(
                    height: 200,
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Items:',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: _muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          ..._buildItemPickers(bill, color),
                        ],
                      ),
                    ),
                  ),
          ),

          // Bill Calculation Summary
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Color(0xFFF9FAFB),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(11),
                bottomRight: Radius.circular(11),
              ),
            ),
            child: Column(
              children: [
                _amountRow('Subtotal', c.subtotal),
                if (c.discount > 0) ...[
                  const SizedBox(height: 3),
                  _amountRow('Diskon', -c.discount, accent: _danger),
                ],
                const SizedBox(height: 3),
                _amountRow(_scLabel, c.sc),
                const SizedBox(height: 3),
                _amountRow(_taxLabel, c.pb1),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 5),
                  child: Divider(height: 1, color: _line),
                ),
                _amountRow('Total', c.total, bold: true, accent: color),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildItemPickers(_Bill bill, Color accent) {
    final consolidatedItems = _getConsolidatedItems();
    return consolidatedItems.map<Widget>((item) {
      final id = item.id.toString();
      final total = item.quantity.toInt();
      final mine = bill.qty[id] ?? 0;
      final usedElsewhere = _distributed(id) - mine;
      final available = total - usedElsewhere;
      final selected = mine > 0;

      Widget stepBtn(IconData icon, VoidCallback? onTap) {
        final enabled = onTap != null;
        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: enabled ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: enabled ? _line : Colors.transparent),
            ),
            child: Icon(
              icon,
              size: 14,
              color: enabled ? _ink : const Color(0xFFD1D5DB),
            ),
          ),
        );
      }

      return AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: const EdgeInsets.only(bottom: 5),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? _tint(accent, 14) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? accent : _line,
            width: selected ? 1.2 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.productName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _ink,
                    ),
                  ),
                  Text(
                    '${total}x ${_formatCurrency(item.unitPrice)}'
                    '${usedElsewhere > 0 ? '  •  ${usedElsewhere}x lain' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 8,
                      color: usedElsewhere > 0 ? _warning : _muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    stepBtn(
                      Icons.remove_rounded,
                      mine > 0
                          ? () => setState(() => bill.qty[id] = mine - 1)
                          : null,
                    ),
                    Container(
                      constraints: const BoxConstraints(minWidth: 20),
                      alignment: Alignment.center,
                      child: Text(
                        '$mine',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                        ),
                      ),
                    ),
                    stepBtn(
                      Icons.add_rounded,
                      mine < available
                          ? () => setState(() => bill.qty[id] = mine + 1)
                          : null,
                    ),
                    if (available > 0 && mine < available)
                      TextButton(
                        onPressed: () =>
                            setState(() => bill.qty[id] = available),
                        style: TextButton.styleFrom(
                          foregroundColor: accent,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          minimumSize: const Size(0, 20),
                        ),
                        child: const Text(
                          'Semua',
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _amountRow(
    String label,
    int value, {
    bool bold = false,
    Color? accent,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: bold ? 11 : 10,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            color: bold ? _ink : _muted,
          ),
        ),
        Text(
          _formatCurrency(value),
          style: TextStyle(
            fontSize: bold ? 13 : 10,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            color: bold ? (accent ?? _ink) : _ink,
          ),
        ),
      ],
    );
  }

  InputDecoration _inputDecoration({String? hint}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
      isDense: true,
      filled: true,
      fillColor: const Color(0xFFF9FAFB),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      border: border(_line),
      enabledBorder: border(_line),
      focusedBorder: border(_ink, 1.2),
    );
  }

  // Total + status + tombol aksi digabung jadi satu bar di bawah.
  Widget _buildBottomBar() {
    final bool ok;
    final String message;
    double? progress;

    if (_mode == SplitMode.nominal) {
      ok = _billsTotal == _grandTotal;
      final diff = _grandTotal - _billsTotal;
      if (ok) {
        message = 'Total sesuai';
      } else if (diff > 0) {
        message = 'Kurang ${_formatCurrency(diff)}';
      } else {
        message = 'Lebih ${_formatCurrency(-diff)}';
      }
      if (_grandTotal > 0) {
        progress = (_billsTotal / _grandTotal).clamp(0.0, 1.0).toDouble();
      }
    } else {
      final remaining = _undistributedItemCount();
      final items = _getConsolidatedItems().length;
      ok = remaining == 0;
      message = ok
          ? 'Semua item sudah dibagikan'
          : '$remaining item belum terbagi penuh';
      if (items > 0) progress = (items - remaining) / items;
    }

    final statusColor = ok ? _success : _danger;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _line)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'Total Bill ',
                        style: TextStyle(fontSize: 10, color: _muted),
                      ),
                      Flexible(
                        child: Text(
                          _formatCurrency(_billsTotal),
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: _ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (progress != null) ...[
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 4,
                        backgroundColor: _line,
                        valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                      ),
                    ),
                  ],
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(
                        ok ? Icons.check_circle_rounded : Icons.error_rounded,
                        size: 12,
                        color: statusColor,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          message,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              height: 36,
              child: OutlinedButton(
                onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _ink,
                  side: const BorderSide(color: _line),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text(
                  'Batal',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 36,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    elevation: 0,
                    backgroundColor: _ink,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFF6B7280),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _hasExistingSplits && _isEditMode
                              ? 'Update Split (${_bills.length} bills)'
                              : 'Split (${_bills.length} bills)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog untuk input cash amount ketika print bill tanpa payment modal
class _CashAmountDialog extends StatefulWidget {
  final double billAmount;

  const _CashAmountDialog({required this.billAmount});

  @override
  State<_CashAmountDialog> createState() => _CashAmountDialogState();
}

class _CashAmountDialogState extends State<_CashAmountDialog> {
  late TextEditingController _controller;
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
    _focusNode = FocusNode();

    // Auto-focus and show keyboard
    Future.delayed(const Duration(milliseconds: 100), () {
      _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Uang Diterima'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Total: Rp ${_formatCurrency(widget.billAmount.toInt())}',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            focusNode: _focusNode,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: 'Masukkan jumlah uang',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        TextButton(
          onPressed: () {
            final amount = double.tryParse(_controller.text);
            if (amount == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Jumlah uang tidak valid')),
              );
              return;
            }
            Navigator.pop(context, amount);
          },
          child: const Text('OK'),
        ),
      ],
    );
  }
}

/// Format currency helper
String _formatCurrency(int amount) {
  final text = amount.toString();
  final buffer = StringBuffer();
  int count = 0;
  for (int i = text.length - 1; i >= 0; i--) {
    if (count == 3) {
      buffer.write('.');
      count = 0;
    }
    buffer.write(text[i]);
    count++;
  }
  return buffer.toString().split('').reversed.join('');
}
