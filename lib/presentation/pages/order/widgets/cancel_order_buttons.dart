import 'package:flutter/material.dart';
import '../dialogs/cancel_order_dialog.dart';

class CancelOrderButtons extends StatelessWidget {
  final String orderId;
  final bool isCaptain;
  final VoidCallback onCancelSuccess;

  const CancelOrderButtons({
    Key? key,
    required this.orderId,
    required this.isCaptain,
    required this.onCancelSuccess,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (!isCaptain) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                showCancelDialog(
                  context: context,
                  orderId: orderId,
                  cancelType: CancelType.fullOrder,
                  onSuccess: onCancelSuccess,
                );
              },
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Batalkan Pesanan'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CancelItemButton extends StatelessWidget {
  final String orderId;
  final String itemId;
  final String itemName;
  final int quantity;
  final bool isCaptain;
  final VoidCallback onSuccess;

  const CancelItemButton({
    Key? key,
    required this.orderId,
    required this.itemId,
    required this.itemName,
    required this.quantity,
    required this.isCaptain,
    required this.onSuccess,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (!isCaptain) {
      return const SizedBox.shrink();
    }

    return PopupMenuButton<String>(
      onSelected: (value) {
        if (value == 'cancel') {
          showCancelDialog(
            context: context,
            orderId: orderId,
            itemId: itemId,
            itemName: itemName,
            cancelType: CancelType.singleItem,
            onSuccess: onSuccess,
          );
        } else if (value == 'reduce') {
          showCancelDialog(
            context: context,
            orderId: orderId,
            itemId: itemId,
            itemName: itemName,
            currentQty: quantity,
            cancelType: CancelType.reduceQty,
            onSuccess: onSuccess,
          );
        }
      },
      itemBuilder: (BuildContext context) => [
        const PopupMenuItem(
          value: 'cancel',
          child: Row(
            children: [
              Icon(Icons.close, color: Colors.red),
              SizedBox(width: 8),
              Text('Batalkan Item'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'reduce',
          child: Row(
            children: [
              Icon(Icons.remove, color: Colors.orange),
              SizedBox(width: 8),
              Text('Kurangi Jumlah'),
            ],
          ),
        ),
      ],
      child: Tooltip(
        message: 'Pilihan pembatalan',
        child: Icon(
          Icons.more_vert,
          color: Colors.red.shade300,
          size: 20,
        ),
      ),
    );
  }
}
