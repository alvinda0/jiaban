import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../data/models/order/order_response.dart';
import '../utils/order_helpers.dart';

/// Tabel daftar pesanan beserta tombol aksi per baris.
class OrdersDataTable extends StatefulWidget {
  final List<Order> orders;
  final bool isMergeMode;
  final Set<String> selectedOrderIds;
  final Set<String> processingOrders;
  final ValueChanged<String> onToggleSelection;
  final ValueChanged<String> onDetail;
  final ValueChanged<String> onPay;
  final void Function(String orderId, String tableNumber) onTransfer;
  final ValueChanged<String> onProcess;
  final ValueChanged<String>? onComplete;
  final ValueChanged<String>? onSplit;
  final ValueChanged<String>? onEditItems;
  final ValueChanged<String>? onMoveItem;
  final ValueChanged<String>? onCancelOrder;
  final Function(String orderId, String billType)? onPrint;
  final bool isCaptain;

  const OrdersDataTable({
    super.key,
    required this.orders,
    required this.isMergeMode,
    required this.selectedOrderIds,
    required this.processingOrders,
    required this.onToggleSelection,
    required this.onDetail,
    required this.onPay,
    required this.onTransfer,
    required this.onProcess,
    this.onComplete,
    this.onSplit,
    this.onEditItems,
    this.onMoveItem,
    this.onCancelOrder,
    this.onPrint,
    this.isCaptain = false,
  });

  @override
  State<OrdersDataTable> createState() => _OrdersDataTableState();
}

class _OrdersDataTableState extends State<OrdersDataTable> {
  late ScrollController _verticalScrollController;
  late ScrollController _horizontalScrollController;

  @override
  void initState() {
    super.initState();
    _verticalScrollController = ScrollController();
    _horizontalScrollController = ScrollController();
  }

  @override
  void dispose() {
    _verticalScrollController.dispose();
    _horizontalScrollController.dispose();
    super.dispose();
  }

