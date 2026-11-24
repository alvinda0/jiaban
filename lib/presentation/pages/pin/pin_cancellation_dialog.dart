import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

enum CancellationType { fullOrder, singleItem, reduceQty }

class PinCancellationDialog extends StatefulWidget {
  final String orderId;
  final String? itemId;
  final String? itemName;
  final int? currentQty;
  final CancellationType type;
  final VoidCallback onSuccess;

  const PinCancellationDialog({
    Key? key,
    required this.orderId,
    this.itemId,
    this.itemName,
    this.currentQty,
    required this.type,
    required this.onSuccess,
  }) : super(key: key);

  @override
  State<PinCancellationDialog> createState() => _PinCancellationDialogState();
}

class _PinCancellationDialogState extends State<PinCancellationDialog> {
  late TextEditingController _pinController;
  late TextEditingController _reasonController;
  late TextEditingController _qtyController;
  bool _showPin = false;
  bool _isLoading = false;
  int _remainingAttempts = 3;

  @override
  void initState() {
    super.initState();
    _pinController = TextEditingController();
    _reasonController = TextEditingController();
    _qtyController = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _pinController.dispose();
    _reasonController.dispose();
    _qtyController.dispose();
    super.dispose();
  }

  String _getTitle() {
    switch (widget.type) {
      case CancellationType.fullOrder:
        return 'Batalkan Seluruh Pesanan';
      case CancellationType.singleItem:
        return 'Batalkan Item';
      case CancellationType.reduceQty:
        return 'Kurangi Jumlah Item';
    }
  }

  String _getDescription() {
    switch (widget.type) {
      case CancellationType.fullOrder:
        return 'Semua item akan dibatalkan dan pesanan ditandai sebagai void';
      case CancellationType.singleItem:
        return '${widget.itemName} akan dibatalkan dan stok akan dikembalikan';
      case CancellationType.reduceQty:
        return 'Kurangi jumlah ${widget.itemName} dari ${widget.currentQty}';
    }
  }

  Future<void> _processCancellation() async {
    // Validation
    if (_pinController.text.isEmpty) {
      _showErrorSnackBar('PIN harus diisi');
      return;
    }

    if (_pinController.text.length != 6) {
      _showErrorSnackBar('PIN harus 6 digit');
      return;
    }

    if (widget.type == CancellationType.reduceQty) {
      final qty = int.tryParse(_qtyController.text);
      if (qty == null || qty <= 0) {
        _showErrorSnackBar('Jumlah harus angka positif');
        return;
      }

      if (qty >= (widget.currentQty ?? 1)) {
        _showErrorSnackBar(
          'Jumlah pengurangan harus lebih kecil dari jumlah saat ini',
        );
        return;
      }
    }

    setState(() => _isLoading = true);

    try {
      final dioClient = context.read<DioClient>();
      final reason = _reasonController.text.isNotEmpty
          ? _reasonController.text
          : 'Tidak ada alasan';

      late String endpoint;
      late Map<String, dynamic> data;

      switch (widget.type) {
        case CancellationType.fullOrder:
          endpoint = '/stores/active/pin/orders/${widget.orderId}/cancel-full';
          data = {'pin': _pinController.text, 'reason': reason};
          break;

        case CancellationType.singleItem:
          endpoint =
              '/stores/active/pin/orders/${widget.orderId}/items/${widget.itemId}/cancel';
          data = {'pin': _pinController.text, 'reason': reason};
          break;

        case CancellationType.reduceQty:
          endpoint =
              '/stores/active/pin/orders/${widget.orderId}/items/${widget.itemId}/reduce-qty';
          data = {
            'pin': _pinController.text,
            'qtyToRemove': int.parse(_qtyController.text),
            'reason': reason,
          };
          break;
      }

      final response = await dioClient.dio.post(endpoint, data: data);

      if (response.statusCode == 200) {
        _showSuccessSnackBar('Pembatalan berhasil');
        if (mounted) {
          Navigator.pop(context);
          widget.onSuccess();
        }
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 429) {
        // Locked
        _showErrorSnackBar(
          e.response?.data['message'] ?? 'Account terkunci',
        );
      } else if (e.response?.statusCode == 401) {
        // Invalid PIN
        setState(() {
          _remainingAttempts = e.response?.data['data']?['remainingAttempts'] ?? 0;
        });
        _showErrorSnackBar(
          'PIN salah. Sisa percobaan: $_remainingAttempts',
        );
        _pinController.clear();
      } else {
        _showErrorSnackBar(
          e.response?.data['message'] ?? 'Gagal memproses pembatalan',
        );
      }
    } catch (e) {
      _showErrorSnackBar('Terjadi kesalahan: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.orange,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getTitle(),
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _getDescription(),
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.grey,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // PIN Input
              Text(
                'PIN (6 digit)',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _pinController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                obscureText: !_showPin,
                textAlign: TextAlign.center,
                enabled: !_isLoading,
                style: const TextStyle(fontSize: 24, letterSpacing: 8),
                decoration: InputDecoration(
                  hintText: '••••••',
                  hintStyle: const TextStyle(fontSize: 24, letterSpacing: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  counterText: '',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _showPin ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () {
                      setState(() => _showPin = !_showPin);
                    },
                  ),
                ),
              ),
              if (_remainingAttempts > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Sisa percobaan: $_remainingAttempts',
                    style: TextStyle(
                      color: _remainingAttempts <= 1
                          ? Colors.red
                          : Colors.orange,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 16),

              // Quantity Reduction Input
              if (widget.type == CancellationType.reduceQty) ...[
                Text(
                  'Jumlah yang dikurangi',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _qtyController,
                        keyboardType: TextInputType.number,
                        enabled: !_isLoading,
                        decoration: InputDecoration(
                          hintText: '1',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          suffixText: '/ ${widget.currentQty}',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],

              // Reason Input
              Text(
                'Alasan Pembatalan (Opsional)',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _reasonController,
                maxLines: 3,
                minLines: 2,
                enabled: !_isLoading,
                decoration: InputDecoration(
                  hintText: 'Tuliskan alasan pembatalan...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isLoading
                          ? null
                          : () => Navigator.pop(context),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _processCancellation,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.check),
                      label: Text(
                        _isLoading ? 'Memproses...' : 'Konfirmasi',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Helper function to show cancellation dialog
void showPinCancellationDialog({
  required BuildContext context,
  required String orderId,
  String? itemId,
  String? itemName,
  int? currentQty,
  required CancellationType type,
  required VoidCallback onSuccess,
}) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => PinCancellationDialog(
      orderId: orderId,
      itemId: itemId,
      itemName: itemName,
      currentQty: currentQty,
      type: type,
      onSuccess: onSuccess,
    ),
  );
}
