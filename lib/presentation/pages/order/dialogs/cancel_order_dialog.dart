import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../data/services/pin_cancel_service.dart';

enum CancelType { fullOrder, singleItem, reduceQty }

class CancelOrderDialog extends StatefulWidget {
  final String orderId;
  final String? itemId;
  final String? itemName;
  final int? currentQty;
  final CancelType cancelType;
  final VoidCallback onSuccess;

  const CancelOrderDialog({
    Key? key,
    required this.orderId,
    this.itemId,
    this.itemName,
    this.currentQty,
    required this.cancelType,
    required this.onSuccess,
  }) : super(key: key);

  @override
  State<CancelOrderDialog> createState() => _CancelOrderDialogState();
}

class _CancelOrderDialogState extends State<CancelOrderDialog> {
  final _pinController = TextEditingController();
  final _reasonController = TextEditingController();
  final _qtyController = TextEditingController(text: '1');
  
  bool _showPin = false;
  bool _isLoading = false;
  int _remainingAttempts = 3;

  @override
  void dispose() {
    _pinController.dispose();
    _reasonController.dispose();
    _qtyController.dispose();
    super.dispose();
  }

  String _getTitle() {
    switch (widget.cancelType) {
      case CancelType.fullOrder:
        return 'Batalkan Seluruh Pesanan';
      case CancelType.singleItem:
        return 'Batalkan Item';
      case CancelType.reduceQty:
        return 'Kurangi Jumlah Item';
    }
  }

  String _getDescription() {
    switch (widget.cancelType) {
      case CancelType.fullOrder:
        return 'Semua item akan dibatalkan dan pesanan ditandai void';
      case CancelType.singleItem:
        return '${widget.itemName} akan dibatalkan';
      case CancelType.reduceQty:
        return 'Kurangi ${widget.itemName} dari ${widget.currentQty}';
    }
  }

  Future<void> _handleCancel() async {
    // Validation
    if (_pinController.text.isEmpty) {
      _showError('PIN harus diisi');
      return;
    }

    if (_pinController.text.length != 6) {
      _showError('PIN harus 6 digit');
      return;
    }

    if (widget.cancelType == CancelType.reduceQty) {
      final qty = int.tryParse(_qtyController.text);
      if (qty == null || qty <= 0) {
        _showError('Jumlah harus angka positif');
        return;
      }
      if (qty > (widget.currentQty ?? 1)) {
        _showError('Jumlah pengurangan harus lebih kecil atau sama dengan saat ini');
        return;
      }
    }

    setState(() => _isLoading = true);

    try {
      final dioClient = context.read<DioClient>();
      final service = PinCancelService(dioClient);
      final reason = _reasonController.text.isNotEmpty
          ? _reasonController.text
          : 'Tidak ada alasan';

      switch (widget.cancelType) {
        case CancelType.fullOrder:
          await service.cancelFullOrder(
            orderId: widget.orderId,
            pin: _pinController.text,
            reason: reason,
          );
          break;

        case CancelType.singleItem:
          await service.cancelOrderItem(
            orderId: widget.orderId,
            itemId: widget.itemId!,
            pin: _pinController.text,
            reason: reason,
          );
          break;

        case CancelType.reduceQty:
          await service.reduceItemQty(
            orderId: widget.orderId,
            itemId: widget.itemId!,
            qtyToRemove: int.parse(_qtyController.text),
            pin: _pinController.text,
            reason: reason,
          );
          break;
      }

      _showSuccess('Berhasil');
      if (mounted) {
        Navigator.pop(context);
        widget.onSuccess();
      }
    } catch (e) {
      final errorMsg = e.toString();
      if (errorMsg.contains('429') || errorMsg.contains('terkunci')) {
        _showError('Account terkunci 15 menit');
      } else if (errorMsg.contains('401') || errorMsg.contains('PIN salah')) {
        setState(() => _remainingAttempts = _remainingAttempts > 0 ? _remainingAttempts - 1 : 0);
        _showError('PIN salah. Sisa: $_remainingAttempts');
        _pinController.clear();
      } else {
        _showError(errorMsg);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green.shade700,
        duration: const Duration(seconds: 2),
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
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
                      color: _remainingAttempts <= 1 ? Colors.red : Colors.orange,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 16),

              // Quantity Reduction Input
              if (widget.cancelType == CancelType.reduceQty) ...[
                Text(
                  'Jumlah yang dikurangi',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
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
                const SizedBox(height: 16),
              ],

              // Reason Input
              Text(
                'Alasan (Opsional)',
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
                  hintText: 'Tuliskan alasan...',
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
                      onPressed: _isLoading ? null : () => Navigator.pop(context),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _handleCancel,
                      icon: _isLoading
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                          : const Icon(Icons.check),
                      label: Text(_isLoading ? 'Memproses...' : 'Konfirmasi'),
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

// Helper function
void showCancelDialog({
  required BuildContext context,
  required String orderId,
  String? itemId,
  String? itemName,
  int? currentQty,
  required CancelType cancelType,
  required VoidCallback onSuccess,
}) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => CancelOrderDialog(
      orderId: orderId,
      itemId: itemId,
      itemName: itemName,
      currentQty: currentQty,
      cancelType: cancelType,
      onSuccess: onSuccess,
    ),
  );
}
