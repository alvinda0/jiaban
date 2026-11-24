import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../data/repositories/order_repository.dart';
import '../dialogs/report_dialogs.dart';

/// Logika Report Harian & Report Sales, dipisah dari OrdersPage.
///
/// Pemakaian:
/// `class _OrdersPageState extends State<OrdersPage> with OrderReportsMixin<OrdersPage>`
mixin OrderReportsMixin<T extends StatefulWidget> on State<T> {
  // ---------------------------------------------------------------------------
  // Report Harian
  // ---------------------------------------------------------------------------

  Future<void> showDailyReportFlow() async {
    final range = await showReportRangeDialog(
      context,
      title: 'Report Harian',
      description: 'Pilih rentang waktu untuk report pesanan:',
      color: Colors.purple,
    );
    if (range == null || !mounted) return;

    await _generateDailyReport(range.start, range.end);
  }

  Future<void> _generateDailyReport(DateTime start, DateTime end) async {
    try {
      final repository = context.read<OrderRepository>();

      final response = await _runWithLoading(
        () => repository.getOrders(
          page: 1,
          limit: 10000,
          startDate: start.toIso8601String(),
          endDate: end.toIso8601String(),
          statusPembayaran: 'PAID',
        ),
      );

      if (!mounted) return;

      if (response.data.isEmpty) {
        _showSnack('Tidak ada data dalam rentang waktu tersebut', Colors.orange);
        return;
      }

      await showDailyReportPreview(context, response.data, start, end);
    } catch (e) {
      _showSnack('Gagal generate report: ${e.toString()}', Colors.red);
    }
  }

  // ---------------------------------------------------------------------------
  // Report Sales
  // ---------------------------------------------------------------------------

  Future<void> showSalesReportFlow() async {
    final range = await showReportRangeDialog(
      context,
      title: 'Report Sales',
      description: 'Pilih rentang waktu untuk report sales (qty item):',
      color: Colors.teal,
    );
    if (range == null || !mounted) return;

    await _generateSalesReport(range.start, range.end);
  }

  Future<void> _generateSalesReport(DateTime start, DateTime end) async {
    try {
      final repository = context.read<OrderRepository>();

      final response = await _runWithLoading(
        () => repository.getSalesReport(
          start.toIso8601String(),
          end.toIso8601String(),
        ),
      );

      if (!mounted) return;

      final reportData = response['data'];
      if (reportData == null) {
        _showSnack('Tidak ada data dalam rentang waktu tersebut', Colors.orange);
        return;
      }

      await showSalesReportPreview(
        context,
        reportData as Map<String, dynamic>,
        start,
        end,
      );
    } catch (e) {
      _showSnack('Gagal generate report: ${e.toString()}', Colors.red);
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Menampilkan loading dialog selama [task] berjalan, lalu menutupnya
  /// (sekali saja) baik sukses maupun gagal.
  Future<R> _runWithLoading<R>(Future<R> Function() task) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      return await task();
    } finally {
      if (mounted) Navigator.pop(context);
    }
  }

  void _showSnack(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: color),
    );
  }
}