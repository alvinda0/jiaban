import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'dart:io';
import 'dart:convert';

import 'edit_order_page.dart';
import 'create_order_page.dart';
import '../../bloc/order/order_bloc.dart';
import '../../bloc/order/order_event.dart';
import '../../bloc/order/order_state.dart';
import '../../widgets/app_drawer.dart';
import '../../../data/repositories/order_repository.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/store_repository.dart';
import 'dialogs/order_action_dialogs.dart';
import 'dialogs/cancel_order_dialog.dart';
import 'dialogs/sales_report_dialog.dart';
import 'widgets/orders_data_table.dart';
import '../../../data/models/order/split_bill_model.dart';
import '../../../data/models/order/order_detail.dart' hide PaymentMethod;
import '../../widgets/payment_modal.dart';
import '../../widgets/split_bill_dialog.dart';
import '../../../data/repositories/printer_repository.dart';
import '../../../core/services/checker_formatter.dart';
import '../../../core/services/receipt_formatter.dart';
import '../../../core/services/image_printer_service.dart';
import '../../../core/services/network_printer_service.dart';
import '../../../data/models/printer/printer_config.dart';
import '../../../core/network/dio_client.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  // Filter states
  int _currentPage = 1;
  int _limit = 10;

  // Role check for Captain
  bool _isCaptain = false;

  // Track which orders are currently being processed
  final Set<String> _processingOrders = {};

  // Merge orders functionality
  final Set<String> _selectedOrderIds = {};
  bool _isMergeMode = false;

  // Queue for processing orders
  final List<String> _processingQueue = [];
  bool _isProcessingQueue = false;

  // View mode toggle
  bool _isGridView = false; // false = table view, true = grid view

  // Statistics key untuk force rebuild
  int _statisticsKey = 0;

  @override
  void initState() {
    super.initState();
    _loadOrders();
    _checkUserRole();
  }

  // ---------------------------------------------------------------------------
  // Fetch Statistics
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> _fetchStatistics() async {
    final repository = context.read<OrderRepository>();
    return await repository.getTodayStatistics();
  }

  // ---------------------------------------------------------------------------
  // Role
  // ---------------------------------------------------------------------------

  Future<void> _checkUserRole() async {
    try {
      final authRepository = context.read<AuthRepository>();
      final userResponse = await authRepository.getCurrentUser();
      final roleName = userResponse.data.role.name.toLowerCase();

      if (!mounted) return;
      setState(() => _isCaptain = roleName.contains('captain'));

      debugPrint(
        '🔐 User role: ${userResponse.data.role.name}, isCaptain: $_isCaptain',
      );
    } catch (e) {
      debugPrint('❌ Failed to check user role: $e');
      if (!mounted) return;
      setState(() => _isCaptain = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Load & filters
  // ---------------------------------------------------------------------------

  void _loadOrders() {
    context.read<OrderBloc>().add(
      LoadOrders(
        page: _currentPage,
        limit: _limit,
        search: null,
        method: null,
        statusPembayaran: null,
        status: null,
        sortBy: null,
        startDate: null,
        endDate: null,
      ),
    );

    // Trigger statistics reload
    setState(() {
      _statisticsKey++;
    });
  }

  // ---------------------------------------------------------------------------
  // Navigation
  // ---------------------------------------------------------------------------

  Future<void> _navigateToCreate() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const CreateOrderPage()),
    );

    if (result == true) _loadOrders();
  }

  Future<void> _navigateToEdit(String orderId) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PaymentOrderPage(orderId: orderId),
      ),
    );

    if (result == true) _loadOrders();
  }

  Future<void> _openPaymentModal(String orderId) async {
    try {
      // Ambil detail order dulu
      final repository = context.read<OrderRepository>();
      final orderDetail = await repository.getOrderDetailObject(orderId);

      if (!mounted) return;

      await showPaymentModal(
        context,
        orderDetail: orderDetail,
        onPay: (method, received, promoCode, payable) async {
          try {
            // Use promo code from payment modal if provided, otherwise extract from order notes
            String? voucherCode = promoCode;

            // If no promo code from modal, check order notes
            if (voucherCode == null) {
              final notes = orderDetail.notes;
              if (notes.contains('Voucher:')) {
                final match = RegExp(r'Voucher:\s*(\w+)').firstMatch(notes);
                voucherCode = match?.group(1);
              }
            }

            // Calculate payment amounts using payable from payment modal
            final tenderedAmount = method.isCash ? received : payable;
            final changeAmount = tenderedAmount - payable;

            // Call API to add payment
            await repository.addPayment(
              orderId: orderId,
              paymentMethodId: method.code,
              amount: payable.toStringAsFixed(2),
              tenderedAmount: tenderedAmount.toInt(),
              changeAmount: changeAmount.toInt(),
              voucherCode: voucherCode,
            );

            debugPrint(
              '💳 Bayar order $orderId via ${method.code}, diterima: $received',
            );

            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('✅ Pembayaran ${method.label} berhasil'),
                backgroundColor: Colors.green,
              ),
            );
            _loadOrders();
          } catch (e) {
            debugPrint('❌ Gagal bayar order $orderId: $e');
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '❌ Pembayaran gagal: ${e.toString().replaceAll('Exception: ', '')}',
                ),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        onPaymentSuccess: (method, amount, received, changeAmount) async {
          debugPrint(
            '✅ Payment success - printing receipt. Received: $received, Change: $changeAmount',
          );
          try {
            await _printPaymentReceipt(
              orderId,
              method,
              amount,
              received,
              changeAmount,
            );
          } catch (printErr) {
            debugPrint('⚠️ Print receipt failed: $printErr');
          }
        },
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Gagal memuat data: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _printPaymentReceipt(
    String orderId,
    PaymentMethod method,
    double amount,
    double received,
    double changeAmount,
  ) async {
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
        final orderDetail = await orderRepo.getOrderDetailObject(orderId);

        // Convert items to CartItemData
        cartItems = orderDetail.items.map((item) {
          return CartItemData(
            name: item.productName,
            quantity: item.quantity.toInt(),
            price: item.unitPrice.toDouble(),
            variants: item.variants
                ?.map((v) => {'option_name': '${v.groupName}: ${v.optionName}'})
                .toList(),
          );
        }).toList();

        // Get financial info
        subtotal = orderDetail.baseAmount.toDouble();
        discount = orderDetail.discountAmount.toDouble();

        // Get taxes and service charge dari API - breakdown individual items
        tax = 0;
        serviceCharge = 0;

        // Loop through taxes to separate service charge and actual taxes
        for (var taxItem in orderDetail.taxes) {
          final nameLower = taxItem.name.toLowerCase();
          if (nameLower.contains('service') ||
              nameLower.contains('sc') ||
              nameLower.contains('service charge')) {
            serviceCharge += taxItem.amount.toDouble();
          } else {
            tax += taxItem.amount.toDouble();
          }
        }

        // Extract order info for receipt
        // Store in variables that can be used after this block
        final orderNumber = orderDetail.orderNumber;
        final orderMethod = orderDetail.orderMethod;
        final tableNumber = orderDetail.tableNumber;
        final customerName = orderDetail.customerName;
        final customerPhone = orderDetail.customerPhone;

        // Format payment receipt using ReceiptFormatter with detailed items
        final receiptText = ReceiptFormatter.formatPaymentReceipt(
          orderId: orderNumber,
          paymentTime: DateTime.now(),
          totalAmount: orderDetail.totalAmount
              .toDouble(), // grand_total (68,145)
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
          serviceCharge: serviceCharge,
          tax: tax,
          tenderedAmount: received,
          changeAmount: changeAmount,
        );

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

  Future<void> _navigateToDetail(String orderId) async {
    await showOrderDetailDialog(
      context,
      orderId: orderId,
      orderRepository: context.read<OrderRepository>(),
      onTransferTable: (orderId, tableNumber) async {
        // Show transfer dialog
        await _showTransferTableDialog(orderId, tableNumber);
      },
      isCaptain: _isCaptain,
      onOrderChanged: _loadOrders,
    );
    _loadOrders();
  }

  Future<void> _navigateToEditItems(String orderId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            PaymentOrderPage(orderId: orderId, isAddItemsMode: true),
      ),
    );
    // Reload orders after editing items
    _loadOrders();
  }

  Future<void> _showCancelOrderDialog(String orderId) async {
    showCancelDialog(
      context: context,
      orderId: orderId,
      cancelType: CancelType.fullOrder,
      onSuccess: () {
        _loadOrders();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Pesanan berhasil dibatalkan'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      },
    );
  }

  Future<void> _showSplitBillDialog(String orderId) async {
    try {
      final repository = context.read<OrderRepository>();

      // Load order detail from API
      final orderDetail = await repository.getOrderDetailObject(orderId);

      // Check if order has bills (split bills) in the detail response
      List<SplitBillModel>? existingSplits;

      // Get bills from order detail response
      final detailResponse = await repository.getOrderDetail(orderId);
      if (detailResponse['success'] == true && detailResponse['data'] != null) {
        final data = detailResponse['data'] as Map<String, dynamic>;
        final bills = data['bills'] as List<dynamic>?;

        if (bills != null && bills.isNotEmpty) {
          debugPrint('✅ Found ${bills.length} bills in order detail');
          existingSplits = bills.map((bill) {
            debugPrint(
              '📋 [SPLIT BILL] Processing bill: ${bill['label']} items=${(bill['items'] as List?)?.length ?? 0}',
            );
            // Helper to parse amount (string with decimal to int)
            int parseAmount(dynamic value) {
              if (value == null) return 0;
              if (value is num) return value.toInt();
              if (value is String) {
                final doubleValue = double.tryParse(value);
                return doubleValue?.toInt() ?? 0;
              }
              return 0;
            }

            // Parse payments for this bill
            List<BillPayment> parsePayments(dynamic paymentsData) {
              if (paymentsData == null) {
                debugPrint('⚠️ No payments data for bill');
                return [];
              }
              if (paymentsData is! List) {
                debugPrint(
                  '⚠️ Payments data is not a list: ${paymentsData.runtimeType}',
                );
                return [];
              }

              debugPrint('💳 Parsing ${paymentsData.length} payments for bill');
              return paymentsData.map<BillPayment>((payment) {
                debugPrint(
                  '   - ${payment['payment_method_name']} = ${payment['amount']}',
                );
                return BillPayment(
                  id: payment['id'] ?? '',
                  paymentMethodName:
                      payment['payment_method_name'] ??
                      payment['payment_method_type'] ??
                      '',
                  paymentMethodType: payment['payment_method_type'] ?? '',
                  amount: parseAmount(payment['amount']),
                  tenderedAmount: payment['tendered_amount'] != null
                      ? parseAmount(payment['tendered_amount'])
                      : null,
                  changeAmount: payment['change_amount'] != null
                      ? parseAmount(payment['change_amount'])
                      : null,
                  paidAt: payment['paid_at'],
                );
              }).toList();
            }

            // Convert bill data to SplitBillModel format
            return SplitBillModel(
              id: bill['id'] ?? '',
              name: bill['label'] ?? 'Bill ${bill['bill_number']}',
              status: bill['status'] ?? 'unpaid',
              subtotal: parseAmount(bill['subtotal']),
              discountAmount: parseAmount(bill['discount_total']),
              serviceChargeAmount: parseAmount(bill['service_charge_total']),
              taxAmount: parseAmount(bill['tax_total']),
              amount: parseAmount(bill['grand_total']),
              paidAmount: parseAmount(bill['paid_total']),
              complimentary: false,
              notes: '',
              paymentMethod: bill['payment_method'], // Add payment method
              items:
                  (bill['items'] as List<dynamic>?)?.map((item) {
                    debugPrint(
                      '📋 [SPLIT ITEM] Parsing item: ${item['order_item_id']} qty=${item['qty']}',
                    );
                    return SplitBillItem(
                      orderDetailId: item['order_item_id'] ?? item['id'] ?? '',
                      productName: item['product_name'], // Parse product_name from bill items
                      quantity: parseAmount(item['qty']),
                      unitPrice: parseAmount(item['unit_price']),
                      totalPrice: parseAmount(item['amount']),
                    );
                  }).toList() ??
                  [],
              payments: parsePayments(bill['payments']),
            );
          }).toList();

          debugPrint(
            '✅ Converted to ${existingSplits.length} SplitBillModel objects',
          );
          for (int i = 0; i < existingSplits.length; i++) {
            final split = existingSplits[i];
            debugPrint('   Bill ${i + 1}: ${split.name} = Rp ${split.amount}');
            debugPrint('      Payments: ${split.payments.length} methods');
            for (var payment in split.payments) {
              debugPrint(
                '        - ${payment.paymentMethodName}: Rp ${payment.amount}',
              );
            }
          }
        }
      }

      if (!mounted) return;

      final result = await showDialog<dynamic>(
        context: context,
        barrierDismissible: true,
        builder: (context) => SplitBillDialog(
          orderDetail: orderDetail,
          repository: repository,
          invoiceNumber: orderDetail.orderNumber,
          discountAmount: orderDetail.discountAmount,
          serviceChargeRate: 0.05, // 5% SC
          taxRate: 0.10, // 10% PB1
          existingSplits: existingSplits, // Pass existing splits if available
        ),
      );

      // Handle result
      if (result != null && mounted) {
        // Reload orders list
        _loadOrders();

        // If result is Map with should_reopen flag, reopen the dialog
        if (result is Map && result['should_reopen'] == true) {
          // Wait a bit for data to be refreshed
          await Future.delayed(const Duration(milliseconds: 500));

          // Show success message if provided
          if (result['message'] != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(result['message']),
                backgroundColor: Colors.green,
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            );
          }

          // Reopen the dialog with updated data
          await _showSplitBillDialog(orderId);
        } else if (result == true) {
          // Normal close (from save split), just reload
          _loadOrders();
        }
      }
    } catch (e) {
      debugPrint('❌ Error showing split bill dialog: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '❌ Gagal membuka split bill: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Merge
  // ---------------------------------------------------------------------------

  void _toggleMergeMode() {
    setState(() {
      _isMergeMode = !_isMergeMode;
      if (!_isMergeMode) _selectedOrderIds.clear();
    });
  }

  void _toggleOrderSelection(String orderId) {
    setState(() {
      if (!_selectedOrderIds.remove(orderId)) {
        _selectedOrderIds.add(orderId);
      }
    });
  }

  Future<void> _showMergePaymentDialog() async {
    // TODO: Implement merge payment dialog
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Merge payment akan ditambahkan')),
    );
  }

  // Helper to parse amount safely
  int _parseAmount(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) {
      // Parse decimal string like "120000.00"
      final doubleValue = double.tryParse(value);
      return doubleValue?.toInt() ?? 0;
    }
    return (value as num).toInt();
  }

  Future<void> _showMergeConfirmation() async {
    if (_selectedOrderIds.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih minimal 2 order untuk digabung'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final repository = context.read<OrderRepository>();

      // Fetch full details for each selected order
      final List<Map<String, dynamic>> orderDetails = [];
      for (final orderId in _selectedOrderIds) {
        final detail = await repository.getOrderDetail(orderId);
        debugPrint('🔍 Order detail for $orderId: $detail');
        orderDetails.add(detail);
      }

      if (!mounted) return;

      // Close loading
      Navigator.pop(context);

      final currencyFormat = NumberFormat.currency(
        locale: 'id_ID',
        symbol: 'Rp ',
        decimalDigits: 0,
      );

      // Calculate totals from detailed data
      int totalItems = 0;
      int totalSubtotal = 0;
      int totalDiscount = 0;
      int totalServiceCharge = 0;
      int totalTax = 0;
      int grandTotal = 0;

      for (final detail in orderDetails) {
        debugPrint('🔍 Processing detail: $detail');
        final data = detail['data'] as Map<String, dynamic>;
        debugPrint('🔍 Data object: $data');

        final items = data['items'] as List? ?? [];
        final subtotal = _parseAmount(data['subtotal']);
        final discountTotal = _parseAmount(data['discount_total']);
        final serviceChargeTotal = _parseAmount(data['service_charge_total']);
        final taxTotal = _parseAmount(data['tax_total']);
        final total = _parseAmount(data['grand_total']);

        debugPrint('📊 Parsed values:');
        debugPrint('   Items: ${items.length}');
        debugPrint('   Subtotal: $subtotal');
        debugPrint('   Discount: $discountTotal');
        debugPrint('   Service Charge: $serviceChargeTotal');
        debugPrint('   Tax: $taxTotal');
        debugPrint('   Grand Total: $total');

        totalItems += items.length;
        totalSubtotal += subtotal;
        totalDiscount += discountTotal;
        totalServiceCharge += serviceChargeTotal;
        totalTax += taxTotal;
        grandTotal += total;
      }

      debugPrint('💰 Final totals:');
      debugPrint('   Total Items: $totalItems');
      debugPrint('   Total Subtotal: $totalSubtotal');
      debugPrint('   Total Discount: $totalDiscount');
      debugPrint('   Total Service Charge: $totalServiceCharge');
      debugPrint('   Total Tax: $totalTax');
      debugPrint('   Grand Total: $grandTotal');

      // Show confirmation dialog
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Konfirmasi Gabung Order'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Anda akan menggabungkan ${orderDetails.length} order:',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),

                // List each order with details
                ...orderDetails.map((detail) {
                  final data = detail['data'] as Map<String, dynamic>;
                  final orderNumber = data['order_number'] ?? '';
                  final tableNumber = data['table_number']?.toString() ?? '0';
                  final customerName = data['customer_name'] ?? '';
                  final items = data['items'] as List? ?? [];
                  final subtotal = _parseAmount(data['subtotal']);
                  final discountTotal = _parseAmount(data['discount_total']);
                  final serviceChargeTotal = _parseAmount(
                    data['service_charge_total'],
                  );
                  final orderTaxTotal = _parseAmount(data['tax_total']);
                  final orderTotal = _parseAmount(data['grand_total']);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue[200]!),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.receipt,
                              size: 16,
                              color: Colors.blue,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                orderNumber,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Meja $tableNumber • $customerName',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildDetailRow('Item', '${items.length} item'),
                        _buildDetailRow(
                          'Subtotal',
                          currencyFormat.format(subtotal),
                        ),
                        if (discountTotal > 0)
                          _buildDetailRow(
                            'Diskon',
                            currencyFormat.format(discountTotal),
                            isNegative: true,
                          ),
                        _buildDetailRow(
                          'Service Charge',
                          currencyFormat.format(serviceChargeTotal),
                        ),
                        _buildDetailRow(
                          'PB1',
                          currencyFormat.format(orderTaxTotal),
                        ),
                        const Divider(height: 8),
                        _buildDetailRow(
                          'Total',
                          currencyFormat.format(orderTotal),
                          isBold: true,
                        ),
                      ],
                    ),
                  );
                }),

                const Divider(height: 24, thickness: 2),

                // Grand totals
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange[300]!),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total Gabungan',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildDetailRow('Total Item', '$totalItems item'),
                      _buildDetailRow(
                        'Subtotal',
                        currencyFormat.format(totalSubtotal),
                      ),
                      if (totalDiscount > 0)
                        _buildDetailRow(
                          'Total Diskon',
                          currencyFormat.format(totalDiscount),
                          isNegative: true,
                        ),
                      _buildDetailRow(
                        'Service Charge',
                        currencyFormat.format(totalServiceCharge),
                      ),
                      _buildDetailRow('PB1', currencyFormat.format(totalTax)),
                      const Divider(height: 8),
                      _buildDetailRow(
                        'Grand Total',
                        currencyFormat.format(grandTotal),
                        isBold: true,
                        color: Colors.orange[800],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                Text(
                  'Semua item dari order-order ini akan digabung menjadi satu order.',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange[600],
                foregroundColor: Colors.white,
              ),
              child: const Text('Gabung'),
            ),
          ],
        ),
      );

      if (confirmed == true) {
        await _executeMergeOrders();
      }
    } catch (e) {
      if (!mounted) return;

      // Close loading if still open
      Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat detail order: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildDetailRow(
    String label,
    String value, {
    bool isBold = false,
    bool isNegative = false,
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
              fontSize: 12,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.normal,
              color: color ?? (isNegative ? Colors.red[700] : Colors.grey[700]),
            ),
          ),
          Text(
            isNegative ? '-$value' : value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
              color: color ?? (isNegative ? Colors.red[700] : Colors.black87),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _executeMergeOrders() async {
    try {
      final repository = context.read<OrderRepository>();

      // Convert selected order IDs to list
      final orderIdsList = _selectedOrderIds.toList();

      debugPrint('🔄 Merging ${orderIdsList.length} orders: $orderIdsList');

      // Call API to merge orders
      await repository.mergeOrders(orderIdsList);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Order berhasil digabung'),
          backgroundColor: Colors.green,
        ),
      );

      // Reset merge mode and reload orders
      setState(() {
        _isMergeMode = false;
        _selectedOrderIds.clear();
      });

      _loadOrders();
    } catch (e) {
      if (!mounted) return;

      debugPrint('❌ Failed to merge orders: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '❌ Gagal menggabungkan order: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Transfer table
  // ---------------------------------------------------------------------------

  Future<void> _showTransferTableDialog(
    String orderId,
    String currentTableNumber,
  ) async {
    try {
      final repository = context.read<OrderRepository>();
      final response = await repository.getTables();

      debugPrint('📊 getTables response: $response');

      // Backend returns: { success, message, data: { tables: [...], grouped: {...} } }
      final dynamic dataResponse = response['data'];
      List<dynamic> tables = [];

      if (dataResponse is Map) {
        // Check if it has 'tables' key
        if (dataResponse['tables'] != null && dataResponse['tables'] is List) {
          tables = dataResponse['tables'] as List<dynamic>;
        } else if (dataResponse['grouped'] != null) {
          // If no 'tables' but has 'grouped', flatten all groups
          final grouped = dataResponse['grouped'] as Map<String, dynamic>;
          grouped.forEach((key, value) {
            if (value is List) {
              tables.addAll(value);
            }
          });
        }
      } else if (dataResponse is List) {
        tables = dataResponse;
      }

      if (!mounted) return;

      if (tables.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada data meja tersedia')),
        );
        return;
      }

      final selectedTable = await showTransferTableDialog(
        context,
        currentTableNumber: currentTableNumber,
        tables: tables,
      );

      // selectedTable now contains the table ID (UUID)
      if (selectedTable != null) {
        await _transferTable(orderId, selectedTable);
      }
    } catch (e) {
      debugPrint('❌ Error in _showTransferTableDialog: $e');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal: ${e.toString()}')));
      }
    }
  }

  Future<void> _transferTable(String orderId, String newTableId) async {
    try {
      final repository = context.read<OrderRepository>();
      await repository.transferTable(orderId, newTableId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Berhasil transfer meja'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
        _loadOrders();
      }
    } catch (e) {
      if (mounted) {
        String errorMsg = e.toString();

        // Parse error message
        if (errorMsg.contains('Order not found')) {
          errorMsg = 'Pesanan tidak ditemukan';
        } else if (errorMsg.contains('Table not found')) {
          errorMsg = 'Meja tidak ditemukan';
        } else if (errorMsg.contains('not active')) {
          errorMsg = 'Meja tujuan tidak aktif';
        } else if (errorMsg.contains('Cannot transfer')) {
          errorMsg = 'Tidak dapat transfer meja. Periksa status pesanan.';
        } else {
          // Keep original error for debugging
          errorMsg = errorMsg.replaceAll('Exception: ', '');
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Processing queue
  // ---------------------------------------------------------------------------

  Future<void> _markAsProcessing(String orderId) async {
    if (_isProcessingQueue) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Mohon tunggu...')));
      return;
    }

    if (_processingOrders.contains(orderId)) return;

    setState(() => _processingOrders.add(orderId));

    _processingQueue.add(orderId);

    if (!_isProcessingQueue) {
      _processQueue();
    }
  }

  Future<void> _processQueue() async {
    if (_processingQueue.isEmpty) {
      _isProcessingQueue = false;
      return;
    }

    _isProcessingQueue = true;

    while (_processingQueue.isNotEmpty) {
      final orderId = _processingQueue.removeAt(0);

      try {
        final repository = context.read<OrderRepository>();
        await repository.markDishAsProcessing(orderId);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Pesanan berhasil diproses! (${_processingQueue.length} tersisa)',
              ),
            ),
          );
          _loadOrders();
        }
      } catch (e) {
        debugPrint('❌ Failed to process order $orderId: $e');
      } finally {
        if (mounted) {
          setState(() => _processingOrders.remove(orderId));
        }
      }

      if (_processingQueue.isNotEmpty) {
        await Future.delayed(const Duration(seconds: 1));
      }
    }

    _isProcessingQueue = false;
  }

  // ---------------------------------------------------------------------------
  // Process Order (Update Status to Processing)
  // ---------------------------------------------------------------------------

  Future<void> _processOrder(String orderId) async {
    if (_processingOrders.contains(orderId)) return;

    setState(() => _processingOrders.add(orderId));

    try {
      final repository = context.read<OrderRepository>();

      debugPrint('📋 [PROSES] Processing order: $orderId');

      // Update order status to "processing"
      debugPrint('📋 [PROSES] Updating order status to "processing"...');
      await repository.updateOrderStatus(
        orderId,
        'processing',
        notes: 'Pesanan diterima dan sedang diproses',
      );
      debugPrint('✅ [PROSES] Order status updated');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Pesanan berhasil diproses'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }

      // Fetch full order detail from API (has category_name in items)
      debugPrint('📋 [PROSES] Fetching full order detail from API...');
      final detailResponse = await repository.getOrderDetail(orderId);

      if (detailResponse['success'] != true || detailResponse['data'] == null) {
        throw Exception('Failed to get order detail');
      }

      final orderDetail = detailResponse['data'] as Map<String, dynamic>;
      final items = (orderDetail['items'] as List?) ?? [];

      if (items.isEmpty) {
        debugPrint('⚠️ [PROSES] No items in order for printing');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('⚠️ Tidak ada item untuk print'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }

      // Prepare order data for printing (dari API response yang lengkap)
      final orderData = {
        'order_number': orderDetail['order_number'] ?? orderId,
        'table_number': orderDetail['table_number']?.toString() ?? 'N/A',
        'items': items.map((item) {
          final catName = (item['category_name'] ?? '').toString().trim();
          final productName =
              item['product_name'] ?? item['current_product_name'] ?? 'Unknown';
          final qty = item['qty'] ?? 1;

          debugPrint(
            '📋 [PROSES] Item - Product: "$productName", Category: "$catName", Qty: $qty',
          );

          // Extract variants if available
          List<Map<String, dynamic>>? variants;
          if (item['variants'] is List &&
              (item['variants'] as List).isNotEmpty) {
            variants = List<Map<String, dynamic>>.from(
              item['variants'] as List,
            );
          }

          return {
            'product_name': productName,
            'category_name': catName.isEmpty ? 'Uncategorized' : catName,
            'qty': qty,
            'variants': variants,
            'notes': item['notes'] ?? '',
          };
        }).toList(),
      };

      debugPrint(
        '📋 [PROSES] ✅ Order data ready (${orderData['items'].length} items)',
      );

      // Print checker + kitchen items
      debugPrint('📋 [PROSES] Starting print process...');
      await _printCheckerAndKitchenItems(orderId, orderData);

      if (mounted) {
        _loadOrders();
      }
    } catch (e) {
      debugPrint('❌ Failed to process order $orderId: $e');
      debugPrint('❌ [PROSES ERROR] Stack: ${StackTrace.current}');
      if (mounted) {
        String errorMsg = e.toString().replaceAll('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $errorMsg'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _processingOrders.remove(orderId));
      }
    }
  }

  Future<void> _completeOrder(String orderId) async {
    try {
      final repository = context.read<OrderRepository>();
      await repository.updateOrderStatus(orderId, 'paid');

      debugPrint('✅ Order $orderId selesai (status: paid)');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Order selesai'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
      _loadOrders();
    } catch (e) {
      debugPrint('❌ Gagal menyelesaikan order $orderId: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '❌ Gagal menyelesaikan order: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Print Bill Dialog
  // ---------------------------------------------------------------------------

  Future<void> _showPrintBillDialog(String orderId, String billType) async {
    // First, show dialog to select bill type
    final selectedBillType = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 260, maxHeight: 240),
          child: AlertDialog(
            titlePadding: const EdgeInsets.all(12),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            actionsPadding: const EdgeInsets.all(8),
            title: const Text(
              'Pilih Tipe Bill',
              style: TextStyle(fontSize: 16),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.maxFinite,
                    height: 36,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, 'open'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.zero,
                      ),
                      child: const Text(
                        'Open Bill',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.maxFinite,
                    height: 36,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, 'close'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.zero,
                      ),
                      child: const Text(
                        'Close Bill',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Batal', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ),
      ),
    );

    if (selectedBillType == null) return;

    // For Open Bill and Close Bill, print directly once (no quantity dialog)
    if (!mounted) return;
    await _printBill(orderId, selectedBillType);
  }

  Future<void> _printBill(String orderId, String billType) async {
    try {
      debugPrint(
        '🖨️ [PRINT BILL] Printing $billType bill for order: $orderId',
      );

      // Fetch order detail
      final repository = context.read<OrderRepository>();
      final orderDetail = await repository.getOrderDetailObject(orderId);

      debugPrint(
        '🖨️ [BILL FETCH] Order detail fetched: ${orderDetail.orderNumber}',
      );

      // Get cashier or chacker printer
      final printerRepo = PrinterRepository();
      PrinterConfig? targetPrinter;

      try {
        final allPrinters = await printerRepo.getPrinters();
        targetPrinter = allPrinters.firstWhere(
          (p) => p.type.toLowerCase() == 'chacker' && p.isEnabled,
        );
        debugPrint(
          '🖨️ [BILL PRINTER] Found CHACKER printer: ${targetPrinter.name}',
        );
      } catch (e) {
        // Fallback to cashier
        debugPrint('🖨️ [BILL PRINTER] No chacker, falling back to cashier');
        targetPrinter = await printerRepo.getCashierPrinter();
      }

      if (targetPrinter == null || !targetPrinter.isEnabled) {
        debugPrint('⚠️ [BILL] No valid printer found');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Tidak ada printer cashier/chacker yang aktif'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      debugPrint(
        '🖨️ [BILL PRINTER] Target: ${targetPrinter.name} (${targetPrinter.ip}:${targetPrinter.port})',
      );

      // Format bill using professional ReceiptFormatter
      debugPrint('🖨️ [BILL FORMAT] Formatting $billType bill...');
      final billText = await _formatBill(orderDetail, billType);

      debugPrint(
        '🖨️ [BILL TEXT] Generated bill (${billType.toUpperCase()}), length: ${billText.length} chars',
      );
      debugPrint('🖨️ [BILL PREVIEW]:\n$billText\n[END PREVIEW]');

      // Convert to ESC/POS bytes (with image support)
      debugPrint('🖨️ [BILL BYTES] Converting to ESC/POS format...');
      final data = await _textToPrinterBytesWithImage(billText);
      debugPrint('🖨️ [BILL BYTES] Total bytes: ${data.length}');

      // Send to printer
      debugPrint('🖨️ [BILL SEND] Sending to ${targetPrinter.name}...');
      final success = await _sendToKitchenPrinter(targetPrinter, data);

      if (!mounted) return;

      if (success) {
        debugPrint(
          '✅ [BILL SUCCESS] ${billType.toUpperCase()} bill printed successfully',
        );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Print ${billType.toUpperCase()} Bill berhasil dikirim',
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      } else {
        debugPrint('❌ [BILL FAILED] Failed to send bill to printer');
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Gagal mengirim bill ke printer'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Error printing bill: $e');
      debugPrint('❌ Stack trace: ${StackTrace.current}');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '❌ Error: ${e.toString().replaceAll('Exception: ', '')}',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Format bill receipt as Open Bill or Close Bill using ReceiptFormatter (professional format)
  Future<String> _formatBill(OrderDetail orderDetail, String billType) async {
    try {
      // Get store details for receipt header
      String? storeAddress;
      String? storePhone;
      String? storeLogoUrl;
      String storeName = orderDetail.storeName;
      try {
        final storeRepo = StoreRepository(dioClient: DioClient());
        final store = await storeRepo.getStoreDetails();
        storeName = store.name ?? orderDetail.storeName;
        storeAddress = store.address;
        storePhone = store.phone;
        storeLogoUrl = store.logoUrl;
      } catch (e) {
        debugPrint('⚠️ Could not fetch store details: $e');
      }

      // Convert items to CartItemData format
      final cartItems = orderDetail.items.map((item) {
        return CartItemData(
          name: item.productName,
          quantity: item.quantity.toInt(),
          price: item.unitPrice.toDouble(),
          variants: item.variants
              ?.map((v) => {'option_name': '${v.groupName}: ${v.optionName}'})
              .toList(),
        );
      }).toList();

      // Get financial info
      final subtotal = orderDetail.baseAmount.toDouble();
      final discount = orderDetail.discountAmount.toDouble();

      // Get taxes and service charge dari API - breakdown individual items
      double tax = 0;
      double serviceCharge = 0;

      // Loop through taxes to separate service charge and actual taxes
      for (var taxItem in orderDetail.taxes) {
        final nameLower = taxItem.name.toLowerCase();
        if (nameLower.contains('service') ||
            nameLower.contains('sc') ||
            nameLower.contains('service charge')) {
          serviceCharge += taxItem.amount.toDouble();
        } else {
          tax += taxItem.amount.toDouble();
        }
      }

      // Format receipt based on bill type
      String receiptText;
      if (billType.toLowerCase() == 'open') {
        // OPEN BILL - professional format matching create_order_page
        receiptText = ReceiptFormatter.formatCashierReceipt(
          orderId: orderDetail.orderNumber,
          orderTime: DateTime.parse(orderDetail.createdAt),
          tableNumber: orderDetail.tableNumber,
          customerName: orderDetail.customerName,
          customerPhone: orderDetail.customerPhone,
          orderMethod: orderDetail.orderMethod,
          items: cartItems,
          subtotal: subtotal,
          serviceCharge: serviceCharge,
          tax: tax,
          discount: discount,
          promoDiscount: 0,
          grandTotal: orderDetail.totalAmount.toDouble(),
          storeName: storeName,
          storeAddress: storeAddress,
          storePhone: storePhone,
          logoUrl: storeLogoUrl,
          billStatus: 'OPEN BILL',
        );
      } else {
        // CLOSE BILL - same format as OPEN BILL but with payment info
        receiptText = ReceiptFormatter.formatCashierReceipt(
          orderId: orderDetail.orderNumber,
          orderTime: DateTime.parse(orderDetail.createdAt),
          tableNumber: orderDetail.tableNumber,
          customerName: orderDetail.customerName,
          customerPhone: orderDetail.customerPhone,
          orderMethod: orderDetail.orderMethod,
          items: cartItems,
          subtotal: subtotal,
          serviceCharge: serviceCharge,
          tax: tax,
          discount: discount,
          promoDiscount: 0,
          grandTotal: orderDetail.totalAmount.toDouble(),
          storeName: storeName,
          storeAddress: storeAddress,
          storePhone: storePhone,
          logoUrl: storeLogoUrl,
          billStatus: 'CLOSE BILL',
        );

        // Add payment section for CLOSE BILL
        // Add payment section for CLOSE BILL
        debugPrint(
          '💳 Payment methods count: ${orderDetail.paymentMethods.length}',
        );

        if (orderDetail.paymentMethods.isNotEmpty) {
          final buffer = StringBuffer(receiptText);
          buffer.writeln('');
          buffer.writeln('==========================================');
          buffer.writeln('METODE PEMBAYARAN');
          buffer.writeln('==========================================');

          // Format each payment method with alignment
          int totalPaid = 0;
          for (final payment in orderDetail.paymentMethods) {
            final methodName = payment.method.isNotEmpty
                ? payment.method
                : 'Unknown';
            final amount = payment.amount;
            totalPaid += amount;

            // Use ReceiptFormatter.formatCurrency for consistent formatting
            final amountStr = ReceiptFormatter.formatCurrency(
              amount.toDouble(),
            );

            // Left-right align: method name on left, Rp amount on right
            final leftPart = methodName;
            final rightPart = 'Rp $amountStr';
            final totalLen = leftPart.length + rightPart.length;
            final spaces = ' ' * (42 - totalLen).clamp(1, 42);

            buffer.writeln('$leftPart$spaces$rightPart');
            debugPrint('   💰 $methodName: Rp $amountStr');

            // If CASH payment, show tendered amount and change
            if (methodName.toUpperCase().contains('CASH') ||
                methodName.toUpperCase().contains('TUNAI')) {
              if (payment.tenderedAmount != null &&
                  payment.tenderedAmount! > 0) {
                final tenderedStr = ReceiptFormatter.formatCurrency(
                  payment.tenderedAmount!.toDouble(),
                );
                buffer.writeln('  Uang Diterima    : Rp $tenderedStr');
                debugPrint('      Uang diterima: Rp $tenderedStr');
              }

              if (payment.changeAmount != null && payment.changeAmount! > 0) {
                final changeStr = ReceiptFormatter.formatCurrency(
                  payment.changeAmount!.toDouble(),
                );
                buffer.writeln('  Uang Kembalian   : Rp $changeStr');
                debugPrint('      Uang kembalian: Rp $changeStr');
              }
            }
          }

          buffer.writeln('==========================================');
          buffer.writeln('');
          buffer.writeln('✅ PEMBAYARAN BERHASIL');
          buffer.writeln('');
          buffer.writeln('Terima kasih atas pesanan Anda');
          buffer.writeln('Selamat menikmati');
          buffer.writeln('');
          buffer.writeln('==========================================');
          buffer.writeln('');

          receiptText = buffer.toString();
        } else {
          // No payment methods - order belum dibayar/ditutup
          debugPrint('⚠️ No payment methods - order not closed yet');
          final buffer = StringBuffer(receiptText);
          buffer.writeln('');
          buffer.writeln('==========================================');
          buffer.writeln('⚠️  STATUS: BELUM DITUTUP');
          buffer.writeln('==========================================');
          buffer.writeln('');
          receiptText = buffer.toString();
        }
      }

      return receiptText;
    } catch (e) {
      debugPrint('❌ Error formatting bill: $e');
      // Fallback to simple format if error
      return _formatBillSimple(orderDetail, billType);
    }
  }

  /// Simple bill format as fallback (if ReceiptFormatter fails)
  String _formatBillSimple(OrderDetail orderDetail, String billType) {
    final buffer = StringBuffer();
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    // Header
    buffer.writeln('==============================');
    if (billType.toLowerCase() == 'open') {
      buffer.writeln('        OPEN BILL');
    } else {
      buffer.writeln('        CLOSE BILL');
    }
    buffer.writeln('==============================');

    // Store & order info
    buffer.writeln('Toko   : ${orderDetail.storeName}');
    buffer.writeln('Order  : ${orderDetail.orderNumber}');
    buffer.writeln('Meja   : ${orderDetail.tableNumber}');
    buffer.writeln('Waktu  : ${orderDetail.createdAt.substring(0, 19)}');
    buffer.writeln('Customer: ${orderDetail.customerName}');
    buffer.writeln('');

    // Items section
    buffer.writeln('DAFTAR ITEM:');
    buffer.writeln('------------------------------');

    for (final item in orderDetail.items) {
      final productName = item.productName;
      final qty = item.quantity;
      final unitPrice = item.unitPrice;
      final totalPrice = item.totalPrice;

      final qtyStr = qty.toString();
      final unitStr = currencyFormat.format(unitPrice).replaceAll(' ', '');
      final totalStr = currencyFormat.format(totalPrice).replaceAll(' ', '');

      buffer.writeln('$qtyStr x $productName');

      final priceLine = '$unitStr x $qtyStr = $totalStr';
      if (priceLine.length <= 30) {
        final spaces = ' ' * (30 - priceLine.length);
        buffer.writeln('$spaces$priceLine');
      } else {
        buffer.writeln(priceLine);
      }
      buffer.writeln('');
    }

    buffer.writeln('------------------------------');

    // Totals section
    buffer.writeln('TOTAL ITEM : ${orderDetail.items.length}');
    buffer.writeln('');

    final baseStr = currencyFormat.format(orderDetail.baseAmount);
    buffer.writeln('Subtotal  : $baseStr');

    if (orderDetail.discountAmount > 0) {
      final discStr = currencyFormat.format(orderDetail.discountAmount);
      buffer.writeln('Diskon    : -$discStr');
    }

    if (orderDetail.taxAmount > 0) {
      final taxStr = currencyFormat.format(orderDetail.taxAmount);
      buffer.writeln('PB1 (10%) : $taxStr');
    }

    if (orderDetail.adjustmentAmount != 0) {
      final adjStr = currencyFormat.format(orderDetail.adjustmentAmount.abs());
      if (orderDetail.adjustmentAmount > 0) {
        buffer.writeln('Adjustment: +$adjStr');
      } else {
        buffer.writeln('Adjustment: -$adjStr');
      }
    }

    buffer.writeln('');
    buffer.writeln('==============================');

    final totalStr = currencyFormat.format(orderDetail.totalAmount);
    buffer.writeln('TOTAL     : $totalStr');

    buffer.writeln('==============================');

    if (billType.toLowerCase() == 'close') {
      buffer.writeln('');
      buffer.writeln('PEMBAYARAN:');
      buffer.writeln('------------------------------');

      if (orderDetail.paymentMethods.isNotEmpty) {
        for (final payment in orderDetail.paymentMethods) {
          final methodName = payment.method;
          final amount = payment.amount;
          final amountStr = currencyFormat.format(amount);
          buffer.writeln('$methodName   : $amountStr');
        }
      } else {
        buffer.writeln('Belum ada pembayaran');
      }

      buffer.writeln('');
      buffer.writeln('Status   : CLOSED');
      buffer.writeln('==============================');
    } else {
      buffer.writeln('');
      buffer.writeln('Status   : OPEN');
      buffer.writeln('==============================');
    }

    buffer.writeln('');
    buffer.writeln('Terima kasih atas pesanan Anda');
    buffer.writeln('');
    buffer.writeln('');

    return buffer.toString();
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(70),
        child: AppBar(
          backgroundColor: Colors.white,
          elevation: 1,
          titleSpacing: 16,
          title: Row(
            children: [
              // Left side - Title
              const Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Daftar Pesanan',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              // Right side - Statistics cards
              Expanded(
                flex: 3,
                child: KeyedSubtree(
                  key: ValueKey(_statisticsKey),
                  child: _buildStatisticsCards(),
                ),
              ),
            ],
          ),
          actions: [
            // Toggle view button
            IconButton(
              icon: Icon(_isGridView ? Icons.view_list : Icons.grid_view),
              onPressed: () {
                setState(() {
                  _isGridView = !_isGridView;
                });
              },
              tooltip: _isGridView ? 'Tampilan Tabel' : 'Tampilan Card',
            ),
            if (_isCaptain)
              IconButton(
                icon: Icon(_isMergeMode ? Icons.close : Icons.merge_type),
                onPressed: _toggleMergeMode,
                tooltip: _isMergeMode ? 'Batalkan Merge' : 'Mode Merge',
              ),
            const SizedBox(width: 8),
          ],
        ),
      ),
      drawer: const AppDrawer(),
      body: SafeArea(
        child: Stack(
          children: [
            // Main content (table)
            _buildOrdersBody(),

            // Floating buttons at bottom right (above FAB)
            Positioned(
              bottom: 90,
              right: 16,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Reset/Refresh button
                  _buildIconOnlyFloatingButton(
                    icon: Icons.refresh,
                    tooltip: 'Refresh',
                    color: Colors.grey[600]!,
                    onPressed: () {
                      _loadOrders();
                    },
                  ),
                  const SizedBox(height: 12),

                  // Report button - Sales Report
                  _buildIconOnlyFloatingButton(
                    icon: Icons.assessment,
                    tooltip: 'Sales Report',
                    color: Colors.purple[600]!,
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => const SalesReportDialog(),
                      );
                    },
                  ),
                  const SizedBox(height: 12),

                  // Merge/Gabung button
                  _buildIconOnlyFloatingButton(
                    icon: _isMergeMode
                        ? (_selectedOrderIds.isEmpty
                              ? Icons.close
                              : Icons.check_circle)
                        : Icons.call_merge,
                    tooltip: _isMergeMode
                        ? (_selectedOrderIds.isEmpty
                              ? 'Batal Gabung'
                              : 'Konfirmasi Gabung')
                        : 'Gabung Order',
                    color: _isMergeMode
                        ? (_selectedOrderIds.isEmpty
                              ? Colors.red[600]!
                              : Colors.green[600]!)
                        : Colors.orange[600]!,
                    onPressed: _isMergeMode && _selectedOrderIds.isNotEmpty
                        ? _showMergeConfirmation
                        : _toggleMergeMode,
                  ),
                ],
              ),
            ),

            // Main FAB (Create Order) at bottom right
            Positioned(
              bottom: 16,
              right: 16,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.blue[600],
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _navigateToCreate,
                    borderRadius: BorderRadius.circular(12),
                    child: const Tooltip(
                      message: 'Buat Pesanan Baru',
                      child: Center(
                        child: Icon(Icons.add, color: Colors.white, size: 28),
                      ),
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

  // ---------------------------------------------------------------------------
  // Build Statistics Cards
  // ---------------------------------------------------------------------------

  Widget _buildStatisticsCards() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _fetchStatistics(),
      builder: (context, snapshot) {
        debugPrint('🔍 FutureBuilder state: ${snapshot.connectionState}');
        debugPrint('🔍 Has error: ${snapshot.hasError}');
        debugPrint('🔍 Has data: ${snapshot.hasData}');
        if (snapshot.hasData) {
          debugPrint('🔍 Snapshot data: ${snapshot.data}');
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          debugPrint('❌ Error or no data: ${snapshot.error}');
          return const SizedBox();
        }

        final stats = snapshot.data!;
        debugPrint('📊 Stats to display:');
        debugPrint('   - total_orders_today: ${stats['total_orders_today']}');
        debugPrint('   - active_orders: ${stats['active_orders']}');
        debugPrint('   - revenue_today: ${stats['revenue_today']}');

        final currencyFormat = NumberFormat.currency(
          locale: 'id_ID',
          symbol: 'Rp ',
          decimalDigits: 0,
        );

        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            _buildStatCard(
              'Total Orders',
              '${stats['total_orders_today'] ?? 0}',
              Icons.receipt_long,
              Colors.blue[600]!,
            ),
            const SizedBox(width: 12),
            _buildStatCard(
              'Active Orders',
              '${stats['active_orders'] ?? 0}',
              Icons.pending_actions,
              Colors.orange[600]!,
            ),
            const SizedBox(width: 12),
            _buildStatCard(
              'Revenue Today',
              currencyFormat.format(stats['revenue_today'] ?? 0),
              Icons.attach_money,
              Colors.green[600]!,
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Build Icon Only Floating Button
  // ---------------------------------------------------------------------------

  Widget _buildIconOnlyFloatingButton({
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Tooltip(
            message: tooltip,
            child: Center(child: Icon(icon, size: 22, color: Colors.white)),
          ),
        ),
      ),
    );
  }

  Widget _buildOrdersBody() {
    return BlocBuilder<OrderBloc, OrderState>(
      builder: (context, state) {
        if (state is OrderLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state is OrderLoaded) {
          if (state.orders.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Tidak ada pesanan',
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                ],
              ),
            );
          }

          return Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  color: Colors.white,
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.only(right: 70),
                  child: OrdersDataTable(
                    orders: state.orders,
                    isMergeMode: _isMergeMode,
                    selectedOrderIds: _selectedOrderIds,
                    processingOrders: _processingOrders,
                    onToggleSelection: _toggleOrderSelection,
                    onDetail: _navigateToDetail,
                    onPay: (orderId) {
                      _openPaymentModal(orderId);
                    },
                    onTransfer: _showTransferTableDialog,
                    onProcess: _processOrder,
                    onComplete: _completeOrder,
                    onSplit: _showSplitBillDialog,
                    onEditItems: _navigateToEditItems,
                    isCaptain: _isCaptain,
                    onCancelOrder: _showCancelOrderDialog,
                    onPrint: _showPrintBillDialog,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.only(
                  right: 70,
                ), // Add padding for floating buttons
                child: OrdersPaginationBar(
                  total: state.metadata.total,
                  currentPage: _currentPage,
                  limit: _limit,
                  onPrevious: () {
                    setState(() => _currentPage--);
                    _loadOrders();
                  },
                  onNext: () {
                    setState(() => _currentPage++);
                    _loadOrders();
                  },
                ),
              ),
            ],
          );
        }

        return const SizedBox();
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Printing Methods
  // ---------------------------------------------------------------------------

  /// Print CHECKER + Kitchen Items dipanggil saat klik "Proses" button
  Future<void> _printCheckerAndKitchenItems(
    String orderId,
    Map<String, dynamic> orderData,
  ) async {
    try {
      debugPrint(
        '📋 [PRINT START] Print CHECKER + Kitchen Items untuk order: $orderId',
      );
      debugPrint('📋 Order data: ${orderData.toString()}');

      // Print CHECKER
      debugPrint('📋 [CHECKER] Starting checker print...');
      await _printChecker(orderId, orderData);

      // Print Kitchen Items
      debugPrint('🍳 [KITCHEN] Starting kitchen print...');
      await _printToKitchenPrinters(orderId, orderData);

      debugPrint('✅ [PRINT END] Checker + Kitchen Items printed successfully');
    } catch (e) {
      debugPrint('❌ [PRINT ERROR] Error printing checker + kitchen: $e');
      debugPrint('❌ [PRINT ERROR] Stack trace: ${StackTrace.current}');
    }
  }

  /// Print CHECKER - ringkasan semua item (1x saja, ke cashier printer atau chacker printer jika ada)
  Future<void> _printChecker(
    String orderId,
    Map<String, dynamic> orderData,
  ) async {
    try {
      debugPrint(
        '📋 [CHECKER INIT] Preparing CHECKER print (summary of all items)',
      );

      final printerRepo = PrinterRepository();
      debugPrint('📋 [CHECKER REPO] Fetching printers...');

      // Cek apakah ada printer tipe "chacker", jika ada gunakan itu, jika tidak gunakan cashier
      PrinterConfig? targetPrinter;

      // Try to get chacker printer first (jika ada)
      try {
        final allPrinters = await printerRepo.getPrinters();
        targetPrinter = allPrinters.firstWhere(
          (p) => p.type.toLowerCase() == 'chacker' && p.isEnabled,
        );
        debugPrint('✅ [CHECKER] Found CHACKER printer: ${targetPrinter.name}');
      } catch (e) {
        // Fallback ke cashier printer
        debugPrint(
          '📋 [CHECKER] No chacker printer found, falling back to cashier printer',
        );
        targetPrinter = await printerRepo.getCashierPrinter();
      }

      debugPrint('📋 [CHECKER PRINTER] Target printer result: $targetPrinter');

      if (targetPrinter == null) {
        debugPrint('⚠️ [CHECKER] No target printer found (chacker or cashier)');
        return;
      }

      if (!targetPrinter.isEnabled) {
        debugPrint(
          '⚠️ [CHECKER] Target printer is DISABLED (isEnabled: ${targetPrinter.isEnabled})',
        );
        return;
      }

      debugPrint(
        '✅ [CHECKER] Target printer found: ${targetPrinter.name} (${targetPrinter.ip}:${targetPrinter.port})',
      );

      // Format checker menggunakan CheckerFormatter
      final items = (orderData['items'] as List?) ?? [];
      debugPrint('📋 [CHECKER] Total items in order: ${items.length}');

      final itemList = items.map((item) {
        debugPrint(
          '📋 [CHECKER ITEM] Processing: ${item['product_name']} (${item['category_name']})',
        );
        debugPrint('📋 [CHECKER VARIANTS] Variants data: ${item['variants']}');
        return {
          'category_name': item['category_name'] ?? 'Lainnya',
          'product_name': item['product_name'] ?? 'Unknown',
          'qty': item['qty'] ?? 0,
          'variants': item['variants'] ?? [],
        };
      }).toList();

      debugPrint(
        '📋 [CHECKER FORMAT] Formatting checker summary with Mandarin support...',
      );
      final checkerText = CheckerFormatter.formatCheckerSummaryWithMandarin(
        orderNumber: orderData['order_number'] ?? orderId,
        tableNumber: orderData['table_number']?.toString() ?? 'N/A',
        items: itemList,
      );

      debugPrint(
        '📋 [CHECKER TEXT] Generated text length: ${checkerText.length} chars',
      );
      debugPrint('📋 [CHECKER TEXT PREVIEW]:\n$checkerText\n[END PREVIEW]');

      // Convert checker text to image (support Mandarin)
      debugPrint('📄 Converting checker to image...');
      final imageData = await ImagePrinterService.convertCheckerToImage(
        checkerText: checkerText,
        paperWidthMm: double.parse(targetPrinter.paperWidth ?? '80'),
        dpiScale: 1.5,
      );

      if (imageData == null) {
        debugPrint(
          '❌ Failed to convert checker to image, falling back to text print',
        );
        // Fallback ke text printing
        final data = _textToPrinterBytes(checkerText);
        final success = await _sendToKitchenPrinter(targetPrinter, data);
        if (success) {
          debugPrint(
            '✅ [CHECKER SUCCESS] CHECKER printed ke ${targetPrinter.name} (text fallback)',
          );
        }
        return;
      }

      debugPrint('✅ Checker converted to image (${imageData.length} bytes)');

      // Send image to printer
      debugPrint(
        '📋 [CHECKER SEND] Sending image to printer ${targetPrinter.name}...',
      );
      final success = await NetworkPrinterService.sendImageToPrinter(
        printerIp: targetPrinter.ip,
        printerPort: int.parse(targetPrinter.port),
        imageData: imageData,
        cutPaper: true,
        copies: 1,
      );

      if (success) {
        debugPrint(
          '✅ [CHECKER SUCCESS] CHECKER printed ke ${targetPrinter.name} (1x saja)',
        );
      } else {
        debugPrint('❌ [CHECKER FAILED] Failed to print CHECKER to printer');
      }
    } catch (e) {
      debugPrint('❌ [CHECKER ERROR] Error in checker printing: $e');
      debugPrint('❌ [CHECKER ERROR] Stack trace: ${StackTrace.current}');
    }
  }

  /// Print ke kitchen printers - hanya kategori yang terhubung di device ini
  /// Jika device punya printer Sate → print 1x per item Sate saja
  /// 10 items Sate = 10x print
  Future<void> _printToKitchenPrinters(
    String orderId,
    Map<String, dynamic> orderData,
  ) async {
    try {
      debugPrint(
        '🍳 [KITCHEN INIT] Starting kitchen print - akan print per item ke printer yang terhubung',
      );

      final printerRepo = PrinterRepository();

      if (orderData['items'] == null || (orderData['items'] as List).isEmpty) {
        debugPrint('⚠️ [KITCHEN] Tidak ada items untuk diprint');
        return;
      }

      debugPrint(
        '🍳 [KITCHEN ITEMS] Total items to process: ${(orderData['items'] as List).length}',
      );

      // Get semua printer yang aktif di device ini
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

      for (var item in orderData['items'] as List) {
        final categoryName = (item['category_name'] ?? 'Uncategorized')
            .toString()
            .trim();
        final productName = item['product_name'] ?? 'Unknown';
        final qty = item['qty'] ?? 0;
        final notes = item['notes'];

        debugPrint(
          '🍳 [KITCHEN MATCH] Matching item: $qty x $productName (Category: "$categoryName")',
        );

        if (categoryName == 'Uncategorized' || categoryName.isEmpty) {
          debugPrint(
            '⚠️ [KITCHEN SKIP] Category is uncategorized/empty - skipping this item',
          );
          debugPrint(
            '⚠️ [KITCHEN SKIP] Backend must return category_name in order items',
          );
          totalSkipped++;
          continue;
        }

        // Check apakah device punya printer untuk kategori ini
        PrinterConfig? matchingPrinter;
        try {
          matchingPrinter = availablePrinters.firstWhere(
            (p) =>
                (p.categoryName?.toLowerCase() == categoryName.toLowerCase() ||
                _getCategoryIdByName(p.categoryName ?? '') ==
                    _getCategoryIdByName(categoryName)),
          );
        } catch (e) {
          matchingPrinter = null;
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
            // Format checker untuk item ini menggunakan CheckerFormatter dengan Mandarin
            debugPrint(
              '🍳 [KITCHEN FORMAT] Formatting item checker with Mandarin...',
            );
            final checkerReceipt =
                CheckerFormatter.formatItemCheckerWithMandarin(
                  orderNumber: orderData['order_number'] ?? orderId,
                  tableNumber: orderData['table_number']?.toString() ?? 'N/A',
                  itemNumber: totalPrinted,
                  categoryName: categoryName,
                  productName: productName,
                  quantity: qty,
                  variants: item['variants'],
                  notes: notes,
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
              // Fallback ke text printing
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

  /// Get category ID dari category name
  String _getCategoryIdByName(String categoryName) {
    final id = categoryName.toLowerCase();
    debugPrint('🔄 [CATEGORY MAP] Mapping: "$categoryName" → "$id"');
    return id;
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

    // Remove image markers from text (thermal printers can't handle remote images easily)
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
}
