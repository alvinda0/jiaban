import 'package:flutter/material.dart';
import 'sales_report_dialog.dart';

class SalesReportPage extends StatefulWidget {
  const SalesReportPage({super.key});

  @override
  State<SalesReportPage> createState() => _SalesReportPageState();
}

class _SalesReportPageState extends State<SalesReportPage> {
  @override
  void initState() {
    super.initState();
    // Show dialog immediately when page opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _showSalesReportDialog();
    });
  }

  void _showSalesReportDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return const SalesReportDialog();
      },
    ).then((_) {
      // Go back to previous page when dialog closes
      Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Penjualan'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 1,
      ),
      body: const Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
}
