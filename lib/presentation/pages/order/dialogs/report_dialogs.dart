import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../data/models/order/order_response.dart';
import '../utils/order_helpers.dart';

/// Rentang waktu yang dipilih untuk report.
class ReportRange {
  final DateTime start;
  final DateTime end;
  const ReportRange(this.start, this.end);
}

/// Dialog pemilih rentang tanggal & waktu (dipakai Report Harian & Sales).
/// Mengembalikan `null` jika dibatalkan.
Future<ReportRange?> showReportRangeDialog(
  BuildContext context, {
  required String title,
  required String description,
  required Color color,
}) {
  DateTime startDate = DateTime.now();
  TimeOfDay startTime = const TimeOfDay(hour: 0, minute: 0);
  DateTime endDate = DateTime.now();
  TimeOfDay endTime = TimeOfDay.now();

  return showDialog<ReportRange>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        Widget pickerRow({
          required DateTime date,
          required TimeOfDay time,
          required DateTime lastDate,
          required ValueChanged<DateTime> onDateChanged,
          required ValueChanged<TimeOfDay> onTimeChanged,
        }) {
          return Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2020),
                      lastDate: lastDate,
                    );
                    if (picked != null) setState(() => onDateChanged(picked));
                  },
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text(
                    DateFormat('dd/MM/yyyy').format(date),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: time,
                    );
                    if (picked != null) setState(() => onTimeChanged(picked));
                  },
                  icon: const Icon(Icons.access_time, size: 16),
                  label: Text(
                    time.format(context),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          );
        }

        return AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(description, style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 16),
                const Text(
                  'Tanggal & Waktu Mulai:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                pickerRow(
                  date: startDate,
                  time: startTime,
                  lastDate: DateTime.now(),
                  onDateChanged: (d) => startDate = d,
                  onTimeChanged: (t) => startTime = t,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Tanggal & Waktu Selesai:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                pickerRow(
                  date: endDate,
                  time: endTime,
                  lastDate: DateTime.now().add(const Duration(days: 1)),
                  onDateChanged: (d) => endDate = d,
                  onTimeChanged: (t) => endTime = t,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                final start = DateTime(startDate.year, startDate.month,
                    startDate.day, startTime.hour, startTime.minute);
                final end = DateTime(endDate.year, endDate.month, endDate.day,
                    endTime.hour, endTime.minute);

                if (end.isBefore(start)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Waktu selesai harus setelah waktu mulai'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                Navigator.pop(dialogContext, ReportRange(start, end));
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
              ),
              child: const Text('Generate Report'),
            ),
          ],
        );
      },
    ),
  );
}

/// Preview Report Harian (daftar pesanan lunas + total pendapatan).
Future<void> showDailyReportPreview(
  BuildContext context,
  List<Order> orders,
  DateTime startDate,
  DateTime endDate,
) {
  final currencyFormat =
      NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
  final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

  int totalRevenue = 0;
  for (final order in orders) {
    totalRevenue += order.totalAmount;
  }

  return showDialog(
    context: context,
    builder: (dialogContext) => Dialog(
      child: Container(
        width: MediaQuery.of(context).size.width * 0.7,
        height: MediaQuery.of(context).size.height * 0.8,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Preview Report Harian',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Divider(),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.purple[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.purple[200]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'REPORT HARIAN',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.purple,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                      'Periode: ${dateFormat.format(startDate)} s/d ${dateFormat.format(endDate)}'),
                  Text('Total Pesanan: ${orders.length}'),
                  Text(
                      'Total Pendapatan: ${currencyFormat.format(totalRevenue)}'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Daftar Pesanan Lunas:',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: orders.length,
                itemBuilder: (context, index) {
                  final order = orders[index];
                  return Card(
                    child: ListTile(
                      title: Text(
                          'Meja ${order.tableNumber} - ${order.customerName}'),
                      subtitle: Text(order.createdAt),
                      trailing: Text(
                        currencyFormat.format(order.totalAmount),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Preview Report Sales (qty item terjual per produk).
Future<void> showSalesReportPreview(
  BuildContext context,
  Map<String, dynamic> reportData,
  DateTime startDate,
  DateTime endDate,
) {
  final dateFormat = DateFormat('dd/MM/yyyy HH:mm');
  final totalItems = (reportData['total_items'] as num?)?.toInt() ?? 0;

  // Diurutkan sekali di sini, bukan di dalam itemBuilder.
  final items = List<Map<String, dynamic>>.from(
      reportData['items'] as List? ?? const [])
    ..sort((a, b) => ((a['product_name'] as String?) ?? '')
        .compareTo((b['product_name'] as String?) ?? ''));

  return showDialog(
    context: context,
    builder: (dialogContext) => Dialog(
      child: Container(
        width: MediaQuery.of(context).size.width * 0.7,
        height: MediaQuery.of(context).size.height * 0.8,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Preview Report Sales',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Divider(),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.teal[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.teal[200]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'REPORT SALES',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.teal,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                      'Periode: ${dateFormat.format(startDate)} s/d ${dateFormat.format(endDate)}'),
                  Text('Total Qty: $totalItems'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'DAFTAR ITEM TERJUAL (QTY)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey[300]!),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(8),
                          topRight: Radius.circular(8),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Text('Produk',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                          Expanded(
                            flex: 1,
                            child: Text(
                              'Qty',
                              style: TextStyle(fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final productName = OrderHelpers.removeChinese(
                              item['product_name'] as String? ??
                                  'Unknown Product');
                          final quantity =
                              (item['quantity'] as num?)?.toInt() ?? 0;

                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: Colors.grey[200]!),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(flex: 4, child: Text(productName)),
                                Expanded(
                                  flex: 1,
                                  child: Text('$quantity',
                                      textAlign: TextAlign.center),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.teal[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.teal[200]!),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'TOTAL QTY:',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '$totalItems',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.teal,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Tutup'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}