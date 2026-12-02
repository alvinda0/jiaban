import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'dart:io';

import '../../../../data/models/sales/sales_report_model.dart';
import '../../../../data/repositories/sales_repository.dart';
import '../../../../data/repositories/printer_repository.dart';

class SalesReportDialog extends StatefulWidget {
  const SalesReportDialog({super.key});

  @override
  State<SalesReportDialog> createState() => _SalesReportDialogState();
}

class _SalesReportDialogState extends State<SalesReportDialog>
    with TickerProviderStateMixin {
  final _salesRepository = SalesRepository();
  late TabController _tabController;

  DateTime _dateFrom = DateTime.now();
  DateTime _dateTo = DateTime.now();
  TimeOfDay _timeFrom = const TimeOfDay(hour: 0, minute: 0);
  TimeOfDay _timeTo = const TimeOfDay(hour: 23, minute: 59);

  SalesReportModel? _reportData;
  bool _isLoading = false;
  String? _errorMessage;

  final _currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        width: MediaQuery.of(context).size.width,
        constraints: const BoxConstraints(maxWidth: 800),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            if (_reportData != null) _buildTabBar(),
            Expanded(
              child: _reportData == null
                  ? _buildFilterSection()
                  : _buildTabContent(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCashierReportSection() {
    if (_reportData == null) return const SizedBox.shrink();

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPeriodInfo(),
                const SizedBox(height: 16),
                _buildCashierSummaryCard(),
                const SizedBox(height: 16),
                if (_reportData!.discounts.isNotEmpty)
                  Column(
                    children: [
                      _buildDiscountsCard(),
                      const SizedBox(height: 16),
                    ],
                  ),
                _buildPaymentMethodsCard(),
              ],
            ),
          ),
        ),
        // Print button di bawah tab Report Kasir
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.amber[400],
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.amber.withValues(alpha: 0.3),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: IconButton(
                  icon: const Icon(Icons.print, color: Colors.white, size: 22),
                  onPressed: _printCashierReport,
                  tooltip: 'Print Report Kasir',
                  splashRadius: 24,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCashierSummaryCard() {
    final summary = _reportData!.summary;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.blue[50]!, Colors.blue[100]!],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blue[700],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.point_of_sale,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Ringkasan Kasir',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withOpacity(0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.shopping_cart,
                            color: Colors.blue[700],
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Total Transaksi',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${summary.totalOrders}',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue[700],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.attach_money,
                            color: Colors.blue[700],
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Total Penerimaan',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        _currencyFormat.format(summary.totalGrandTotal),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue[700],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildCashierDetailRow(
              'Subtotal',
              _currencyFormat.format(summary.totalSubtotal),
              Icons.receipt_long,
            ),
            if (summary.totalDiscount > 0)
              _buildCashierDetailRow(
                'Diskon',
                _currencyFormat.format(summary.totalDiscount),
                Icons.discount,
                isNegative: true,
              ),
            _buildCashierDetailRow(
              'Service Charge',
              _currencyFormat.format(summary.totalServiceCharge),
              Icons.room_service,
            ),
            _buildCashierDetailRow(
              'Pajak (PB1)',
              _currencyFormat.format(summary.totalTax),
              Icons.receipt,
            ),
            if (summary.totalRounding != 0)
              _buildCashierDetailRow(
                'Pembulatan',
                _currencyFormat.format(summary.totalRounding),
                Icons.money_off,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCashierDetailRow(
    String label,
    String value,
    IconData icon, {
    bool isNegative = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color ?? Colors.grey[600]),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: color ?? Colors.grey[700]),
            ),
          ),
          Text(
            isNegative ? '-$value' : value,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
              color: color ?? (isNegative ? Colors.red[700] : Colors.black87),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscountsCard() {
    final discounts = _reportData!.discounts;

    if (discounts.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red[100],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.discount, color: Colors.red[700], size: 20),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Diskon',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${discounts.length} items',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.red[700],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...discounts.map((discount) => _buildDiscountItem(discount)),
            const Divider(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Diskon',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  Text(
                    _currencyFormat.format(
                      discounts.fold(0, (sum, d) => sum + d.totalAmount),
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                      color: Colors.red[700],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscountItem(SalesDiscountItem discount) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.red[50]!, Colors.red[100]!.withValues(alpha: 0.3)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red[200]!),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  discount.discountName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${discount.usageCount}x digunakan',
                  style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          Text(
            _currencyFormat.format(discount.totalAmount),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.red[700],
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.grey[300]!, width: 1)),
      ),
      child: TabBar(
        controller: _tabController,
        indicatorColor: Colors.blue[700],
        indicatorWeight: 3,
        labelColor: Colors.blue[700],
        unselectedLabelColor: Colors.grey[600],
        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        tabs: const [
          Tab(text: 'Sales Report'),
          Tab(text: 'Report Kasir'),
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    return TabBarView(
      controller: _tabController,
      children: [_buildSalesReportSection(), _buildCashierReportSection()],
    );
  }

  Widget _buildSalesReportSection() {
    if (_reportData == null) return const SizedBox.shrink();

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPeriodInfo(),
                const SizedBox(height: 16),
                _buildProductsSimpleCard(),
              ],
            ),
          ),
        ),
        // Print button di bawah tab Sales Report
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.amber[400],
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.amber.withValues(alpha: 0.3),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: IconButton(
                  icon: const Icon(Icons.print, color: Colors.white, size: 22),
                  onPressed: _printSalesReport,
                  tooltip: 'Print Sales Report',
                  splashRadius: 24,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProductsSimpleCard() {
    final products = _reportData!.products;

    if (products.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Text(
              'Tidak ada data penjualan',
              style: TextStyle(fontSize: 14, color: Colors.grey[600]),
            ),
          ),
        ),
      );
    }

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.orange[100],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.restaurant_menu,
                    color: Colors.orange[700],
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Produk Terjual',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange[50],
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${products.length} items',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange[700],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DataTable(
              columns: const [
                DataColumn(
                  label: Text(
                    'Produk',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                DataColumn(
                  label: Text(
                    'Qty',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  numeric: true,
                ),
              ],
              rows: products
                  .map(
                    (product) => DataRow(
                      cells: [
                        DataCell(
                          Text(
                            product.productName,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        DataCell(
                          Text(
                            '${product.totalQty}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(12),
          topRight: Radius.circular(12),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: Border(bottom: BorderSide(color: Colors.grey[200]!, width: 1)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.blue[200]!),
            ),
            child: Icon(Icons.assessment, color: Colors.blue[700], size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sales Report',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Laporan Penjualan Harian',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (_reportData != null)
            Tooltip(
              message: 'Kembali ke Filter',
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.arrow_back,
                    color: Colors.grey[700],
                    size: 22,
                  ),
                  onPressed: () {
                    setState(() {
                      _reportData = null;
                      _errorMessage = null;
                      _tabController.index = 0;
                    });
                  },
                  tooltip: 'Back',
                  splashRadius: 24,
                ),
              ),
            ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Tutup',
            child: Container(
              decoration: BoxDecoration(
                color: Colors.red[400],
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.red.withValues(alpha: 0.3),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 22),
                onPressed: () => Navigator.pop(context),
                tooltip: 'Close',
                splashRadius: 24,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterSection() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Pilih Periode',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),

          // Date Row - Tanggal Mulai dan Selesai
          Row(
            children: [
              Expanded(
                child: _buildDateField(
                  label: 'Tanggal Mulai',
                  date: _dateFrom,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dateFrom,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setState(() => _dateFrom = picked);
                    }
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildDateField(
                  label: 'Tanggal Selesai',
                  date: _dateTo,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dateTo,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setState(() => _dateTo = picked);
                    }
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          const Text(
            'Jam (Opsional)',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),

          // Time Row - Jam Mulai dan Selesai
          Row(
            children: [
              Expanded(
                child: _buildTimeField(
                  label: 'Jam Mulai',
                  time: _timeFrom,
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _timeFrom,
                    );
                    if (picked != null) {
                      setState(() => _timeFrom = picked);
                    }
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _buildTimeField(
                  label: 'Jam Selesai',
                  time: _timeTo,
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _timeTo,
                    );
                    if (picked != null) {
                      setState(() => _timeTo = picked);
                    }
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Quick filters
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildQuickFilterChip('Hari Ini', () {
                setState(() {
                  _dateFrom = DateTime.now();
                  _dateTo = DateTime.now();
                  _timeFrom = const TimeOfDay(hour: 0, minute: 0);
                  _timeTo = const TimeOfDay(hour: 23, minute: 59);
                });
              }),
              _buildQuickFilterChip('Kemarin', () {
                final yesterday = DateTime.now().subtract(
                  const Duration(days: 1),
                );
                setState(() {
                  _dateFrom = yesterday;
                  _dateTo = yesterday;
                  _timeFrom = const TimeOfDay(hour: 0, minute: 0);
                  _timeTo = const TimeOfDay(hour: 23, minute: 59);
                });
              }),
              _buildQuickFilterChip('7 Hari Terakhir', () {
                setState(() {
                  _dateFrom = DateTime.now().subtract(const Duration(days: 6));
                  _dateTo = DateTime.now();
                  _timeFrom = const TimeOfDay(hour: 0, minute: 0);
                  _timeTo = const TimeOfDay(hour: 23, minute: 59);
                });
              }),
              _buildQuickFilterChip('30 Hari Terakhir', () {
                setState(() {
                  _dateFrom = DateTime.now().subtract(const Duration(days: 29));
                  _dateTo = DateTime.now();
                  _timeFrom = const TimeOfDay(hour: 0, minute: 0);
                  _timeTo = const TimeOfDay(hour: 23, minute: 59);
                });
              }),
            ],
          ),

          if (_errorMessage != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red[300]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red[700]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: Colors.red[700]),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),

          // Generate Button
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.grey[700]!, Colors.grey[600]!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _generateReport,
              icon: _isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Icon(Icons.summarize, size: 24),
              label: Text(
                _isLoading ? 'Memproses...' : 'Lihat Laporan Lengkap',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  vertical: 18,
                  horizontal: 24,
                ),
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateField({
    required String label,
    required DateTime date,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[300]!, width: 1.5),
          borderRadius: BorderRadius.circular(10),
          color: Colors.grey[50],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Row(
          children: [
            Icon(Icons.calendar_today, color: Colors.grey[700], size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat('dd MMM yyyy').format(date),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeField({
    required String label,
    required TimeOfDay time,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[300]!, width: 1.5),
          borderRadius: BorderRadius.circular(10),
          color: Colors.grey[50],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Row(
          children: [
            Icon(Icons.access_time, color: Colors.grey[700], size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    time.format(context),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickFilterChip(String label, VoidCallback onTap) {
    return ActionChip(
      label: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
      ),
      onPressed: onTap,
      backgroundColor: Colors.blue[50],
      side: BorderSide(color: Colors.blue[300]!, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
  }

  Future<void> _generateReport() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final dateFormat = DateFormat('yyyy-MM-dd');
      final dateFrom = dateFormat.format(_dateFrom);
      final dateTo = dateFormat.format(_dateTo);

      final timeFrom =
          '${_timeFrom.hour.toString().padLeft(2, '0')}:'
          '${_timeFrom.minute.toString().padLeft(2, '0')}';
      final timeTo =
          '${_timeTo.hour.toString().padLeft(2, '0')}:'
          '${_timeTo.minute.toString().padLeft(2, '0')}';

      final report = await _salesRepository.getSalesReport(
        dateFrom: dateFrom,
        dateTo: dateTo,
        timeFrom: timeFrom,
        timeTo: timeTo,
      );

      // Debug: Print response
      print('📊 Sales Report Response:');
      print('   Period: $dateFrom - $dateTo ($timeFrom - $timeTo)');
      print('   Total Orders: ${report.summary.totalOrders}');
      print('   Grand Total: ${report.summary.totalGrandTotal}');
      print('   Products: ${report.products.length}');
      print('   Discounts: ${report.discounts.length}');
      print('   Payment Methods: ${report.paymentMethods.length}');

      setState(() {
        _reportData = report;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Widget _buildPeriodInfo() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Periode Laporan',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Text(
              '${_reportData!.period.dateFrom} - ${_reportData!.period.dateTo}',
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              '${_reportData!.period.timeFrom.substring(0, 5)} - ${_reportData!.period.timeTo.substring(0, 5)}',
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodsCard() {
    final paymentMethods = _reportData!.paymentMethods;

    if (paymentMethods.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green[100],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.payment,
                    color: Colors.green[700],
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Metode Pembayaran',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...paymentMethods.map((pm) => _buildPaymentMethodItem(pm)),
            const Divider(height: 24, thickness: 1.5),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Pembayaran',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  Text(
                    _currencyFormat.format(
                      paymentMethods.fold(0, (sum, pm) => sum + pm.totalAmount),
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                      color: Colors.green[700],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentMethodItem(SalesPaymentMethodItem pm) {
    final IconData icon = pm.paymentType == 'cash'
        ? Icons.money
        : pm.paymentType == 'qris'
        ? Icons.qr_code
        : Icons.credit_card;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green[50]!, Colors.green[100]!.withOpacity(0.3)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green[200]!),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.green[700],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pm.paymentMethod,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${pm.transactionCount} transaksi',
                  style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          Text(
            _currencyFormat.format(pm.totalAmount),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.green[700],
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _printCashierReport() async {
    if (_reportData == null) return;

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🖨️ Mempersiapkan laporan kasir untuk dicetak...'),
          duration: Duration(seconds: 2),
        ),
      );

      // Format report text untuk printer
      final StringBuffer reportText = StringBuffer();

      reportText.writeln('');
      reportText.writeln('====== LAPORAN KASIR ======');
      reportText.writeln('');

      reportText.writeln(
        'Periode: ${_reportData!.period.dateFrom} s/d ${_reportData!.period.dateTo}',
      );
      reportText.writeln(
        'Waktu: ${_reportData!.period.timeFrom} - ${_reportData!.period.timeTo}',
      );
      reportText.writeln('');
      reportText.writeln('======================================');
      reportText.writeln('RINGKASAN');
      reportText.writeln('======================================');
      reportText.writeln(
        _buildLeftRight(
          'Total Order',
          '${_reportData!.summary.totalOrders}',
          width: 42,
        ),
      );
      reportText.writeln(
        _buildLeftRight(
          'Grand Total',
          _currencyFormat.format(_reportData!.summary.totalGrandTotal),
          width: 42,
        ),
      );
      reportText.writeln(
        _buildLeftRight(
          'Subtotal',
          _currencyFormat.format(_reportData!.summary.totalSubtotal),
          width: 42,
        ),
      );
      reportText.writeln('');

      // DISCOUNTS
      if (_reportData!.summary.totalDiscount > 0 &&
          _reportData!.discounts.isNotEmpty) {
        reportText.writeln('======================================');
        reportText.writeln('DISKON');
        reportText.writeln('======================================');

        for (final discount in _reportData!.discounts) {
          final discountName = discount.discountName.length > 20
              ? discount.discountName.substring(0, 20)
              : discount.discountName;
          reportText.writeln(
            _buildLeftRight(
              discountName,
              '${discount.usageCount}x           ${_currencyFormat.format(discount.totalAmount)}',
              width: 42,
            ),
          );
        }

        reportText.writeln('');
        reportText.writeln(
          _buildLeftRight(
            'Total Diskon',
            '-${_currencyFormat.format(_reportData!.summary.totalDiscount)}',
            width: 42,
          ),
        );
        reportText.writeln('');
      }

      reportText.writeln(
        _buildLeftRight(
          'Service Charge',
          _currencyFormat.format(_reportData!.summary.totalServiceCharge),
          width: 42,
        ),
      );
      reportText.writeln(
        _buildLeftRight(
          'Pajak (PB1)',
          _currencyFormat.format(_reportData!.summary.totalTax),
          width: 42,
        ),
      );
      reportText.writeln('');

      reportText.writeln('======================================');
      reportText.writeln('METODE PEMBAYARAN');
      reportText.writeln('======================================');

      double complimentaryAmount = 0;

      for (final pm in _reportData!.paymentMethods) {
        final method = pm.paymentMethod;
        final count = '${pm.transactionCount}x';
        final amount = _currencyFormat.format(pm.totalAmount);

        reportText.writeln(
          _buildLeftRight(method, '$count           $amount', width: 42),
        );

        if (method.toLowerCase() == 'complimentary') {
          complimentaryAmount += pm.totalAmount;
        }
      }

      reportText.writeln('');
      reportText.writeln(
        _buildLeftRight(
          'Grand Total',
          _currencyFormat.format(_reportData!.summary.totalGrandTotal),
          width: 42,
        ),
      );

      if (complimentaryAmount > 0) {
        reportText.writeln(
          _buildLeftRight(
            '- Complimentary',
            '-${_currencyFormat.format(complimentaryAmount)}',
            width: 42,
          ),
        );
        reportText.writeln('');
        reportText.writeln(
          _buildLeftRight(
            'Total Setelah Complimentary',
            _currencyFormat.format(
              _reportData!.summary.totalGrandTotalAfterComplimentary,
            ),
            width: 42,
          ),
        );
      }
      reportText.writeln('');

      await _sendToPrinter(reportText.toString(), 'Report Kasir');
    } catch (e) {
      debugPrint('❌ Error printing cashier report: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Gagal mencetak: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _printSalesReport() async {
    if (_reportData == null) return;

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🖨️ Mempersiapkan laporan penjualan untuk dicetak...'),
          duration: Duration(seconds: 2),
        ),
      );

      final StringBuffer reportText = StringBuffer();

      reportText.writeln('');
      reportText.writeln('====== LAPORAN PENJUALAN ======');
      reportText.writeln('');

      reportText.writeln(
        'Periode: ${_reportData!.period.dateFrom} s/d ${_reportData!.period.dateTo}',
      );
      reportText.writeln(
        'Waktu: ${_reportData!.period.timeFrom} - ${_reportData!.period.timeTo}',
      );
      reportText.writeln('');

      // ITEM DETAILS
      if (_reportData!.products.isNotEmpty) {
        reportText.writeln('======================================');
        reportText.writeln('ITEM TERJUAL');
        reportText.writeln('======================================');

        int totalQty = 0;

        for (final product in _reportData!.products) {
          final cleanProductName = _extractProductName(product.productName);

          if (cleanProductName.isEmpty) {
            continue;
          }

          final productName = cleanProductName.length > 25
              ? cleanProductName.substring(0, 25)
              : cleanProductName;

          reportText.writeln(
            _buildLeftRight(productName, '${product.totalQty}x', width: 35),
          );

          totalQty += product.totalQty;
        }

        reportText.writeln('');
        reportText.writeln('======================================');
        reportText.writeln(
          _buildLeftRight('TOTAL QTY', '$totalQty pcs', width: 35),
        );
        reportText.writeln('======================================');
        reportText.writeln('');
      } else {
        reportText.writeln('Tidak ada data penjualan');
        reportText.writeln('');
      }

      await _sendToPrinter(reportText.toString(), 'Report Penjualan');
    } catch (e) {
      debugPrint('❌ Error printing sales report: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Gagal mencetak: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _sendToPrinter(String reportText, String reportType) async {
    try {
      debugPrint('🖨️ Report text prepared for printing');

      // Send to cashier printer
      final printerRepo = PrinterRepository();
      final cashierPrinter = await printerRepo.getCashierPrinter();

      if (cashierPrinter == null || !cashierPrinter.isEnabled) {
        debugPrint('⚠️ Printer kasir tidak tersedia atau tidak diaktifkan');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Printer kasir tidak tersedia'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }

      debugPrint('📤 Sending $reportType to printer: ${cashierPrinter.name}');

      // Convert to ESC/POS format
      final bytes = _textToPrinterBytes(reportText, reportType);

      // Send to printer via socket
      final socket = await Socket.connect(
        cashierPrinter.ip,
        int.parse(cashierPrinter.port),
        timeout: const Duration(seconds: 5),
      );

      socket.add(bytes);
      await socket.flush();
      await socket.close();

      debugPrint('✅ $reportType sent to printer successfully');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ $reportType telah dicetak ke printer kasir'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      debugPrint('❌ Error sending to printer: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Gagal mengirim ke printer: ${e.toString()}'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  /// Convert text ke bytes untuk thermal printer (ESC/POS commands)
  List<int> _textToPrinterBytes(String text, String reportType) {
    const esc = 0x1B;
    const gs = 0x1D;
    final List<int> bytes = [];

    // ESC @ - Initialize printer
    bytes.addAll([esc, 0x40]);

    // ESC ! - Select print mode
    bytes.addAll([esc, 0x21, 0x00]); // Normal mode

    // Set line spacing to default
    bytes.addAll([esc, 0x32]); // ESC 2 - Default line spacing

    // Add text content (using codeUnits for proper encoding)
    bytes.addAll(text.codeUnits);

    // Add line feeds for spacing before cut
    for (int i = 0; i < 5; i++) {
      bytes.add(0x0A); // LF
    }

    // Cut paper
    bytes.addAll([gs, 0x56, 0x00]); // GS V 0 - Full cut

    // Dynamic label berdasarkan report type
    final label = reportType.toUpperCase().replaceAll(' ', '_');
    debugPrint(
      '🔡 [$label BYTES] Text: ${text.length} chars → ${bytes.length} bytes',
    );

    return bytes;
  }

  /// Extract product name before parentheses (removes Mandarin text in parentheses)
  /// Example: "Daging ayam (雞肉)" → "Daging ayam"
  String _extractProductName(String text) {
    final index = text.indexOf('(');
    if (index == -1) {
      // No parentheses, return as is
      return text.trim();
    }
    // Return text before first parenthesis, trimmed
    return text.substring(0, index).trim();
  }

  /// Build left-right aligned line: "Total Order                              2"
  String _buildLeftRight(String left, String right, {int width = 42}) {
    if (left.length + right.length >= width) {
      return '$left $right';
    }
    final spaces = width - left.length - right.length;
    return '$left${' ' * spaces}$right';
  }
}
