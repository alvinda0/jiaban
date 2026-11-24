import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/models/qris/qris_payment_response.dart';
import '../../data/repositories/qris_repository.dart';

class QrisPaymentDialog extends StatefulWidget {
  final QrisPaymentData qrisData;
  final QrisRepository qrisRepository;

  const QrisPaymentDialog({
    super.key,
    required this.qrisData,
    required this.qrisRepository,
  });

  @override
  State<QrisPaymentDialog> createState() => _QrisPaymentDialogState();
}

class _QrisPaymentDialogState extends State<QrisPaymentDialog> {
  Timer? _statusTimer;
  String _paymentStatus = 'PENDING';
  bool _isChecking = false;
  late final Uint8List _qrImageBytes;

  @override
  void initState() {
    super.initState();
    // Decode QR image once and cache it
    _qrImageBytes = base64Decode(widget.qrisData.qrisData.split(',')[1]);
    _startStatusPolling();
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    super.dispose();
  }

  void _startStatusPolling() {
    // Check status every 3 seconds
    _statusTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }

      await _checkPaymentStatus();
    });
  }

  Future<void> _checkPaymentStatus() async {
    if (_isChecking) return;

    setState(() => _isChecking = true);

    try {
      final statusResponse = await widget.qrisRepository
          .checkPaymentStatus(widget.qrisData.orderId);

      if (!mounted) return;

      setState(() {
        _paymentStatus = statusResponse.data.status;
        _isChecking = false;
      });

      // If payment is successful or failed, close dialog after delay
      if (_paymentStatus == 'PAID' || _paymentStatus == 'SUCCESS') {
        _statusTimer?.cancel();
        // Wait 2 seconds to show success message before closing
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) {
          Navigator.of(context).pop(true); // Return true for success
        }
      } else if (_paymentStatus == 'FAILED' || _paymentStatus == 'EXPIRED') {
        _statusTimer?.cancel();
        if (mounted) {
          Navigator.of(context).pop(false); // Return false for failure
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isChecking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormat =
        NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
    final expiresAt = DateTime.parse(widget.qrisData.expiresAt);
    final now = DateTime.now();
    final remainingMinutes = expiresAt.difference(now).inMinutes;

    return Dialog(
      child: Container(
        width: 400,
        constraints: const BoxConstraints(maxHeight: 600),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header (fixed, tidak ikut scroll)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Pembayaran QRIS',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(null),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Content (scrollable)
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Text(
                    'Total Pembayaran',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    currencyFormat.format(widget.qrisData.amount),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey[300]!),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Image.memory(
                _qrImageBytes,
                width: 250,
                height: 250,
                fit: BoxFit.contain,
                gaplessPlayback: true, // Prevent flickering
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _paymentStatus == 'PENDING'
                    ? Colors.orange[50]
                    : _paymentStatus == 'PAID' || _paymentStatus == 'SUCCESS'
                        ? Colors.green[50]
                        : Colors.red[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_isChecking)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Icon(
                      _paymentStatus == 'PENDING'
                          ? Icons.pending
                          : _paymentStatus == 'PAID' ||
                                  _paymentStatus == 'SUCCESS'
                              ? Icons.check_circle
                              : Icons.error,
                      color: _paymentStatus == 'PENDING'
                          ? Colors.orange
                          : _paymentStatus == 'PAID' ||
                                  _paymentStatus == 'SUCCESS'
                              ? Colors.green
                              : Colors.red,
                      size: 20,
                    ),
                  const SizedBox(width: 8),
                  Text(
                    _paymentStatus == 'PENDING'
                        ? 'Menunggu Pembayaran...'
                        : _paymentStatus == 'PAID' || _paymentStatus == 'SUCCESS'
                            ? 'Pembayaran Berhasil!'
                            : 'Pembayaran Gagal',
                    style: TextStyle(
                      color: _paymentStatus == 'PENDING'
                          ? Colors.orange
                          : _paymentStatus == 'PAID' ||
                                  _paymentStatus == 'SUCCESS'
                              ? Colors.green
                              : Colors.red,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Kadaluarsa dalam $remainingMinutes menit',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Scan QR code dengan aplikasi pembayaran Anda',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 16),
            if (_paymentStatus == 'PENDING')
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isChecking ? null : _checkPaymentStatus,
                  icon: _isChecking
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.refresh, size: 18),
                  label: Flexible(
                    child: Text(
                      _isChecking ? 'Mengecek...' : 'Cek Status',
                      style: const TextStyle(fontSize: 14),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  ),
                ),
              ),
            if (_paymentStatus == 'PAID' || _paymentStatus == 'SUCCESS')
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.check_circle,
                      color: Colors.green,
                      size: 48,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Pembayaran Berhasil!',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Transaksi ID: ${widget.qrisData.transactionId}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
