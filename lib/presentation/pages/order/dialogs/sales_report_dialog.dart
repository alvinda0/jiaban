import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../data/models/sales/sales_report_model.dart';
import '../../../../data/repositories/sales_repository.dart';

class SalesReportDialog extends StatefulWidget {
  const SalesReportDialog({super.key});

  @override
  State<SalesReportDialog> createState() => _SalesReportDialogState();
}

class _SalesReportDialogState extends State<SalesReportDialog> {
  final _salesRepository = SalesRepository();
  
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
            Expanded(
              child: _reportData == null
                  ? _buildFilterSection()
                  : _buildReportSection(),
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
        gradient: LinearGradient(
          colors: [Colors.blue[700]!, Colors.blue[900]!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(4),
          topRight: Radius.circular(4),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.assessment, color: Colors.white, size: 28),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sales Report',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Laporan Penjualan',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          if (_reportData != null)
            IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () {
                setState(() {
                  _reportData = null;
                  _errorMessage = null;
                });
              },
              tooltip: 'Kembali ke Filter',
            ),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white),
            onPressed: () => Navigator.pop(context),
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
                final yesterday = DateTime.now().subtract(const Duration(days: 1));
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
          ElevatedButton.icon(
            onPressed: _isLoading ? null : _generateReport,
            icon: _isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.summarize),
            label: Text(_isLoading ? 'Memuat...' : 'Lihat Laporan'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: Colors.blue[700],
              foregroundColor: Colors.white,
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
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
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.calendar_today),
        ),
        child: Text(
          DateFormat('dd MMM yyyy').format(date),
          style: const TextStyle(fontSize: 16),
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
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: const Icon(Icons.access_time),
        ),
        child: Text(
          time.format(context),
          style: const TextStyle(fontSize: 16),
        ),
      ),
    );
  }

  Widget _buildQuickFilterChip(String label, VoidCallback onTap) {
    return ActionChip(
      label: Text(label),
      onPressed: onTap,
      backgroundColor: Colors.blue[50],
      side: BorderSide(color: Colors.blue[200]!),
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
      
      final timeFrom = '${_timeFrom.hour.toString().padLeft(2, '0')}:'
          '${_timeFrom.minute.toString().padLeft(2, '0')}:00';
      final timeTo = '${_timeTo.hour.toString().padLeft(2, '0')}:'
          '${_timeTo.minute.toString().padLeft(2, '0')}:59';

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

  Widget _buildReportSection() {
    if (_reportData == null) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildPeriodInfo(),
          const SizedBox(height: 16),
          _buildSummaryCard(),
          const SizedBox(height: 16),
          _buildProductsCard(),
          const SizedBox(height: 16),
          _buildDiscountsCard(),
          const SizedBox(height: 16),
          _buildTaxesCard(),
          const SizedBox(height: 16),
          _buildPaymentMethodsCard(),
        ],
      ),
    );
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

  Widget _buildSummaryCard() {
    final summary = _reportData!.summary;
    
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.green[50]!, Colors.green[100]!],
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
                    color: Colors.green[700],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.summarize, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Ringkasan',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            
            // Highlighted grand total
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withOpacity(0.1),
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
                          Icon(Icons.shopping_cart, color: Colors.green[700], size: 20),
                          const SizedBox(width: 8),
                          const Text(
                            'Total Order',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      Text(
                        '${summary.totalOrders}',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.green[700],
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
                          Icon(Icons.attach_money, color: Colors.green[700], size: 20),
                          const SizedBox(width: 8),
                          const Text(
                            'Grand Total',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                      Text(
                        _currencyFormat.format(summary.totalGrandTotal),
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Colors.green[700],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 16),
            
            // Details
            _buildSummaryDetailRow('Subtotal', _currencyFormat.format(summary.totalSubtotal), Icons.receipt_long),
            if (summary.totalDiscount > 0)
              _buildSummaryDetailRow('Diskon', _currencyFormat.format(summary.totalDiscount), Icons.discount, isNegative: true),
            _buildSummaryDetailRow('Service Charge', _currencyFormat.format(summary.totalServiceCharge), Icons.room_service),
            _buildSummaryDetailRow('PB1 (Pajak)', _currencyFormat.format(summary.totalTax), Icons.receipt),
            if (summary.totalRounding != 0)
              _buildSummaryDetailRow('Pembulatan', _currencyFormat.format(summary.totalRounding), Icons.money_off),
            
            const Divider(height: 24, thickness: 2),
            
            _buildSummaryDetailRow(
              'Rata-rata per Order',
              _currencyFormat.format(summary.avgOrderValue),
              Icons.trending_up,
              color: Colors.blue[700],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryDetailRow(String label, String value, IconData icon,
      {bool isNegative = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color ?? Colors.grey[600]),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: color ?? Colors.grey[700],
              ),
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

  Widget _buildSummaryRow(String label, String value,
      {bool isBold = false, bool isNegative = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: color,
            ),
          ),
          Text(
            isNegative ? '-$value' : value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
              color: color ?? (isNegative ? Colors.red[700] : Colors.black87),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductsCard() {
    final products = _reportData!.products;
    
    if (products.isEmpty) {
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
                    color: Colors.orange[100],
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.restaurant_menu, color: Colors.orange[700], size: 20),
                ),
                const SizedBox(width: 12),
                const Text(
                  'Produk Terjual',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
            ...products.map((product) => _buildProductItem(product)),
          ],
        ),
      ),
    );
  }

  Widget _buildProductItem(SalesProductItem product) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.orange[50]!, Colors.orange[100]!.withOpacity(0.3)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  product.productName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange[700],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${product.totalQty}x',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '@ ${_currencyFormat.format(product.unitPrice)}',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              Text(
                _currencyFormat.format(product.subtotal),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          if (product.itemDiscount > 0) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.discount, size: 12, color: Colors.red[600]),
                const SizedBox(width: 4),
                Text(
                  'Diskon: ${_currencyFormat.format(product.itemDiscount)}',
                  style: TextStyle(fontSize: 11, color: Colors.red[600]),
                ),
              ],
            ),
          ],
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
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.discount, color: Colors.red[700]),
                const SizedBox(width: 8),
                const Text(
                  'Diskon',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(height: 24),
            ...discounts.map((discount) => _buildDiscountItem(discount)),
            const Divider(height: 16),
            _buildSummaryRow(
              'Total Diskon',
              _currencyFormat.format(
                discounts.fold(0, (sum, d) => sum + d.totalAmount),
              ),
              isBold: true,
              isNegative: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscountItem(SalesDiscountItem discount) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red[50],
        borderRadius: BorderRadius.circular(8),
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
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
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
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaxesCard() {
    final summary = _reportData!.summary;
    
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.receipt_long, color: Colors.purple[700]),
                const SizedBox(width: 8),
                const Text(
                  'Pajak & Charge',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(height: 24),
            _buildSummaryRow('Service Charge', _currencyFormat.format(summary.totalServiceCharge)),
            _buildSummaryRow('PB1 (Pajak)', _currencyFormat.format(summary.totalTax)),
            const Divider(height: 16),
            _buildSummaryRow(
              'Total PB1 + SC',
              _currencyFormat.format(summary.totalServiceCharge + summary.totalTax),
              isBold: true,
              color: Colors.purple[700],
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
                  child: Icon(Icons.payment, color: Colors.green[700], size: 20),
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
              fontSize: 15),
          ),
        ],
      ),
    );
  }
}
