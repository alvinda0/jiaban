import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'dart:async';
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:image/image.dart' as img;

import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';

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
import '../../../data/models/order/order_response.dart' hide PaymentMethod;
import '../../widgets/payment_modal.dart';
import '../../widgets/split_bill_dialog.dart';
import '../../dialogs/move_item_dialog.dart';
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

  final Set<String> _printingOrders = {};
  final Map<String, Future<void>> _printerLocks = {};

  // Merge orders functionality
  final Set<String> _selectedOrderIds = {};
  bool _isMergeMode = false;

  // Queue for processing orders

  // View mode toggle
  bool _isGridView = false; // false = table view, true = grid view

  // Statistics key untuk force rebuild
  int _statisticsKey = 0;

  // Store current orders for move item dialog access
  List<dynamic> _currentOrders = [];

  // Filter states
  String _searchQuery = '';
  String? _selectedStatus;
  String? _selectedOrderType;
  DateTime? _dateFrom;
  DateTime? _dateTo;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadOrders();
    _checkUserRole();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Fetch Statistics
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> _fetchStatistics() async {
    final repository = context.read<OrderRepository>();
    return await repository.getTodayStatistics();
  }

  Future<T> _withPrinterLock<T>(PrinterConfig p, Future<T> Function() task) {
    final key = '${p.ip}:${p.port}';
    final prev = _printerLocks[key] ?? Future.value();
    final completer = Completer<T>();
    _printerLocks[key] = prev.then((_) async {
      try {
        completer.complete(await task());
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    return completer.future;
  }

  /// Kirim BANYAK job lewat SATU koneksi socket (tanpa connect/close per item)
  Future<bool> _sendBatchToPrinter(
    PrinterConfig printer,
    List<List<int>> jobs,
  ) {
    return _withPrinterLock<bool>(printer, () async {
      final port = int.tryParse(printer.port) ?? 9100;
      Socket? socket;
      bool allSent = false;
      try {
        socket = await Socket.connect(
          printer.ip,
          port,
          timeout: const Duration(seconds: 5),
        );
        socket.setOption(SocketOption.tcpNoDelay, true);

        const chunkSize = 2048;
        for (final data in jobs) {
          for (var i = 0; i < data.length; i += chunkSize) {
            final end = (i + chunkSize > data.length)
                ? data.length
                : i + chunkSize;
            socket.add(data.sublist(i, end));
            await socket.flush();
            await Future.delayed(const Duration(milliseconds: 5));
          }
          // jeda kecil antar job supaya buffer printer tidak overflow
          await Future.delayed(const Duration(milliseconds: 120));
        }
        allSent = true;

        await Future.delayed(const Duration(milliseconds: 300));
        await socket.close();
        await socket.done.timeout(const Duration(seconds: 3), onTimeout: () {});
        return true;
      } catch (e) {
        debugPrint('❌ [SOCKET BATCH] ${printer.name}: $e');
        return allSent; // kalau sudah terkirim semua, jangan dianggap gagal (cegah cetak ganda)
      } finally {
        socket?.destroy();
      }
    });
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
  // Filter Methods
  // ---------------------------------------------------------------------------

  Future<void> _showFilterDialog() async {
    if (!mounted) return;

    await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: StatefulBuilder(
          builder: (statefulContext, setDialogState) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.filter_list, color: Colors.blue[700]),
                const SizedBox(width: 12),
                const Text('Filter Orders', style: TextStyle(fontSize: 18)),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status filter
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: Colors.blue[700],
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Status',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          value: _selectedStatus,
                          decoration: InputDecoration(
                            hintText: 'All Status',
                            prefixIcon: Icon(
                              Icons.flag_circle,
                              color: Colors.blue[700],
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            filled: true,
                            fillColor: Colors.blue[50],
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('All Status'),
                            ),
                            const DropdownMenuItem(
                              value: 'pending',
                              child: Text('🔵 Pending'),
                            ),
                            const DropdownMenuItem(
                              value: 'processing',
                              child: Text('🟡 Processing'),
                            ),
                            const DropdownMenuItem(
                              value: 'completed',
                              child: Text('🟢 Completed'),
                            ),
                            const DropdownMenuItem(
                              value: 'cancelled',
                              child: Text('🔴 Cancelled'),
                            ),
                            const DropdownMenuItem(
                              value: 'paid',
                              child: Text('💚 Paid'),
                            ),
                          ].toList(),
                          onChanged: (value) =>
                              setDialogState(() => _selectedStatus = value),
                        ),
                      ],
                    ),
                  ),
                  // Order type filter
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.shopping_bag_outlined,
                              size: 18,
                              color: Colors.green[700],
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Order Type',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String?>(
                          value: _selectedOrderType,
                          decoration: InputDecoration(
                            hintText: 'All Types',
                            prefixIcon: Icon(
                              Icons.category,
                              color: Colors.green[700],
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            filled: true,
                            fillColor: Colors.green[50],
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('All Types'),
                            ),
                            const DropdownMenuItem(
                              value: 'dine_in',
                              child: Text('🍽️ Dine In'),
                            ),
                            const DropdownMenuItem(
                              value: 'takeaway',
                              child: Text('🛍️ Takeaway'),
                            ),
                            const DropdownMenuItem(
                              value: 'delivery',
                              child: Text('🚚 Delivery'),
                            ),
                          ].toList(),
                          onChanged: (value) =>
                              setDialogState(() => _selectedOrderType = value),
                        ),
                      ],
                    ),
                  ),
                  // Date range filter
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.date_range,
                              size: 18,
                              color: Colors.purple[700],
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Date Range',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        GestureDetector(
                          onTap: () =>
                              _selectDateFrom(statefulContext, setDialogState),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: _dateFrom != null
                                    ? Colors.purple[700]!
                                    : Colors.purple[200]!,
                                width: _dateFrom != null ? 2 : 1,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              color: Colors.purple[50],
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today,
                                  color: _dateFrom != null
                                      ? Colors.purple[700]
                                      : Colors.purple[300],
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'From',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.purple[600],
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _dateFrom != null
                                            ? '${_dateFrom!.day.toString().padLeft(2, '0')}/${_dateFrom!.month.toString().padLeft(2, '0')}/${_dateFrom!.year} ${_dateFrom!.hour.toString().padLeft(2, '0')}:${_dateFrom!.minute.toString().padLeft(2, '0')}'
                                            : 'Select date & time',
                                        style: TextStyle(
                                          color: _dateFrom != null
                                              ? Colors.black87
                                              : Colors.grey[500],
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_dateFrom != null)
                                  GestureDetector(
                                    onTap: () =>
                                        setDialogState(() => _dateFrom = null),
                                    child: Icon(
                                      Icons.close,
                                      color: Colors.purple[700],
                                      size: 20,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        GestureDetector(
                          onTap: () =>
                              _selectDateTo(statefulContext, setDialogState),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: _dateTo != null
                                    ? Colors.purple[700]!
                                    : Colors.purple[200]!,
                                width: _dateTo != null ? 2 : 1,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              color: Colors.purple[50],
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.calendar_today,
                                  color: _dateTo != null
                                      ? Colors.purple[700]
                                      : Colors.purple[300],
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'To',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.purple[600],
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _dateTo != null
                                            ? '${_dateTo!.day.toString().padLeft(2, '0')}/${_dateTo!.month.toString().padLeft(2, '0')}/${_dateTo!.year} ${_dateTo!.hour.toString().padLeft(2, '0')}:${_dateTo!.minute.toString().padLeft(2, '0')}'
                                            : 'Select date & time',
                                        style: TextStyle(
                                          color: _dateTo != null
                                              ? Colors.black87
                                              : Colors.grey[500],
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (_dateTo != null)
                                  GestureDetector(
                                    onTap: () =>
                                        setDialogState(() => _dateTo = null),
                                    child: Icon(
                                      Icons.close,
                                      color: Colors.purple[700],
                                      size: 20,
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
            actions: [
              TextButton.icon(
                onPressed: () {
                  setDialogState(() {
                    _searchQuery = '';
                    _searchController.clear();
                    _selectedStatus = null;
                    _selectedOrderType = null;
                    _dateFrom = null;
                    _dateTo = null;
                  });
                  Navigator.pop(dialogContext);
                  _currentPage = 1;
                  _loadOrders();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Reset'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.orange[700],
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  _currentPage = 1;
                  _loadOrders();
                },
                icon: const Icon(Icons.search),
                label: const Text('Apply'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[700],
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _selectDateFrom(
    BuildContext context,
    StateSetter setDialogState,
  ) async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _dateFrom ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (pickedDate != null && mounted) {
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_dateFrom ?? DateTime.now()),
        builder: (BuildContext context, Widget? child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          );
        },
      );
      if (pickedTime != null && mounted) {
        // Use the dialog's setState to rebuild only the dialog
        setDialogState(() {
          _dateFrom = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  Future<void> _selectDateTo(
    BuildContext context,
    StateSetter setDialogState,
  ) async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _dateTo ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (pickedDate != null && mounted) {
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_dateTo ?? DateTime.now()),
        builder: (BuildContext context, Widget? child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          );
        },
      );
      if (pickedTime != null && mounted) {
        // Use the dialog's setState to rebuild only the dialog
        setDialogState(() {
          _dateTo = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Load & filters
  // ---------------------------------------------------------------------------

  void _loadOrders() {
    // Convert DateTime to ISO string format for API
    // User input is in local time (UTC+7), convert to UTC for API and filtering
    final startDateString = _dateFrom != null
        ? _dateFrom!.subtract(const Duration(hours: 7)).toIso8601String()
        : null;
    final endDateString = _dateTo != null
        ? _dateTo!.subtract(const Duration(hours: 7)).toIso8601String()
        : null;

    debugPrint('═══════════════════════════════════════════════════════════');
    debugPrint('� [_loadOrders CALLED]');
    debugPrint('═══════════════════════════════════════════════════════════');
    debugPrint('📅 Filter state variables:');
    debugPrint('   _dateFrom: $_dateFrom');
    debugPrint('   _dateTo: $_dateTo');
    debugPrint('📅 Converted to ISO8601 strings:');
    debugPrint('   startDateString: $startDateString');
    debugPrint('   endDateString: $endDateString');
    debugPrint('📅 Other filters:');
    debugPrint('   Search: "$_searchQuery"');
    debugPrint('   Status: $_selectedStatus');
    debugPrint('   OrderType: $_selectedOrderType');
    debugPrint('═══════════════════════════════════════════════════════════');

    context.read<OrderBloc>().add(
      LoadOrders(
        page: _currentPage,
        limit: _limit,
        search: _searchQuery.isEmpty ? null : _searchQuery,
        method: null,
        statusPembayaran: null,
        status: _selectedStatus,
        orderType: _selectedOrderType,
        sortBy: null,
        startDate: startDateString,
        endDate: endDateString,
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

  Future<int> _sendJobsToPrinter(PrinterConfig printer, List<List<int>> jobs) {
    return _withPrinterLock<int>(printer, () async {
      final port = int.tryParse(printer.port) ?? 9100;
      Socket? socket;
      int sent = 0;
      try {
        socket = await Socket.connect(
          printer.ip,
          port,
          timeout: const Duration(seconds: 5),
        );
        socket.setOption(SocketOption.tcpNoDelay, true);

        const chunkSize = 2048;
        for (final data in jobs) {
          for (var i = 0; i < data.length; i += chunkSize) {
            final end = math.min(i + chunkSize, data.length);
            socket.add(data.sublist(i, end));
            await socket.flush();
            await Future.delayed(const Duration(milliseconds: 5));
          }
          sent++;
          // jeda proporsional ukuran data (gambar besar = butuh waktu cetak lebih lama)
          await Future.delayed(Duration(milliseconds: 400 + data.length ~/ 80));
        }
        await Future.delayed(const Duration(milliseconds: 500));
        await socket.close();
      } catch (e) {
        debugPrint(
          '❌ [SOCKET BATCH] ${printer.name}: $e (terkirim $sent/${jobs.length})',
        );
      } finally {
        socket?.destroy();
      }
      return sent;
    });
  }

  Future<bool> _sendToKitchenPrinter(
    PrinterConfig printer,
    List<int> data,
  ) async => (await _sendJobsToPrinter(printer, [data])) == 1;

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

            // Log the payload BEFORE sending to API
            debugPrint(
              '💰 [PAYMENT PAYLOAD] orderId: $orderId, method: ${method.code}, payable: $payable, received: $received, tendered: $tenderedAmount, change: $changeAmount, promo: $promoCode, voucher: $voucherCode',
            );
            debugPrint(
              '📤 [API CALL] addPayment(orderId: $orderId, amount: ${payable.toStringAsFixed(2)}, tenderedAmount: ${tenderedAmount.toInt()}, changeAmount: ${changeAmount.toInt()})',
            );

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
    double changeAmount, {
    String? billType, // If provided, print as bill instead of payment receipt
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

        // Format receipt - either as payment receipt or bill
        String receiptText;

        if (billType != null) {
          // Format as bill (Open Bill or Close Bill)
          // Pass store details to bill formatting
          receiptText = _formatBillReceipt(
            orderDetail,
            billType,
            storeName: storeName,
            storeAddress: storeAddress,
            storePhone: storePhone,
            logoUrl: storeLogoUrl,
          );
        } else {
          // Format as payment receipt
          // Need to recalculate SC and Tax if discount > 0
          double recalculatedSC = serviceCharge;
          double recalculatedTax = tax;
          double scRate = 0;
          double taxRate = 0;

          // Extract rates
          for (var taxItem in orderDetail.taxes) {
            final nameLower = taxItem.name.toLowerCase();
            if (nameLower.contains('service') ||
                nameLower.contains('sc') ||
                nameLower.contains('service charge')) {
              scRate += taxItem.rate.toDouble();
            } else {
              taxRate += taxItem.rate.toDouble();
            }
          }

          // Recalculate if discount > 0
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

          receiptText = ReceiptFormatter.formatPaymentReceipt(
            orderId: orderNumber,
            paymentTime: DateTime.parse(orderDetail.createdAt),
            totalAmount: orderDetail.totalAmount.toDouble(),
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

        // Send to printer with retry logic
        debugPrint(
          '🖨️ [PAYMENT RECEIPT] Sending to ${cashierPrinter.name}...',
        );

        int maxRetries = 5;
        int retryCount = 0;
        bool printSuccess = false;

        while (retryCount < maxRetries && !printSuccess) {
          if (retryCount > 0) {
            debugPrint(
              '🔄 [PAYMENT RECEIPT] Retry attempt $retryCount/$maxRetries',
            );
            await Future.delayed(Duration(milliseconds: 500 * retryCount));
          }

          try {
            final success = await _sendToKitchenPrinter(cashierPrinter, data);
            if (success) {
              printSuccess = true;
              debugPrint(
                '✅ [PAYMENT RECEIPT] Printed successfully to ${cashierPrinter.name}',
              );
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('✅ Receipt printed successfully'),
                    backgroundColor: Colors.green,
                    duration: Duration(seconds: 2),
                  ),
                );
              }
            } else {
              retryCount++;
              debugPrint(
                '❌ [PAYMENT RECEIPT] Send failed, retry count: $retryCount/$maxRetries',
              );
            }
          } catch (e) {
            retryCount++;
            debugPrint(
              '❌ [PAYMENT RECEIPT] Exception during send: $e (retry $retryCount/$maxRetries)',
            );
          }
        }

        if (!printSuccess) {
          debugPrint('❌ [PAYMENT RECEIPT] Failed after $maxRetries retries');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  '⚠️ Receipt print failed - printer may be offline',
                ),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 3),
              ),
            );
          }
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

            // Debug: Log bill amounts
            debugPrint('💰 Bill amounts:');
            debugPrint('   subtotal: ${bill['subtotal']}');
            debugPrint('   discount_total: ${bill['discount_total']}');
            debugPrint(
              '   service_charge_total: ${bill['service_charge_total']}',
            );
            debugPrint('   tax_total: ${bill['tax_total']}');
            debugPrint('   grand_total: ${bill['grand_total']}');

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

  // Show dialog to move items between split bills
  Future<void> _showMoveItemDialog(String orderId) async {
    try {
      final repository = context.read<OrderRepository>();

      debugPrint('🔄 Loading order detail for move item dialog: $orderId');

      // Fetch full order detail only once
      final orderDetail = await repository.getOrderDetailObject(orderId);

      if (!mounted) return;

      debugPrint('✅ Order detail loaded, opening move item dialog');

      // Show move item dialog
      final reloadNeeded = await showDialog<bool>(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) => MoveItemDialog(
          orderId: orderId,
          orderDetail: orderDetail,
          existingSplits: const [],
          repository: repository,
          allOrders: _currentOrders,
        ),
      );

      // Reload orders if transfer was successful
      if (reloadNeeded == true) {
        if (!mounted) return;
        debugPrint('🔄 Reloading orders after successful transfer');
        _loadOrders();
      }
    } catch (e) {
      debugPrint('❌ Error showing move item dialog: $e');
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString().replaceAll('Exception: ', '')}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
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

  // ---------------------------------------------------------------------------
  // Process Order (Update Status to Processing)
  // ---------------------------------------------------------------------------

  /// Track failed items untuk retry later
  final Map<String, List<Map<String, dynamic>>> _failedItems = {};

  /// Resume printing for failed items in an order
  Future<void> _resumePrintKitchen(
    String orderId,
    Map<String, dynamic> orderData, {
    bool silent = false,
  }) async {
    final failedList = _failedItems[orderId];
    if (failedList == null || failedList.isEmpty) {
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Tidak ada item yang perlu di-retry'),
            backgroundColor: Colors.green,
          ),
        );
      }
      return;
    }

    if (!silent && mounted) {
      final shouldResume = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Lanjut Print'),
          content: Text(
            'Kertas sudah dipasang?\n\nAkan print ulang ${failedList.length} item yang gagal.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Belum'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sudah, Lanjut'),
            ),
          ],
        ),
      );
      if (shouldResume != true) return;
    }

    final printerRepo = PrinterRepository();
    final availablePrinters = await printerRepo.getActiveKitchenPrinters();

    final stillFailed = <Map<String, dynamic>>[];
    int retryPrinted = 0;

    for (final item in failedList) {
      final rawCategoryName = (item['category_name'] ?? 'Uncategorized')
          .toString()
          .trim();
      final catLower = rawCategoryName.toLowerCase();

      PrinterConfig? matchingPrinter;
      for (final p in availablePrinters) {
        if ((p.categoryName ?? '').toLowerCase().trim() == catLower) {
          matchingPrinter = p;
          break;
        }
      }
      if (matchingPrinter == null) {
        stillFailed.add(item);
        continue;
      }

      bool ok = false;
      try {
        final checkerReceipt = CheckerFormatter.formatItemCheckerWithMandarin(
          orderNumber: orderData['order_number'] ?? orderId,
          tableNumber: orderData['table_number']?.toString() ?? 'N/A',
          itemNumber: item['item_number'] ?? 0,
          categoryName: rawCategoryName,
          productName: item['product_name'] ?? 'Unknown',
          quantity: item['qty'] ?? 0,
          orderTime: orderData['created_at'] != null
              ? DateTime.tryParse(orderData['created_at'].toString()) ??
                    DateTime.now()
              : DateTime.now(),
          variants: item['variants'],
          notes: item['notes'],
          customerName: orderData['customer_name']?.toString(),
        );

        final imageData = await ImagePrinterService.convertCheckerToImage(
          checkerText: checkerReceipt,
          paperWidthMm: double.parse(matchingPrinter.paperWidth),
          dpiScale: 1.5,
        ).timeout(const Duration(seconds: 25));

        if (imageData != null) {
          final raw = _imageToRawBytes(
            imageData,
            widthPx: _pxForPaper(matchingPrinter.paperWidth),
          );
          if (raw.isNotEmpty) {
            ok = await _sendToKitchenPrinter(matchingPrinter, raw);
          }
        }
      } catch (e) {
        debugPrint('❌ [RESUME] Error: $e');
      }

      if (ok) {
        retryPrinted++;
        debugPrint('✅ [RESUME] Sukses: ${item['product_name']}');
      } else {
        stillFailed.add(item);
        debugPrint('❌ [RESUME] Gagal lagi: ${item['product_name']}');
      }

      await Future.delayed(const Duration(milliseconds: 1000));
    }

    // Simpan HANYA yang masih gagal (yang sukses tidak dicetak ulang)
    if (stillFailed.isEmpty) {
      _failedItems.remove(orderId);
    } else {
      _failedItems[orderId] = stillFailed;
    }

    if (!silent && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Retry selesai: $retryPrinted sukses, ${stillFailed.length} gagal',
          ),
          backgroundColor: stillFailed.isEmpty ? Colors.green : Colors.orange,
        ),
      );
    }
  }

  /// Process order ketika user klik "Proses" button
  Future<void> _processOrder(String orderId) async {
    if (_processingOrders.contains(orderId) ||
        _printingOrders.contains(orderId))
      return;
    setState(() => _processingOrders.add(orderId));
    try {
      final repository = context.read<OrderRepository>();

      debugPrint('📋 [PROSES] Processing order: $orderId');

      // Accept order (change status to "processing")
      debugPrint('📋 [PROSES] Accepting order...');
      final acceptResponse = await repository.acceptOrder(orderId);
      debugPrint('✅ [PROSES] Order accepted');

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
        'customer_name': orderDetail['customer_name']?.toString() ?? '',
        'created_at':
            orderDetail['created_at'] ?? DateTime.now().toIso8601String(),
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
    // Prevent double submission
    if (_processingOrders.contains(orderId)) {
      debugPrint('⚠️ Order $orderId is already being completed');
      return;
    }

    setState(() => _processingOrders.add(orderId));

    try {
      final repository = context.read<OrderRepository>();
      debugPrint(
        '🔄 [_completeOrder] Updating order $orderId to paid status...',
      );

      final response = await repository.updateOrderStatus(orderId, 'paid');

      debugPrint('✅ [_completeOrder] Response received: $response');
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
    } finally {
      if (mounted) {
        setState(() => _processingOrders.remove(orderId));
      }
    }
  }

  /// DEBUG: Test printer connection
  Future<void> _testPrinterConnection() async {
    try {
      final printerRepo = PrinterRepository();
      final printers = await printerRepo.getActiveKitchenPrinters();

      if (printers.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Tidak ada kitchen printer'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      debugPrint('🧪 Testing ${printers.length} printer(s)...');

      for (final printer in printers) {
        debugPrint(
          '🧪 Testing: ${printer.name} (${printer.ip}:${printer.port})',
        );

        final success = await NetworkPrinterService.testPrinterConnection(
          printerIp: printer.ip,
          printerPort: int.parse(printer.port),
        );

        if (!mounted) return;

        if (success) {
          debugPrint('✅ Printer ${printer.name} OK');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Printer ${printer.name} Connected!'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        } else {
          debugPrint('❌ Printer ${printer.name} Failed');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ Printer ${printer.name} tidak respond'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ Test error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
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
          constraints: const BoxConstraints(maxWidth: 320, maxHeight: 300),
          child: AlertDialog(
            titlePadding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            actionsPadding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            title: const Text(
              'Pilih Tipe Bill',
              style: TextStyle(fontSize: 16),
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 300),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.maxFinite,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, 'open'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Open Bill',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.maxFinite,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, 'close'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Close Bill',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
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
    await _printPaymentReceipt(
      orderId,
      PaymentMethod('', '', Icons.receipt),
      0,
      0,
      0,
      billType: selectedBillType,
    );
  }

  /// Format bill receipt (Open Bill or Close Bill) with recalculated SC and Tax
  String _formatBillReceipt(
    OrderDetail orderDetail,
    String billType, {
    String storeName = '',
    String? storeAddress,
    String? storePhone,
    String? logoUrl,
  }) {
    // Convert items to CartItemData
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

    // Extract SC and Tax rates from API
    double tax = 0;
    double serviceCharge = 0;
    double scRate = 0;
    double taxRate = 0;

    for (var taxItem in orderDetail.taxes) {
      final nameLower = taxItem.name.toLowerCase();
      if (nameLower.contains('service') ||
          nameLower.contains('sc') ||
          nameLower.contains('service charge')) {
        serviceCharge += taxItem.amount.toDouble();
        scRate += taxItem.rate.toDouble();
      } else {
        tax += taxItem.amount.toDouble();
        taxRate += taxItem.rate.toDouble();
      }
    }

    // If discount > 0, recalculate SC and Tax based on discount-adjusted base
    if (discount > 0 && (scRate > 0 || taxRate > 0)) {
      final baseAfterDiscount = subtotal - discount;

      if (scRate > 0) {
        final recalculatedSc = baseAfterDiscount * (scRate / 100);
        debugPrint(
          '🖨️ [BILL SC RECALC] Original: $serviceCharge, Rate: $scRate%, Base before: $subtotal, Base after discount: $baseAfterDiscount, Recalculated: $recalculatedSc',
        );
        serviceCharge = recalculatedSc;
      }

      if (taxRate > 0) {
        final baseForTax = baseAfterDiscount + serviceCharge;
        final recalculatedTax = baseForTax * (taxRate / 100);
        debugPrint(
          '🖨️ [BILL TAX RECALC] Original: $tax, Rate: $taxRate%, Base before: $subtotal, Base after discount: $baseAfterDiscount, SC: $serviceCharge, Base for tax: $baseForTax, Recalculated: $recalculatedTax',
        );
        tax = recalculatedTax;
      }
    }

    // Calculate final total with recalculated values (LOCAL CALCULATION)
    final calculatedGrandTotal = subtotal - discount + tax + serviceCharge;

    // Get store details and order info
    final finalStoreName = storeName.isEmpty
        ? (orderDetail.storeName)
        : storeName;
    final finalStoreAddress = storeAddress ?? '';
    final finalStorePhone = storePhone ?? '';
    final finalLogoUrl = logoUrl ?? '';
    String orderMethod = orderDetail.orderMethod;
    String tableNumber = orderDetail.tableNumber;
    String customerName = orderDetail.customerName;
    String customerPhone = orderDetail.customerPhone;

    // Get payment info (tendered amount and change) dari first payment method
    // HANYA jika order sudah berstatus PAID (ada pembayaran)
    double? tenderedAmount;
    double? changeAmount;
    String paymentMethodName = '';

    debugPrint(
      '🖨️ [BILL DEBUG] Order status: ${orderDetail.status}, paymentMethods count: ${orderDetail.paymentMethods.length}',
    );

    // Hanya tampilkan payment info jika order sudah dibayar (status bukan "pending")
    final isPaid =
        orderDetail.status.toLowerCase() != 'pending' &&
        orderDetail.paymentMethods.isNotEmpty;

    if (isPaid) {
      final firstPayment = orderDetail.paymentMethods.first;
      paymentMethodName = firstPayment.method;

      debugPrint(
        '🖨️ [BILL DEBUG] Pembayaran ditemukan - method: ${firstPayment.method}, tenderedAmount: ${firstPayment.tenderedAmount}, changeAmount: ${firstPayment.changeAmount}',
      );

      if (firstPayment.tenderedAmount != null) {
        tenderedAmount = firstPayment.tenderedAmount!.toDouble();
      }
      if (firstPayment.changeAmount != null) {
        changeAmount = firstPayment.changeAmount!.toDouble();
      }
    } else {
      debugPrint(
        '🖨️ [BILL DEBUG] Status masih pending - Metode pembayaran tidak ditampilkan',
      );
    }

    debugPrint(
      '🖨️ [BILL DEBUG] Final values - isPaid: $isPaid, paymentMethod: $paymentMethodName, tendered: $tenderedAmount, change: $changeAmount',
    );

    // Format menggunakan ReceiptFormatter dengan format payment receipt
    // Jika belum dibayar (isPaid=false), paymentMethod akan kosong dan payment info tidak ditampilkan
    debugPrint(
      '🖨️ [BILL FORMAT] Memanggil formatPaymentReceipt dengan: method=$paymentMethodName, tendered=$tenderedAmount, change=$changeAmount',
    );
    return ReceiptFormatter.formatPaymentReceipt(
      orderId: orderDetail.orderNumber,
      paymentTime: DateTime.parse(orderDetail.createdAt),
      totalAmount: calculatedGrandTotal,
      paymentMethod: paymentMethodName,
      storeName: finalStoreName,
      storeAddress: finalStoreAddress,
      storePhone: finalStorePhone,
      logoUrl: finalLogoUrl,
      orderMethod: orderMethod,
      tableNumber: tableNumber,
      customerName: customerName,
      customerPhone: customerPhone,
      items: cartItems,
      subtotal: subtotal,
      discount: discount,
      serviceCharge: serviceCharge,
      tax: tax,
      tenderedAmount: tenderedAmount,
      changeAmount: changeAmount,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(80),
        child: AppBar(
          backgroundColor: Colors.white,
          elevation: 1,
          titleSpacing: 12,
          automaticallyImplyLeading: true,
          title: Row(
            children: [
              // Left - Title "Daftar Pesanan"
              const Text(
                'Daftar Pesanan',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(width: 16),
              // Right - Search box + Filter buttons
              Expanded(
                child: Row(
                  children: [
                    // Search box
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) {
                          setState(() => _searchQuery = value);
                        },
                        onSubmitted: (value) {
                          _currentPage = 1;
                          _loadOrders();
                        },
                        decoration: InputDecoration(
                          hintText: 'Cari order, pelanggan, meja...',
                          prefixIcon: const Icon(Icons.search, size: 18),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close, size: 16),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                    _currentPage = 1;
                                    _loadOrders();
                                  },
                                )
                              : null,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: const BorderSide(color: Colors.grey),
                          ),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Filter button
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.blue),
                        borderRadius: BorderRadius.circular(6),
                        color: Colors.blue.shade50,
                      ),
                      child: IconButton(
                        icon: const Icon(
                          Icons.tune,
                          color: Colors.blue,
                          size: 18,
                        ),
                        onPressed: _showFilterDialog,
                        tooltip: 'Filter',
                        constraints: const BoxConstraints.tightFor(
                          width: 38,
                          height: 38,
                        ),
                        padding: EdgeInsets.zero,
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Clear filters button
                    if (_selectedStatus != null ||
                        _selectedOrderType != null ||
                        _dateFrom != null ||
                        _dateTo != null)
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.red),
                          borderRadius: BorderRadius.circular(6),
                          color: Colors.red.shade50,
                        ),
                        child: IconButton(
                          icon: const Icon(
                            Icons.close,
                            color: Colors.red,
                            size: 16,
                          ),
                          onPressed: () {
                            setState(() {
                              _selectedStatus = null;
                              _selectedOrderType = null;
                              _dateFrom = null;
                              _dateTo = null;
                            });
                            _currentPage = 1;
                            _loadOrders();
                          },
                          tooltip: 'Clear Filters',
                          constraints: const BoxConstraints.tightFor(
                            width: 38,
                            height: 38,
                          ),
                          padding: EdgeInsets.zero,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            // Statistics cards
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                child: KeyedSubtree(
                  key: ValueKey(_statisticsKey),
                  child: _buildStatisticsCards(),
                ),
              ),
            ),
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
          // Store current orders for access in _showMoveItemDialog
          _currentOrders = state.orders;

          // Apply client-side date filtering if dates are selected
          List<Order> filteredOrders = state.orders;
          debugPrint('📊 Total orders from API: ${state.orders.length}');
          debugPrint('📊 Date filter active: FROM=$_dateFrom, TO=$_dateTo');

          if (_dateFrom != null || _dateTo != null) {
            try {
              debugPrint(
                '🔍 [CLIENT FILTER] Filtering ${state.orders.length} orders',
              );
              debugPrint(
                '   Filter range (Local UTC+7): FROM $_dateFrom TO $_dateTo',
              );

              filteredOrders =
                  state.orders.where((order) {
                        try {
                          final orderCreatedAtUTC = DateTime.parse(
                            order.createdAt,
                          );

                          // Filter dates are in local time (naive), convert to UTC for comparison
                          // Subtract 7 hours to get UTC equivalent, then mark as UTC-aware
                          final filterStartUTCValue = _dateFrom?.subtract(
                            const Duration(hours: 7),
                          );
                          final filterEndUTCValue = _dateTo?.subtract(
                            const Duration(hours: 7),
                          );

                          // Convert naive DateTime to UTC-aware by parsing as UTC string
                          final filterStartUTC = filterStartUTCValue != null
                              ? DateTime.parse(
                                  filterStartUTCValue.toIso8601String() + 'Z',
                                )
                              : null;
                          final filterEndUTC = filterEndUTCValue != null
                              ? DateTime.parse(
                                  filterEndUTCValue.toIso8601String() + 'Z',
                                )
                              : null;

                          debugPrint('   Checking order ${order.orderNumber}:');
                          debugPrint(
                            '      Order createdAt string: "${order.createdAt}"',
                          );
                          debugPrint(
                            '      Order time (UTC parsed): ${orderCreatedAtUTC.toIso8601String()}',
                          );
                          debugPrint(
                            '      Order time detailed: year=${orderCreatedAtUTC.year}, month=${orderCreatedAtUTC.month}, day=${orderCreatedAtUTC.day}, hour=${orderCreatedAtUTC.hour}, minute=${orderCreatedAtUTC.minute}, second=${orderCreatedAtUTC.second}, ms=${orderCreatedAtUTC.millisecond}',
                          );
                          debugPrint('      _dateFrom (local): $_dateFrom');
                          debugPrint('      _dateTo (local): $_dateTo');
                          debugPrint('      filterStartUTC: $filterStartUTC');
                          debugPrint(
                            '      filterStartUTC detailed: year=${filterStartUTC?.year}, month=${filterStartUTC?.month}, day=${filterStartUTC?.day}, hour=${filterStartUTC?.hour}, minute=${filterStartUTC?.minute}, second=${filterStartUTC?.second}',
                          );
                          debugPrint('      filterEndUTC: $filterEndUTC');
                          debugPrint(
                            '      filterEndUTC detailed: year=${filterEndUTC?.year}, month=${filterEndUTC?.month}, day=${filterEndUTC?.day}, hour=${filterEndUTC?.hour}, minute=${filterEndUTC?.minute}, second=${filterEndUTC?.second}',
                          );

                          bool matches = true;

                          // Check start date: order >= startDate (both in UTC)
                          if (filterStartUTC != null) {
                            final comparison = orderCreatedAtUTC.compareTo(
                              filterStartUTC,
                            );
                            final isBeforeStart = comparison < 0;
                            matches = matches && !isBeforeStart;
                            debugPrint(
                              '      COMPARE: $orderCreatedAtUTC vs $filterStartUTC',
                            );
                            debugPrint(
                              '      vs FROM (UTC): comparison=$comparison (${comparison < 0
                                  ? "BEFORE"
                                  : comparison == 0
                                  ? "EQUAL"
                                  : "AFTER"}), isBeforeStart=$isBeforeStart, matches=$matches',
                            );
                          }

                          // Check end date: order <= endDate (both in UTC)
                          if (filterEndUTC != null && matches) {
                            final comparison = orderCreatedAtUTC.compareTo(
                              filterEndUTC,
                            );
                            final isAfterEnd = comparison > 0;
                            matches = matches && !isAfterEnd;
                            debugPrint(
                              '      COMPARE: $orderCreatedAtUTC vs $filterEndUTC',
                            );
                            debugPrint(
                              '      vs TO (UTC): comparison=$comparison (${comparison < 0
                                  ? "BEFORE"
                                  : comparison == 0
                                  ? "EQUAL"
                                  : "AFTER"}), isAfterEnd=$isAfterEnd, matches=$matches',
                            );
                          }

                          if (matches) {
                            debugPrint('      ✅ INCLUDED');
                          } else {
                            debugPrint('      ❌ EXCLUDED');
                          }
                          return matches;
                        } catch (e) {
                          debugPrint('❌ Error parsing order date: $e');
                          return true;
                        }
                      }).toList()
                      as List<Order>;

              debugPrint(
                '🔍 [CLIENT FILTER] Result: ${filteredOrders.length} orders after filtering',
              );
            } catch (e) {
              debugPrint('❌ Error filtering orders: $e');
              filteredOrders = state.orders;
            }
          }

          if (filteredOrders.isEmpty) {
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
                    orders: filteredOrders,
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
                    onMoveItem: _showMoveItemDialog,
                    isCaptain: _isCaptain,
                    onCancelOrder: _showCancelOrderDialog,
                    onPrint: _showPrintBillDialog,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.only(right: 70),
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
  /// Run in background tanpa await - jangan block UI
  Future<void> _printCheckerAndKitchenItems(
    String orderId,
    Map<String, dynamic> orderData,
  ) async {
    try {
      debugPrint(
        '📋 [PRINT START] Print CHECKER + Kitchen Items untuk order: $orderId (Background)',
      );

      // Run printing in background - jangan block UI
      _doPrintCheckerAndKitchenItems(orderId, orderData).catchError((e) {
        debugPrint('❌ [PRINT ERROR] Background print error: $e');
      });

      debugPrint('✅ [PRINT QUEUED] Printing queued in background');
    } catch (e) {
      debugPrint('❌ [PRINT ERROR] Error queuing printer: $e');
      debugPrint('❌ [PRINT ERROR] Stack trace: ${StackTrace.current}');
    }
  }

  /// Actual printing logic (runs in background)
  Future<void> _doPrintCheckerAndKitchenItems(
    String orderId,
    Map<String, dynamic> orderData,
  ) async {
    if (!_printingOrders.add(orderId)) {
      debugPrint('⚠️ [PRINT] Order $orderId sedang diprint, skip');
      return;
    }
    try {
      debugPrint('📋 [PRINT SEQUENTIAL] Checker dulu, lalu kitchen...');

      // 1. Checker dulu (tunggu sampai selesai)
      await _printChecker(orderId, orderData);

      // 2. Baru print per item ke kitchen printer
      await _printToKitchenPrinters(orderId, orderData);

      debugPrint('✅ [PRINT SEQUENTIAL] Checker + kitchen selesai');
    } catch (e) {
      debugPrint('❌ [PRINT BG ERROR] $e');
    } finally {
      _printingOrders.remove(orderId);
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
        debugPrint('📋 [CHECKER] Total printers found: ${allPrinters.length}');
        for (var p in allPrinters) {
          debugPrint(
            '   - ${p.name} (type: ${p.type}, enabled: ${p.isEnabled})',
          );
        }

        targetPrinter = allPrinters.firstWhere(
          (p) => p.type.toLowerCase() == 'chacker' && p.isEnabled,
        );
        debugPrint('✅ [CHECKER] Found CHACKER printer: ${targetPrinter.name}');
      } catch (e) {
        // Fallback ke cashier printer
        debugPrint(
          '📋 [CHECKER] No chacker printer found, falling back to cashier printer. Error: $e',
        );
        try {
          targetPrinter = await printerRepo.getCashierPrinter();
          if (targetPrinter != null && targetPrinter.isEnabled) {
            debugPrint(
              '✅ [CHECKER] Using CASHIER printer as fallback: ${targetPrinter.name}',
            );
          } else {
            debugPrint('⚠️ [CHECKER] Cashier printer is null or disabled');
            targetPrinter = null;
          }
        } catch (e2) {
          debugPrint('❌ [CHECKER] Failed to get cashier printer: $e2');
          targetPrinter = null;
        }
      }

      debugPrint('📋 [CHECKER PRINTER] Target printer result: $targetPrinter');

      if (targetPrinter == null) {
        debugPrint('⚠️ [CHECKER] No target printer found (chacker or cashier)');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                '⚠️ Printer checker/kasir tidak tersedia. '
                'Silakan setup di Printer Settings',
              ),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      if (!targetPrinter.isEnabled) {
        debugPrint(
          '⚠️ [CHECKER] Target printer is DISABLED (isEnabled: ${targetPrinter.isEnabled})',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '⚠️ Printer "${targetPrinter.name}" disabled. '
                'Silakan enable di Printer Settings',
              ),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      debugPrint(
        '✅ [CHECKER] Target printer found: ${targetPrinter.name} (${targetPrinter.ip}:${targetPrinter.port})',
      );

      // Show dialog to select print count (1x, 2x, 3x)
      if (!mounted) {
        debugPrint(
          '⚠️ [CHECKER DIALOG] Widget is not mounted, cannot show dialog',
        );
        return;
      }

      debugPrint('📋 [CHECKER DIALOG] Showing print count selection dialog...');

      int selectedPrintCount = 1;
      final printOptions = [1, 2, 3];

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
                        'Order: ${orderData['order_number']}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Meja: ${orderData['table_number']}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Total Items: ${(orderData['items'] as List?)?.length ?? 0}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue[700],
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
        debugPrint('📋 [CHECKER DIALOG] User cancelled print dialog');
        return;
      }

      selectedPrintCount = result;
      debugPrint(
        '📋 [CHECKER DIALOG] User selected: $selectedPrintCount x print',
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
          'notes': item['notes'],
        };
      }).toList();

      int successCount = 0;

      for (int printCount = 1; printCount <= selectedPrintCount; printCount++) {
        debugPrint(
          '📋 [CHECKER FORMAT] Formatting checker summary with Mandarin support (Print $printCount/$selectedPrintCount)...',
        );
        final checkerText = CheckerFormatter.formatCheckerSummaryWithMandarin(
          orderNumber: orderData['order_number'] ?? orderId,
          tableNumber: orderData['table_number']?.toString() ?? 'N/A',
          items: itemList,
          orderTime: orderData['created_at'] != null
              ? DateTime.parse(orderData['created_at'].toString())
              : DateTime.now(),
          customerName: orderData['customer_name']?.toString(),
        );

        debugPrint(
          '📋 [CHECKER TEXT] Generated text length: ${checkerText.length} chars',
        );
        debugPrint('📋 [CHECKER TEXT PREVIEW]:\n$checkerText\n[END PREVIEW]');

        // Convert checker text to image (support Mandarin)
        debugPrint(
          '📄 Converting checker to image (Print $printCount/$selectedPrintCount)...',
        );
        final imageData = await ImagePrinterService.convertCheckerToImage(
          checkerText: checkerText,
          paperWidthMm: double.parse(targetPrinter.paperWidth),
          dpiScale: 1.5,
        );

        if (imageData == null) {
          debugPrint(
            '❌ Failed to convert checker to image (Print $printCount/$selectedPrintCount), falling back to text print',
          );
          // Fallback ke text printing
          final data = _textToPrinterBytes(checkerText);
          final success = await _sendToKitchenPrinter(targetPrinter, data);
          if (success) {
            successCount++;
            debugPrint(
              '✅ [CHECKER SUCCESS] CHECKER printed ke ${targetPrinter.name} (Print $printCount/$selectedPrintCount - text fallback)',
            );
          }
          continue;
        }

        debugPrint('✅ Checker converted to image (${imageData.length} bytes)');

        // Send image to printer
        debugPrint(
          '📋 [CHECKER SEND] Sending image to printer ${targetPrinter.name} (Print $printCount/$selectedPrintCount)...',
        );
        final raw = _imageToRawBytes(
          imageData,
          widthPx: _pxForPaper(targetPrinter.paperWidth),
        );

        if (raw.isEmpty) {
          debugPrint('❌ [CHECKER] Raster kosong, fallback ke text');
          final data = _textToPrinterBytes(checkerText);
          if (await _sendToKitchenPrinter(targetPrinter, data)) successCount++;
          continue;
        }

        final success = await _sendToKitchenPrinter(targetPrinter, raw);

        if (success) {
          successCount++;
          debugPrint(
            '✅ [CHECKER SUCCESS] CHECKER printed ke ${targetPrinter.name} (Print $printCount/$selectedPrintCount)',
          );
        } else {
          debugPrint(
            '❌ [CHECKER FAILED] Failed to print CHECKER to printer (Print $printCount/$selectedPrintCount)',
          );
        }
      }

      debugPrint(
        '🎯 [CHECKER END] Total printed: $successCount/$selectedPrintCount times',
      );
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
      final printerRepo = PrinterRepository();

      if (orderData['items'] == null || (orderData['items'] as List).isEmpty) {
        debugPrint('⚠️ [KITCHEN] Tidak ada items untuk diprint');
        return;
      }

      final itemsList = (orderData['items'] as List);

      // Cache printer list fetch (call API sekali saja, bukan per item)
      debugPrint('📋 [KITCHEN] Fetching available kitchen printers...');
      final availablePrinters = await printerRepo.getActiveKitchenPrinters();
      debugPrint(
        '📋 [KITCHEN] Found ${availablePrinters.length} kitchen printers',
      );

      if (availablePrinters.isEmpty) {
        debugPrint('ℹ️ [KITCHEN] Tidak ada kitchen printer di device ini');
        return;
      }

      int totalPrinted = 0;
      int totalSkipped = 0;
      int totalFailed = 0;
      int itemIndex = 0;
      const int maxRetries = 2;

      // Item yang gagal dikumpulkan di sini untuk di-retry
      final List<Map<String, dynamic>> failedThisRun = [];

      // Parse waktu order sekali saja
      DateTime orderTime = DateTime.now();
      if (orderData['created_at'] != null &&
          orderData['created_at'].toString().isNotEmpty) {
        try {
          orderTime = DateTime.parse(orderData['created_at'].toString());
        } catch (_) {}
      }

      // PHASE 1: Prepare all items (format text + match printers)
      debugPrint(
        '📋 [KITCHEN] PHASE 1: Preparing ${itemsList.length} items...',
      );
      final List<Map<String, dynamic>> itemsToProcess = [];

      for (var item in itemsList) {
        itemIndex++;

        final rawCategoryName = (item['category_name'] ?? 'Uncategorized')
            .toString()
            .trim();
        final categoryNameForMatching = rawCategoryName.toLowerCase();
        final productName = item['product_name'] ?? 'Unknown';
        final qty = item['qty'] ?? 0;
        final notes = item['notes'];

        if (categoryNameForMatching == 'uncategorized' ||
            categoryNameForMatching.isEmpty) {
          debugPrint(
            '⚠️ [KITCHEN SKIP $itemIndex] Kategori kosong: $productName',
          );
          totalSkipped++;
          continue;
        }

        // Cari printer yang cocok dengan kategori
        PrinterConfig? matchingPrinter;
        for (final p in availablePrinters) {
          if ((p.categoryName ?? '').toLowerCase().trim() ==
              categoryNameForMatching) {
            matchingPrinter = p;
            break;
          }
        }

        if (matchingPrinter == null) {
          totalSkipped++;
          debugPrint(
            '⏭️ [KITCHEN ITEM $itemIndex] SKIP - tidak ada printer untuk "$rawCategoryName"',
          );
          continue;
        }

        // Format teks tiket
        final checkerReceipt = CheckerFormatter.formatItemCheckerWithMandarin(
          orderNumber: orderData['order_number'] ?? orderId,
          tableNumber: orderData['table_number']?.toString() ?? 'N/A',
          itemNumber: itemIndex,
          categoryName: rawCategoryName,
          productName: productName,
          quantity: qty,
          orderTime: orderTime,
          variants: item['variants'],
          notes: notes,
          customerName: orderData['customer_name']?.toString(),
        );

        itemsToProcess.add({
          'itemIndex': itemIndex,
          'checkerReceipt': checkerReceipt,
          'matchingPrinter': matchingPrinter,
          'item': item,
        });
      }

      debugPrint(
        '📋 [KITCHEN] PHASE 1 complete: ${itemsToProcess.length} items ready',
      );

      // PHASE 2: convert gambar, dibatasi 3 sekaligus
      debugPrint('🖼️ [KITCHEN] Converting ${itemsToProcess.length} images...');
      const concurrency = 3;
      for (var i = 0; i < itemsToProcess.length; i += concurrency) {
        final slice = itemsToProcess.skip(i).take(concurrency).toList();
        await Future.wait(
          slice.map((d) async {
            final printer = d['matchingPrinter'] as PrinterConfig;
            try {
              final imgData = await ImagePrinterService.convertCheckerToImage(
                checkerText: d['checkerReceipt'] as String,
                paperWidthMm: double.parse(printer.paperWidth),
                dpiScale: 1.5,
              ).timeout(const Duration(seconds: 25), onTimeout: () => null);

              final raw = imgData == null
                  ? null
                  : _imageToRawBytes(
                      imgData,
                      widthPx: _pxForPaper(printer.paperWidth),
                    );
              d['bytes'] = (raw == null || raw.isEmpty) ? null : raw;
            } catch (e) {
              debugPrint(
                '❌ [KITCHEN ITEM ${d['itemIndex']}] convert error: $e',
              );
              d['bytes'] = null;
            }
          }),
        );
      }

      // PHASE 3: kelompokkan per printer, tiap printer 1 koneksi
      final Map<String, List<Map<String, dynamic>>> byPrinter = {};
      for (final d in itemsToProcess) {
        final p = d['matchingPrinter'] as PrinterConfig;
        byPrinter.putIfAbsent('${p.ip}:${p.port}', () => []).add(d);
      }

      await Future.wait(
        byPrinter.values.map((group) async {
          final printer = group.first['matchingPrinter'] as PrinterConfig;

          final ready = group.where((d) => d['bytes'] != null).toList();
          final convFailed = group.where((d) => d['bytes'] == null).toList();

          for (final d in convFailed) {
            totalFailed++;
            failedThisRun.add({
              ...Map<String, dynamic>.from(d['item'] as Map),
              'item_number': d['itemIndex'],
            });
          }

          var pending = List<Map<String, dynamic>>.from(ready);
          for (int attempt = 0; attempt < 4 && pending.isNotEmpty; attempt++) {
            if (attempt > 0)
              await Future.delayed(const Duration(milliseconds: 1500));
            final n = await _sendJobsToPrinter(
              printer,
              pending.map((d) => d['bytes'] as List<int>).toList(),
            );
            totalPrinted += n;
            pending = pending.sublist(n); // hanya sisanya yang diulang
          }

          for (final d in pending) {
            totalFailed++;
            failedThisRun.add({
              ...Map<String, dynamic>.from(d['item'] as Map),
              'item_number': d['itemIndex'],
            });
          }
        }),
      );

      debugPrint(
        '🎯 [KITCHEN END] ============================================',
      );
      debugPrint('🎯 [KITCHEN END] Total items: ${itemsList.length}');
      debugPrint('🎯 [KITCHEN END] Printed:     $totalPrinted ✅');
      debugPrint('🎯 [KITCHEN END] Skipped:     $totalSkipped ⏭️');
      debugPrint('🎯 [KITCHEN END] Failed:      $totalFailed ❌');
      debugPrint(
        '🎯 [KITCHEN END] ============================================',
      );

      if (totalPrinted + totalSkipped + totalFailed != itemsList.length) {
        debugPrint(
          '⚠️ [KITCHEN] Mismatch: printed=$totalPrinted skipped=$totalSkipped '
          'failed=$totalFailed total=${itemsList.length}',
        );
      }

      // ===== AUTO RETRY item yang gagal =====
      if (failedThisRun.isNotEmpty) {
        _failedItems[orderId] = failedThisRun;

        for (
          int round = 1;
          round <= 3 && (_failedItems[orderId]?.isNotEmpty ?? false);
          round++
        ) {
          debugPrint(
            '🔄 [AUTO RETRY] Putaran $round, sisa ${_failedItems[orderId]!.length} item',
          );
          await Future.delayed(const Duration(milliseconds: 1500));
          await _resumePrintKitchen(orderId, orderData, silent: true);
        }

        final sisa = _failedItems[orderId]?.length ?? 0;
        if (sisa > 0 && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('⚠️ $sisa item gagal diprint'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 30),
              action: SnackBarAction(
                label: 'PRINT ULANG',
                textColor: Colors.white,
                onPressed: () => _resumePrintKitchen(orderId, orderData),
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('❌ [KITCHEN ERROR] Fatal error: $e');
      debugPrint('❌ [KITCHEN ERROR] Stack: ${StackTrace.current}');
    }
  }

  Future<List<int>> _textToPrinterBytesWithImage(String text) async {
    final List<int> bytes = [];

    // Parse text untuk extract images dan plain text
    final List<dynamic> parts = [];
    final imageStartPattern = RegExp(r'\[IMAGE_START\]');
    final imageEndPattern = RegExp(r'\[IMAGE_END\]');

    int lastIndex = 0;
    int imageStartIndex = 0;

    // Split by [IMAGE_START] dan [IMAGE_END]
    final startMatches = imageStartPattern.allMatches(text);
    final endMatches = imageEndPattern.allMatches(text);

    if (startMatches.isNotEmpty && endMatches.isNotEmpty) {
      // Process images
      int startIdx = 0;
      for (int i = 0; i < startMatches.length && i < endMatches.length; i++) {
        final startMatch = startMatches.elementAt(i);
        final endMatch = endMatches.elementAt(i);

        // Add text before image
        final textBefore = text.substring(startIdx, startMatch.start);
        if (textBefore.trim().isNotEmpty) {
          parts.add({'type': 'text', 'content': textBefore});
        }

        // Extract URL between markers
        final urlStart = startMatch.end;
        final urlEnd = endMatch.start;
        final imageUrl = text.substring(urlStart, urlEnd).trim();

        if (imageUrl.isNotEmpty) {
          parts.add({'type': 'image', 'url': imageUrl});
        }

        startIdx = endMatch.end;
      }

      // Add remaining text
      if (startIdx < text.length) {
        final remainingText = text.substring(startIdx);
        if (remainingText.trim().isNotEmpty) {
          parts.add({'type': 'text', 'content': remainingText});
        }
      }
    } else {
      // No images, just text
      parts.add({'type': 'text', 'content': text});
    }

    // Process each part
    for (final part in parts) {
      if (part['type'] == 'text') {
        // ✅ PLAIN TEXT - UTF-8 encoded
        bytes.addAll(const Utf8Encoder().convert(part['content'] ?? ''));
      } else if (part['type'] == 'image') {
        // 🖼️ DOWNLOAD AND CONVERT IMAGE
        debugPrint('🖼️ [LOGO] Processing image: ${part['url']}');
        try {
          final imageBytes =
              await ReceiptFormatter.downloadAndConvertImageToEscPos(
                part['url'],
              );
          if (imageBytes.isNotEmpty) {
            bytes.addAll(imageBytes);
            debugPrint('✅ [LOGO] Image added: ${imageBytes.length} bytes');
          } else {
            debugPrint('⚠️ [LOGO] Image conversion returned empty bytes');
          }
        } catch (e) {
          debugPrint('❌ [LOGO] Error processing image: $e');
          // Continue with next part even if image fails
        }
      }
    }

    // Add spacing before cut
    for (int i = 0; i < 3; i++) {
      bytes.add(0x0A); // LF
    }

    // ✂️ Add paper cut command
    bytes.addAll([0x1D, 0x56, 0x00]); // GS V 0 - full cut

    debugPrint(
      '✂️ [RECEIPT BYTES] Prepared ${bytes.length} bytes (with logo + paper cut)',
    );

    return bytes;
  }

  /// Convert text ke bytes - PLAIN TEXT ONLY with CR+LF (no ESC/POS)
  /// This printer doesn't support ESC/POS protocol
  List<int> _textToPrinterBytes(String text) {
    final List<int> bytes = [];

    // ✅ PLAIN TEXT ONLY - No ESC/POS commands
    // Convert text with CR+LF line endings (some printers need both CR and LF)
    final lines = text.split('\n');
    for (int i = 0; i < lines.length; i++) {
      bytes.addAll(lines[i].codeUnits);
      bytes.add(0x0D); // CR
      bytes.add(0x0A); // LF
    }

    // Add extra CR+LF for spacing
    for (int i = 0; i < 10; i++) {
      bytes.add(0x0D); // CR
      bytes.add(0x0A); // LF
    }

    // Add form feed to trigger actual print (flush buffer)
    bytes.add(0x0C); // FF (Form Feed) - tells printer to output buffer

    // Add more line feeds after form feed for paper feed
    for (int i = 0; i < 5; i++) {
      bytes.add(0x0D); // CR
      bytes.add(0x0A); // LF
    }

    // Add paper cut command (ESC/POS: GS V m - cut paper)
    // This is one of the few ESC/POS commands that works
    bytes.addAll([0x1D, 0x56, 0x00]); // GS V 0 - full cut

    return bytes;
  }

  int _pxForPaper(String mm) => (double.tryParse(mm) ?? 80) <= 58 ? 384 : 576;

  List<int> _imageToRawBytes(Uint8List imageData, {int widthPx = 576}) {
    try {
      // Decode PNG
      final image = img.decodeImage(imageData);
      if (image == null || image.width == 0 || image.height == 0) {
        debugPrint('❌ [IMAGE BYTES] Failed to decode image');
        return const [];
      }

      debugPrint(
        '🖼️ [IMAGE BYTES] Decoded image: ${image.width}x${image.height}',
      );

      // Resize ke lebar kertas (80mm = 576px, 58mm = 384px)
      final newHeight = (image.height * widthPx ~/ image.width);
      if (newHeight <= 0) {
        debugPrint('❌ [IMAGE BYTES] Invalid resized height');
        return const [];
      }

      final resized = img.copyResize(
        image,
        width: widthPx,
        height: newHeight,
        interpolation: img.Interpolation.linear,
      );

      // Grayscale -> monochrome
      final grayscale = img.grayscale(resized);
      final monochrome = _thresholdToMonochrome(grayscale);

      // Raster ESC/POS
      final rasterCommands = _rasterImageToESCPOS(monochrome);
      if (rasterCommands.isEmpty) {
        debugPrint('❌ [IMAGE BYTES] Raster commands empty');
        return const [];
      }

      final List<int> bytes = [0x1B, 0x40]; // ESC @ : reset printer tiap job
      bytes.addAll(rasterCommands);

      // Feed sebelum potong
      bytes.addAll([0x1B, 0x64, 0x04]); // ESC d 4 : feed 4 baris

      // Full cut
      bytes.addAll([0x1D, 0x56, 0x00]); // GS V 0

      debugPrint(
        '🖼️ [IMAGE BYTES] Prepared ${bytes.length} bytes for printer',
      );
      return bytes;
    } catch (e) {
      debugPrint('❌ [IMAGE BYTES] Error preparing image bytes: $e');
      return const [];
    }
  }

  img.Image _thresholdToMonochrome(img.Image image) {
    final width = image.width;
    final height = image.height;
    final output = img.Image(width: width, height: height);

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final pixel = image.getPixelSafe(x, y);
        final gray = pixel.r;
        final color = gray < 128 ? 0 : 255;
        output.setPixelRgba(x, y, color, color, color, 255);
      }
    }

    return output;
  }

  List<int> _rasterImageToESCPOS(img.Image image) {
    final List<int> commands = [];
    final width = image.width;
    final height = image.height;
    final widthBytes = (width + 7) ~/ 8;
    final xL = widthBytes & 0xFF;
    final xH = (widthBytes >> 8) & 0xFF;

    const bandHeight = 128; // aman untuk buffer printer murah

    for (int startY = 0; startY < height; startY += bandHeight) {
      final bandH = (startY + bandHeight > height)
          ? height - startY
          : bandHeight;
      final yL = bandH & 0xFF;
      final yH = (bandH >> 8) & 0xFF;

      // GS v 0 - raster bit image (mode 0 = normal)
      commands.addAll([0x1D, 0x76, 0x30, 0x00, xL, xH, yL, yH]);

      for (int y = startY; y < startY + bandH; y++) {
        for (int xByte = 0; xByte < widthBytes; xByte++) {
          int byte = 0;
          for (int bit = 0; bit < 8; bit++) {
            final x = xByte * 8 + bit;
            if (x < width) {
              final pixel = image.getPixelSafe(x, y);
              if (pixel.r < 128) byte |= (0x80 >> bit);
            }
          }
          commands.add(byte);
        }
      }
    }

    return commands;
  }
}
