import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/models/order/order_detail.dart';
import '../../data/models/order/split_bill_model.dart';
import '../../data/repositories/order_repository.dart';

class MoveItemDialog extends StatefulWidget {
  final String orderId;
  final OrderDetail orderDetail;
  final List<SplitBillModel> existingSplits;
  final OrderRepository repository;
  final List<dynamic> allOrders;

  const MoveItemDialog({
    super.key,
    required this.orderId,
    required this.orderDetail,
    required this.existingSplits,
    required this.repository,
    required this.allOrders,
  });

  @override
  State<MoveItemDialog> createState() => _MoveItemDialogState();
}

class _MoveItemDialogState extends State<MoveItemDialog> {
  late Map<String, int> selectedItems; // itemId -> quantity to move
  late String? selectedTargetOrderId; // Target order ID
  late final currencyFormat;
  late List<dynamic> availableOrders = []; // Orders to select from
  bool isLoadingOrders = true;
  String? errorLoadingOrders;

  @override
  void initState() {
    super.initState();
    selectedItems = {};
    selectedTargetOrderId = null;
    currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    _loadAvailableOrders();
  }

  Future<void> _loadAvailableOrders() async {
    try {
      setState(() => isLoadingOrders = true);

      // Filter orders: only pending/processing, NOT current order
      // allOrders contains Order objects from OrderResponse
      final filtered = <dynamic>[];

      for (final order in widget.allOrders) {
        try {
          // Extract status and ID safely
          String status = '';
          String orderId = '';

          if (order is Map) {
            status = (order['status'] as String? ?? '').toLowerCase();
            orderId = order['id'] as String? ?? '';
          } else {
            // Try to access as Order object
            final orderObj = order as dynamic;
            status = (orderObj.status as String? ?? '').toLowerCase();
            orderId = (orderObj.id as String? ?? '');
          }

          // Only include if status is pending/processing and NOT current order
          if ((status == 'pending' || status == 'processing') &&
              orderId.isNotEmpty &&
              orderId != widget.orderId) {
            filtered.add(order);
          }
        } catch (e) {
          debugPrint('⚠️ Skipping order due to error: $e');
          continue;
        }
      }

      if (!mounted) return;
      setState(() {
        availableOrders = filtered;
        isLoadingOrders = false;
      });

      debugPrint(
        '📋 Loaded ${filtered.length} available orders for moving items',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorLoadingOrders = e.toString();
        isLoadingOrders = false;
      });
      debugPrint('❌ Error loading available orders: $e');
    }
  }

  int getTotalSelectedAmount() {
    int total = 0;
    for (final item in widget.orderDetail.items) {
      final qty = selectedItems[item.id] ?? 0;
      if (qty > 0) {
        total += (item.unitPrice * qty).toInt();
      }
    }
    return total;
  }

  Future<void> _transferItems() async {
    if (selectedItems.isEmpty || selectedTargetOrderId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih item dan pesanan tujuan'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      // Show loading
      if (!mounted) return;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (loadingCtx) => const Dialog(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Memindahkan item...'),
              ],
            ),
          ),
        ),
      );

      // Build items list for transfer
      final itemsToTransfer = selectedItems.entries
          .where((entry) => entry.value > 0)
          .map((entry) => {'item_id': entry.key, 'qty': entry.value})
          .toList();

      debugPrint('📦 Transferring ${itemsToTransfer.length} items');
      debugPrint('  From: ${widget.orderId}');
      debugPrint('  To: $selectedTargetOrderId');

      // Call API to transfer items
      final response = await widget.repository.transferItems(
        sourceOrderId: widget.orderId,
        targetOrderId: selectedTargetOrderId!,
        items: itemsToTransfer,
      );

      if (!mounted) return;

      // Close loading dialog
      Navigator.of(context).pop();

      if (response['success'] == true) {
        // Show success message
        final transferredItems = response['data']['transferred_items'] as List?;
        final transferredItemCount = transferredItems?.length ?? 0;

        debugPrint('✅ Transfer successful: $transferredItemCount items');

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Berhasil memindahkan $transferredItemCount item'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );

        // Close dialog and return true to signal reload needed
        if (!mounted) return;
        Navigator.of(context).pop(true);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal: ${response['message'] ?? 'Unknown error'}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Error transferring items: $e');

      if (!mounted) return;

      // Try to close loading dialog if still open
      try {
        Navigator.of(context).pop();
      } catch (e) {
        debugPrint('⚠️ Could not close loading dialog: $e');
      }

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

  @override
  Widget build(BuildContext context) {
    final totalSelected = getTotalSelectedAmount();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 900, maxHeight: 700),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Pindahkan Item',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Dari: ${widget.orderDetail.orderNumber}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            // Content - Two column layout (Row)
            Expanded(
              child: Row(
                children: [
                  // Left column - Items selection
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Source order info
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.yellow[50],
                              border: Border.all(color: Colors.yellow[700]!),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Pesanan Sumber:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  widget.orderDetail.orderNumber,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  'Meja: ${widget.orderDetail.tableNumber} • ${widget.orderDetail.customerName}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Items title
                          const Text(
                            'Pilih Item untuk Dipindahkan:',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 10),
                          // Items list
                          ...widget.orderDetail.items.map((item) {
                            final qty = selectedItems[item.id] ?? 0;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: qty > 0
                                    ? Colors.green[50]
                                    : Colors.grey[100],
                                border: Border.all(
                                  color: qty > 0
                                      ? Colors.green[500]!
                                      : Colors.grey[300]!,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.productName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              '${item.quantity}x • ${currencyFormat.format(item.unitPrice)}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  // Quantity controls
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'Qty untuk dipindah:',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      Row(
                                        children: [
                                          ElevatedButton(
                                            onPressed: qty > 0
                                                ? () {
                                                    setState(() {
                                                      selectedItems[item.id] =
                                                          qty - 1;
                                                    });
                                                  }
                                                : null,
                                            style: ElevatedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              minimumSize: const Size(32, 32),
                                              backgroundColor: Colors.red[500],
                                              foregroundColor: Colors.white,
                                            ),
                                            child: const Text(
                                              '−',
                                              style: TextStyle(fontSize: 16),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              border: Border.all(
                                                color: Colors.grey[400]!,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              qty.toString(),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                          ElevatedButton(
                                            onPressed: qty < item.quantity
                                                ? () {
                                                    setState(() {
                                                      selectedItems[item.id] =
                                                          qty + 1;
                                                    });
                                                  }
                                                : null,
                                            style: ElevatedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              minimumSize: const Size(32, 32),
                                              backgroundColor:
                                                  Colors.green[500],
                                              foregroundColor: Colors.white,
                                            ),
                                            child: const Text(
                                              '+',
                                              style: TextStyle(fontSize: 16),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ],
                      ),
                    ),
                  ),
                  // Divider
                  Container(width: 1, color: Colors.grey[300]),
                  // Right column - Target orders selection
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pilih Pesanan Tujuan:',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (isLoadingOrders)
                            const Center(child: CircularProgressIndicator())
                          else if (errorLoadingOrders != null)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.red[50],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Error: $errorLoadingOrders',
                                style: const TextStyle(color: Colors.red),
                              ),
                            )
                          else if (availableOrders.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey[100],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Center(
                                child: Text(
                                  'Tidak ada pesanan lain\n(Status: pending/processing)',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            )
                          else
                            Column(
                              children: availableOrders.map((order) {
                                // Extract order data
                                final orderNumber = order is Map
                                    ? order['order_number'] ?? 'N/A'
                                    : (order as dynamic).orderNumber ?? 'N/A';
                                final tableNumber = order is Map
                                    ? order['table_number'] ?? 'N/A'
                                    : (order as dynamic).tableNumber ?? 'N/A';
                                final customerName = order is Map
                                    ? order['customer_name'] ?? 'Guest'
                                    : (order as dynamic).customerName ??
                                          'Guest';
                                final orderId = order is Map
                                    ? order['id'] ?? ''
                                    : (order as dynamic).id ?? '';
                                final isSelected =
                                    selectedTargetOrderId == orderId;

                                return GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      selectedTargetOrderId = orderId;
                                    });
                                  },
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? Colors.blue[50]
                                          : Colors.white,
                                      border: Border.all(
                                        color: isSelected
                                            ? Colors.blue[500]!
                                            : Colors.grey[300]!,
                                        width: isSelected ? 2 : 1,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceBetween,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                orderNumber,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            if (isSelected)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.orange,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: const Text(
                                                  'Terpilih',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Meja $tableNumber • $customerName',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Bottom summary and buttons
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                border: Border(top: BorderSide(color: Colors.grey[300]!)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Total yang akan dipindah:',
                        style: TextStyle(fontSize: 12),
                      ),
                      Text(
                        currencyFormat.format(totalSelected),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed:
                            selectedItems.isEmpty ||
                                selectedTargetOrderId == null
                            ? null
                            : _transferItems,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Pindahkan Item'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