  static const _headerStyle = TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 12,
  );
  static const _cellStyle = TextStyle(fontSize: 12);

  @override
  Widget build(BuildContext context) {
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            controller: _horizontalScrollController,
            scrollDirection: Axis.horizontal,
            child: RawScrollbar(
              controller: _verticalScrollController,
              thumbVisibility: true,
              trackVisibility: true,
              thickness: 8,
              radius: const Radius.circular(4),
              child: SingleChildScrollView(
                controller: _verticalScrollController,
                scrollDirection: Axis.vertical,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: MediaQuery.of(context).size.width,
                  ),
                  child: DataTable(
                    headingRowHeight: 40,
                    dataRowMinHeight: 65,
                    dataRowMaxHeight: 65,
                    columnSpacing: 24,
                    horizontalMargin: 20,
                    headingRowColor: WidgetStateProperty.all(Colors.grey[200]),
                    columns: [
                      if (widget.isMergeMode) _column('Pilih'),
                      _column('No. Pesanan'),
                      _column('Meja'),
                      _column('Customer'),
                      _column('Status Pesanan'),
                      _column('Status Masakan'),
                      _column('Metode Pembayaran'),
                      _column('Total'),
                      _column('Action'),
                    ],
                    rows: widget.orders
                        .map((o) => _buildRow(o, currencyFormat))
                        .toList(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  DataColumn _column(String label) =>
      DataColumn(label: Text(label, style: _headerStyle));

  DataRow _buildRow(Order order, NumberFormat currencyFormat) {
    final hasPaidPayment = order.paymentMethods.any((p) => p.status == 'PAID');
    final canBeMerged = !hasPaidPayment && order.dishStatus != 'CANCELLED';
    final isSelected = widget.selectedOrderIds.contains(order.id);

    // Order status (pending, processing, completed, etc.) - gunakan OrderHelpers untuk konsistensi
    final orderStatus = order.status.toUpperCase();
    final orderStatusColor = OrderHelpers.getStatusColor(orderStatus);

    // Dish status - juga gunakan OrderHelpers untuk warna yang sama
    final dishStatus = order.dishStatus.toUpperCase();
    final dishColor = OrderHelpers.getStatusColor(dishStatus);

    // Format payment methods
    String paymentMethodsText = '-';
    if (order.paymentMethods.isNotEmpty) {
      final methods = order.paymentMethods
          .map((pm) => _formatPaymentMethod(pm.method))
          .toSet() // Remove duplicates
          .join(', ');
      paymentMethodsText = methods.isNotEmpty ? methods : '-';
    }

    return DataRow(
      color: WidgetStateProperty.resolveWith<Color?>(
        (states) => isSelected ? Colors.blue[50] : null,
      ),
      cells: [
        if (widget.isMergeMode)
          DataCell(
            Checkbox(
              value: isSelected,
              onChanged: canBeMerged
                  ? (_) => widget.onToggleSelection(order.id)
                  : null,
            ),
          ),
        DataCell(
          Row(
            children: [
              Text(
                order.orderNumber,
                style: _cellStyle.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Colors.blue[800],
                ),
              ),
              if (order.isSplit) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.purple[100],
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.purple[300]!),
                  ),
                  child: Text(
                    'SPLIT',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.purple[700],
                    ),
                  ),
                ),
              ],
              if (order.hasMergedItems) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange[100],
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: Colors.orange[300]!),
                  ),
                  child: Text(
                    'GABUNG',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange[700],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        DataCell(Text(order.tableNumber, style: _cellStyle)),
        DataCell(Text(order.customerName, style: _cellStyle)),
        DataCell(_statusChip(orderStatus, orderStatusColor)),
        DataCell(
          _statusChip(OrderHelpers.translateDishStatus(dishStatus), dishColor),
        ),
        DataCell(Text(paymentMethodsText, style: _cellStyle)),
        DataCell(
          Text(
            currencyFormat.format(order.totalAmount),
            style: _cellStyle.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        DataCell(_buildActions(order, hasPaidPayment)),
      ],
    );
  }

  // Helper method to format payment method names
  String _formatPaymentMethod(String method) {
    final methodMap = {
      'CASH': 'Cash',
      'DEBIT': 'Debit',
      'CREDIT': 'Credit',
      'QRIS': 'QRIS',
      'TRANSFER': 'Transfer',
      'E_WALLET': 'E-Wallet',
      'COMPLIMENTARY': 'COMPLIMENTARY',
    };
    return methodMap[method.toUpperCase()] ?? method;
  }

  Widget _buildActions(Order order, bool hasPaidPayment) {
    final isProcessing = widget.processingOrders.contains(order.id);
    final canProcess = order.status.toLowerCase() == 'pending';
    final isPaidStatus =
        order.status.toLowerCase() == 'paid' ||
        order.status.toLowerCase() == 'completed';
    final isVoid = order.status.toLowerCase() == 'void';

    // Show Split Bill button if:
    // 1. Order can be split (not paid yet) OR
    // 2. Order is already split (to view/edit splits regardless of payment status)
    final showSplitButton =
        widget.onSplit != null && (!hasPaidPayment || order.isSplit);

    debugPrint(
      '🔍 Split button check: isSplit=${order.isSplit}, hasPaidPayment=$hasPaidPayment, showButton=$showSplitButton',
    );
    debugPrint(
      '🔍 Complete button check: order=${order.orderNumber}, status=${order.status}, hasPaidPayment=$hasPaidPayment, isPaidStatus=$isPaidStatus, showButton=${hasPaidPayment && !isPaidStatus}',
    );

    // If order is void, hide all action buttons except Detail (for viewing)
    if (isVoid) {
      return Scrollbar(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _actionButton(
                label: 'Detail',
                color: Colors.grey[600]!,
                onPressed: () => widget.onDetail(order.id),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  'VOID',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scrollbar(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _actionButton(
              label: 'Detail',
              color: Colors.grey[600]!,
              onPressed: () => widget.onDetail(order.id),
            ),
            const SizedBox(width: 6),
            if (canProcess)
              _actionButton(
                label: 'Proses',
                color: Colors.cyan[600]!,
                onPressed: isProcessing
                    ? null
                    : () => widget.onProcess(order.id),
                child: isProcessing
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : null,
              ),
            if (canProcess) const SizedBox(width: 6),
            // Show "Item" button for unpaid orders to edit items
            if (!hasPaidPayment)
              _actionButton(
                label: 'Item',
                color: Colors.indigo[600]!,
                onPressed: () => widget.onEditItems?.call(order.id),
              ),
            if (!hasPaidPayment) const SizedBox(width: 6),
            if (!hasPaidPayment)
              _actionButton(
                label: 'Bayar',
                color: Colors.green[600]!,
                onPressed: () => widget.onPay(order.id),
              ),
            if (!hasPaidPayment) const SizedBox(width: 6),
            if (hasPaidPayment && !isPaidStatus && widget.onComplete != null)
              _actionButton(
                label: 'Selesai',
                color: Colors.orange[600]!,
                onPressed: () => widget.onComplete!(order.id),
              ),
            if (hasPaidPayment && !isPaidStatus && widget.onComplete != null)
              const SizedBox(width: 6),
            // Show "Split Bill" button:
            // - For unpaid orders: to create/edit split
            // - For split orders: to view split details (even if paid)
            if (showSplitButton)
              _actionButton(
                label: order.isSplit ? 'Split Bill' : 'Split',
                color: Colors.purple[600]!,
                onPressed: () => widget.onSplit!(order.id),
              ),
            if (showSplitButton) const SizedBox(width: 6),
            // Show "Pindah Item" button when order status is pending or processing
            if (widget.onMoveItem != null &&
                (order.status.toLowerCase() == 'pending' ||
                    order.status.toLowerCase() == 'processing'))
              _actionButton(
                label: 'Pindah Item',
                color: Colors.cyan[600]!,
                onPressed: () => widget.onMoveItem!(order.id),
              ),
            if (widget.onMoveItem != null &&
                (order.status.toLowerCase() == 'pending' ||
                    order.status.toLowerCase() == 'processing'))
              const SizedBox(width: 6),
            // Hide "Meja" button if order is fully paid
            if (!isPaidStatus)
              _actionButton(
                label: 'Meja',
                color: Colors.teal[600]!,
                onPressed: () => widget.onTransfer(order.id, order.tableNumber),
              ),
            if (!isPaidStatus) const SizedBox(width: 6),
            // Cancel order button - only for Captain and unpaid orders
            if (widget.isCaptain &&
                !hasPaidPayment &&
                widget.onCancelOrder != null)
              _actionButton(
                label: 'Batalkan',
                color: Colors.red[600]!,
                onPressed: () => widget.onCancelOrder!(order.id),
              ),
            if (widget.isCaptain &&
                !hasPaidPayment &&
                widget.onCancelOrder != null)
              const SizedBox(width: 6),
            // Print button - untuk print Open Bill atau Close Bill
            // Hide print button if order is split AND already paid
            if (widget.onPrint != null && !(order.isSplit && hasPaidPayment))
              _actionButton(
                label: 'Print',
                color: Colors.amber[700]!,
                onPressed: () => _showPrintDialog(order.id),
              ),
          ],
        ),
      ),
    );
  }

  void _showPrintDialog(String orderId) {
    // Call the parent callback to show print dialog
    widget.onPrint?.call(orderId, '');
  }

  Widget _statusChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required Color color,
    required VoidCallback? onPressed,
    Widget? child,
  }) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        minimumSize: const Size(60, 42),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
      child:
          child ??
          Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
    );
  }
}

/// Bar pagination di bawah tabel.
class OrdersPaginationBar extends StatelessWidget {
  final int total;
  final int currentPage;
  final int limit;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const OrdersPaginationBar({
    super.key,
    required this.total,
    required this.currentPage,
    required this.limit,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final totalPages = (total / limit).ceil();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        border: Border(top: BorderSide(color: Colors.grey[300]!)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Total: $total pesanan | Halaman $currentPage dari $totalPages',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: currentPage > 1 ? onPrevious : null,
              ),
              Text(
                '$currentPage',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: currentPage < totalPages ? onNext : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
