import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:jiaban/presentation/pages/tables/utils/table_sorter.dart';

import '../../../../data/models/order/order_detail.dart';
import 'cancel_order_dialog.dart';

class OrderFilterValues {
  final String? method;
  final String? statusPembayaran;
  final String? statusPesanan;
  final DateTime? startDate;
  final TimeOfDay? startTime;
  final DateTime? endDate;
  final TimeOfDay? endTime;

  const OrderFilterValues({
    this.method,
    this.statusPembayaran,
    this.statusPesanan,
    this.startDate,
    this.startTime,
    this.endDate,
    this.endTime,
  });
}

Future<OrderFilterValues?> showOrderFilterDialog(
  BuildContext context,
  OrderFilterValues initial,
) {
  String? method = initial.method;
  String? statusPembayaran = initial.statusPembayaran;
  String? statusPesanan = initial.statusPesanan;
  DateTime? startDate = initial.startDate;
  TimeOfDay? startTime = initial.startTime;
  DateTime? endDate = initial.endDate;
  TimeOfDay? endTime = initial.endTime;

  return showDialog<OrderFilterValues>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        Widget dropdownField({
          required String title,
          required String hint,
          required String? value,
          required List<DropdownMenuItem<String>> items,
          required ValueChanged<String?> onChanged,
        }) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: value,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                hint: Text(hint),
                items: items,
                onChanged: (v) => setState(() => onChanged(v)),
              ),
              const SizedBox(height: 16),
            ],
          );
        }

        Widget dateButton({
          required DateTime? value,
          required String hint,
          required DateTime lastDate,
          required ValueChanged<DateTime> onPicked,
        }) {
          return Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: value ?? DateTime.now(),
                  firstDate: DateTime(2020),
                  lastDate: lastDate,
                );
                if (date != null) setState(() => onPicked(date));
              },
              icon: const Icon(Icons.calendar_today, size: 16),
              label: Text(
                value != null ? DateFormat('dd/MM/yyyy').format(value) : hint,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          );
        }

        Widget timeButton({
          required TimeOfDay? value,
          required TimeOfDay initial,
          required ValueChanged<TimeOfDay> onPicked,
        }) {
          return Expanded(
            child: OutlinedButton.icon(
              onPressed: () async {
                final time = await showTimePicker(
                  context: context,
                  initialTime: value ?? initial,
                );
                if (time != null) setState(() => onPicked(time));
              },
              icon: const Icon(Icons.access_time, size: 16),
              label: Text(
                value?.format(context) ?? 'Waktu',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          );
        }

        return AlertDialog(
          title: const Text('Filter Pesanan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                dropdownField(
                  title: 'Metode Pembayaran:',
                  hint: 'Semua Metode',
                  value: method,
                  items: const [
                    DropdownMenuItem<String>(
                      value: null,
                      child: Text('Semua Metode'),
                    ),
                    DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
                    DropdownMenuItem(value: 'TUNAI', child: Text('Tunai')),
                    DropdownMenuItem(value: 'EDC', child: Text('EDC')),
                  ],
                  onChanged: (v) => method = v,
                ),
                dropdownField(
                  title: 'Status Pembayaran:',
                  hint: 'Semua Status',
                  value: statusPembayaran,
                  items: const [
                    DropdownMenuItem<String>(
                      value: null,
                      child: Text('Semua Status'),
                    ),
                    DropdownMenuItem(value: 'PAID', child: Text('Lunas')),
                    DropdownMenuItem(
                      value: 'PENDING_PAYMENT',
                      child: Text('Pending Bayar'),
                    ),
                    DropdownMenuItem(value: 'FAILED', child: Text('Gagal')),
                  ],
                  onChanged: (v) => statusPembayaran = v,
                ),
                dropdownField(
                  title: 'Status Pesanan:',
                  hint: 'Semua Status',
                  value: statusPesanan,
                  items: const [
                    DropdownMenuItem<String>(
                      value: null,
                      child: Text('Semua Status'),
                    ),
                    DropdownMenuItem(
                      value: 'RECEIVED',
                      child: Text('Diterima'),
                    ),
                    DropdownMenuItem(
                      value: 'PROCESSING',
                      child: Text('Diproses'),
                    ),
                    DropdownMenuItem(
                      value: 'COMPLETED',
                      child: Text('Selesai'),
                    ),
                    DropdownMenuItem(
                      value: 'CANCELLED',
                      child: Text('Dibatalkan'),
                    ),
                  ],
                  onChanged: (v) => statusPesanan = v,
                ),
                const Text(
                  'Rentang Waktu:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    dateButton(
                      value: startDate,
                      hint: 'Mulai',
                      lastDate: DateTime.now(),
                      onPicked: (d) => startDate = d,
                    ),
                    const SizedBox(width: 8),
                    timeButton(
                      value: startTime,
                      initial: const TimeOfDay(hour: 0, minute: 0),
                      onPicked: (t) => startTime = t,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    dateButton(
                      value: endDate,
                      hint: 'Selesai',
                      lastDate: DateTime.now().add(const Duration(days: 1)),
                      onPicked: (d) => endDate = d,
                    ),
                    const SizedBox(width: 8),
                    timeButton(
                      value: endTime,
                      initial: TimeOfDay.now(),
                      onPicked: (t) => endTime = t,
                    ),
                  ],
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
              onPressed: () => Navigator.pop(
                dialogContext,
                OrderFilterValues(
                  method: method,
                  statusPembayaran: statusPembayaran,
                  statusPesanan: statusPesanan,
                  startDate: startDate,
                  startTime: startTime,
                  endDate: endDate,
                  endTime: endTime,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
              ),
              child: const Text('Terapkan'),
            ),
          ],
        );
      },
    ),
  );
}

/// Menampilkan daftar meja. Mengembalikan ID meja tujuan yang dipilih,
/// atau `null` jika dibatalkan.
Future<String?> showTransferTableDialog(
  BuildContext context, {
  required String currentTableNumber,
  required List<dynamic> tables,
}) {
  String? selectedTableId;
  String? selectedTableNumber;

  // Sort tables menggunakan TableSorter
  final sortedTables = TableSorter.sortTablesByFloor<Map<String, dynamic>>(
    tables.cast<Map<String, dynamic>>(),
    (table) => (table['number'] ?? table['table_number'] ?? '').toString(),
  );
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Container(
            width: 700,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 20,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFE0E0E0)),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pindah Meja',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1A1A1A),
                            ),
                          ),
                          const SizedBox(height: 4),
                          RichText(
                            text: TextSpan(
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF666666),
                              ),
                              children: [
                                const TextSpan(text: 'Dari meja '),
                                TextSpan(
                                  text: currentTableNumber,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF2196F3),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close, size: 24),
                        style: IconButton.styleFrom(
                          foregroundColor: const Color(0xFF666666),
                        ),
                      ),
                    ],
                  ),
                ),

                // Content
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Pilih meja tujuan untuk memindahkan pesanan:',
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF666666),
                          ),
                        ),
                        const SizedBox(height: 20),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                childAspectRatio: 1.8,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                              ),
                          itemCount: sortedTables.length,
                          itemBuilder: (context, index) {
                            final table = sortedTables[index];
                            final tableNumber =
                                (table['number'] ?? table['table_number'])
                                    ?.toString() ??
                                '';
                            final tableId = table['id']?.toString() ?? '';
                            final tableType =
                                table['type']?.toString() ?? 'reguler';
                            final isOccupied =
                                table['is_occupied'] == true ||
                                table['is_occupied'] == 'true';
                            final isCurrentTable =
                                tableNumber == currentTableNumber;
                            final isSelected = selectedTableId == tableId;

                            if (isCurrentTable) {
                              return const SizedBox.shrink();
                            }

                            // Type label dan warna berdasarkan tipe meja
                            String typeLabel = 'Reguler';
                            IconData typeIcon = Icons.restaurant;
                            List<Color> gradientColors = [
                              const Color(0xFF5B56E5),
                              const Color(0xFF7C78F0),
                            ];
                            Color accentColor = const Color(0xFF5B56E5);

                            // Jika meja terisi, gunakan warna merah
                            if (isOccupied) {
                              gradientColors = [
                                const Color(0xFFFF5252),
                                const Color(0xFFFF6E6E),
                              ];
                              accentColor = const Color(0xFFFF5252);
                            }

                            if (tableType == 'lantai2') {
                              typeLabel = 'Lantai 2';
                              typeIcon = Icons.stairs;
                            } else if (tableType == 'takeaway') {
                              typeLabel = 'Take Away';
                              typeIcon = Icons.shopping_bag_outlined;
                            } else if (tableType == 'vvip') {
                              typeLabel = 'Club 21';
                              typeIcon = Icons.star;
                            }

                            return Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () {
                                  setState(() {
                                    selectedTableId = tableId;
                                    selectedTableNumber = tableNumber;
                                  });
                                },
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: isSelected
                                          ? [
                                              accentColor,
                                              accentColor.withOpacity(0.7),
                                            ]
                                          : gradientColors,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isSelected
                                          ? accentColor
                                          : const Color(0xFFE0E0E0),
                                      width: isSelected ? 2 : 1,
                                    ),
                                    boxShadow: [
                                      if (isSelected)
                                        BoxShadow(
                                          color: accentColor.withOpacity(0.3),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            tableNumber,
                                            style: const TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                          if (isOccupied) ...[
                                            const SizedBox(width: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                              child: const Icon(
                                                Icons.people,
                                                size: 12,
                                                color: Color(0xFFFF5252),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Icon(
                                            Icons.restaurant,
                                            size: 14,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            typeLabel,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // Footer
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(top: BorderSide(color: Color(0xFFE0E0E0))),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(color: Color(0xFFE0E0E0)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'Batal',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF666666),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: selectedTableId != null
                              ? () => Navigator.pop(
                                  dialogContext,
                                  selectedTableId,
                                )
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2196F3),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            disabledBackgroundColor: const Color(0xFFE0E0E0),
                            disabledForegroundColor: const Color(0xFF999999),
                          ),
                          child: const Text(
                            'Pindah Meja',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Menampilkan detail order dalam dialog
Future<void> showOrderDetailDialog(
  BuildContext context, {
  required String orderId,
  required dynamic orderRepository,
  Function(String orderId, String tableNumber)? onTransferTable,
  bool isCaptain = false,
  VoidCallback? onOrderChanged,
}) async {
  // Fetch order detail first
  OrderDetail? orderDetail;
  bool isLoading = true;
  String? errorMessage;
  int retryCount = 0;

  return showDialog(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) {
        // Load data if not loaded yet OR if refresh is needed
        if (isLoading) {
          orderRepository
              .getOrderDetailObject(orderId)
              .then((detail) {
                if (context.mounted) {
                  setState(() {
                    orderDetail = detail;
                    isLoading = false;
                    errorMessage = null;
                  });
                }
              })
              .catchError((error) {
                if (context.mounted) {
                  setState(() {
                    // Check if it's a parsing error from Infinity/NaN
                    final errorStr = error.toString().toLowerCase();
                    if (errorStr.contains('infinity') ||
                        errorStr.contains('nan') ||
                        errorStr.contains('finite')) {
                      errorMessage =
                          'Kesalahan parsing data order. Silakan coba lagi.';
                    } else {
                      errorMessage = error.toString();
                    }
                    isLoading = false;
                  });
                }
              });
        }

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 40,
            vertical: 40,
          ),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 900, maxHeight: 800),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.blue[700],
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Detail Pesanan',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(dialogContext),
                        tooltip: 'Close',
                      ),
                    ],
                  ),
                ),
                // Content
                Expanded(
                  child: isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : errorMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  size: 64,
                                  color: Colors.red,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 14),
                                ),
                                const SizedBox(height: 16),
                                Column(
                                  children: [
                                    ElevatedButton.icon(
                                      onPressed: () {
                                        retryCount++;
                                        setState(() {
                                          isLoading = true;
                                          errorMessage = null;
                                        });
                                      },
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Coba Lagi'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.blue,
                                        foregroundColor: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(dialogContext),
                                      child: const Text('Tutup'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildOrderInfoSectionReal(orderDetail!),
                              const SizedBox(height: 24),
                              _buildItemsSectionReal(
                                orderDetail!,
                                orderId,
                                isCaptain,
                                context,
                                () {
                                  setState(() => isLoading = true);
                                  onOrderChanged?.call();
                                },
                              ),
                              const SizedBox(height: 24),
                              _buildPaymentSummarySectionReal(orderDetail!),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

// OrderDetail, OrderDetailItem, and TaxItem are now imported from the models

Widget _buildOrderInfoSectionReal(OrderDetail order) {
  // Helper function to convert UTC to UTC+7
  String formatCreatedAt(String dateStr) {
    try {
      debugPrint('🕐 [DEBUG] formatCreatedAt input: $dateStr');
      final utcDate = DateTime.parse(dateStr);
      debugPrint('🕐 [DEBUG] formatCreatedAt parsed UTC: $utcDate');
      final localDate = utcDate.add(const Duration(hours: 7));
      debugPrint('🕐 [DEBUG] formatCreatedAt after +7h: $localDate');

      // Format tanpa locale - langsung tampilkan UTC+7
      final day = localDate.day.toString().padLeft(2, '0');
      final month = localDate.month.toString().padLeft(2, '0');
      final year = localDate.year;
      final hour = localDate.hour.toString().padLeft(2, '0');
      final minute = localDate.minute.toString().padLeft(2, '0');
      final second = localDate.second.toString().padLeft(2, '0');

      final formatted = '$day-$month-$year $hour:$minute:$second WIB';
      debugPrint('🕐 [DEBUG] formatCreatedAt output: $formatted');
      return formatted;
    } catch (e) {
      debugPrint('❌ [DEBUG] formatCreatedAt error: $e');
      return dateStr;
    }
  }

  Color getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'PAID':
      case 'COMPLETED':
        return Colors.green;
      case 'PENDING':
      case 'RECEIVED':
        return Colors.orange;
      case 'PROCESSING':
        return Colors.blue;
      case 'CANCELLED':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget buildInfoItem(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.blue[50],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 20, color: Colors.blue[700]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  return Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.grey[50],
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey[200]!),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Informasi Pesanan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: getStatusColor(order.status),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                order.status.toLowerCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Row layout - 2 columns
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left column
            Expanded(
              child: Column(
                children: [
                  buildInfoItem(Icons.receipt_long, 'Order ID', order.id),
                  const SizedBox(height: 16),
                  buildInfoItem(Icons.person, 'Customer', order.customerName),
                  const SizedBox(height: 16),
                  buildInfoItem(
                    Icons.table_restaurant,
                    'Table Number',
                    order.tableNumber,
                  ),
                  const SizedBox(height: 16),
                  buildInfoItem(
                    Icons.access_time,
                    'Created At',
                    formatCreatedAt(order.createdAt),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 20),
            // Right column
            Expanded(
              child: Column(
                children: [
                  buildInfoItem(Icons.store, 'Store', order.storeName),
                  const SizedBox(height: 16),
                  buildInfoItem(Icons.phone, 'Phone', order.customerPhone),
                  const SizedBox(height: 16),
                  buildInfoItem(
                    Icons.restaurant_menu,
                    'Order Method',
                    _formatOrderMethod(order.orderMethod),
                  ),
                  if (order.notes.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    buildInfoItem(Icons.note, 'Notes', order.notes),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

String _formatOrderMethod(String method) {
  switch (method.toUpperCase()) {
    case 'DINE_IN':
      return 'Dine In';
    case 'TAKEAWAY':
      return 'Takeaway';
    case 'DELIVERY':
      return 'Delivery';
    default:
      return method;
  }
}

Widget _buildItemsSectionReal(
  OrderDetail order,
  String orderId,
  bool isCaptain,
  BuildContext context,
  VoidCallback onRefresh,
) {
  // Check if order is completed and paid
  final isCompletedAndPaid =
      order.status.toLowerCase() == 'paid' ||
      order.status.toLowerCase() == 'completed';
  final activeCount = order.items
      .where(
        (i) =>
            i.status.toUpperCase() != 'CANCELLED' &&
            i.status.toUpperCase() != 'VOIDED' &&
            i.status.toLowerCase() != 'void',
      )
      .length;
  final cancelledCount = order.items
      .where(
        (i) =>
            i.status.toUpperCase() == 'CANCELLED' ||
            i.status.toUpperCase() == 'VOIDED' ||
            i.status.toLowerCase() == 'void',
      )
      .length;

  // Group items by merged_from_order_number
  final originalItems = order.items
      .where(
        (i) =>
            i.mergedFromOrderNumber == null || i.mergedFromOrderNumber!.isEmpty,
      )
      .toList();
  final mergedItemsMap = <String, List<OrderDetailItem>>{};

  for (final item in order.items) {
    if (item.mergedFromOrderNumber != null &&
        item.mergedFromOrderNumber!.isNotEmpty) {
      if (!mergedItemsMap.containsKey(item.mergedFromOrderNumber)) {
        mergedItemsMap[item.mergedFromOrderNumber!] = [];
      }
      mergedItemsMap[item.mergedFromOrderNumber]!.add(item);
    }
  }

  // Format created date - convert to UTC+7
  String formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      // Convert UTC to UTC+7 by adding 7 hours
      final localDate = date.add(const Duration(hours: 7));

      // Format without locale dependency
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'Mei',
        'Jun',
        'Jul',
        'Agu',
        'Sep',
        'Okt',
        'Nov',
        'Des',
      ];
      final monthName = months[localDate.month - 1];
      return '${localDate.day.toString().padLeft(2, '0')} $monthName ${localDate.year}, ${localDate.hour.toString().padLeft(2, '0')}:${localDate.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateStr;
    }
  }

  return Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.grey[50],
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey[200]!),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Items',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                if (activeCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.green[200]!),
                    ),
                    child: Text(
                      '$activeCount active',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.green[700],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (cancelledCount > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.red[200]!),
                    ),
                    child: Text(
                      '$cancelledCount cancelled',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.red[700],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Original items
        if (originalItems.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.green[50],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.schedule, size: 16, color: Colors.green[700]),
                const SizedBox(width: 8),
                Text(
                  'Pesanan Awal - ${formatDate(order.createdAt)}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.green[700],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ...originalItems.map(
            (item) => _buildItemRowReal(
              item,
              orderId,
              isCaptain,
              context,
              onRefresh,
              isCompletedAndPaid,
            ),
          ),
        ],

        // Merged items grouped by source order
        ...mergedItemsMap.entries.map((entry) {
          final sourceOrderNumber = entry.key;
          final items = entry.value;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.call_merge, size: 16, color: Colors.orange[700]),
                    const SizedBox(width: 8),
                    Text(
                      'Gabung Orderan dari $sourceOrderNumber',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.orange[700],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ...items.map(
                (item) => _buildItemRowReal(
                  item,
                  orderId,
                  isCaptain,
                  context,
                  onRefresh,
                  isCompletedAndPaid,
                ),
              ),
            ],
          );
        }),
      ],
    ),
  );
}

Widget _buildItemRowReal(
  OrderDetailItem item,
  String orderId,
  bool isCaptain,
  BuildContext context,
  VoidCallback onRefresh,
  bool isCompletedAndPaid,
) {
  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  // Check both lowercase 'void' and uppercase 'VOIDED' for compatibility
  final isCancelled =
      item.status.toUpperCase() == 'CANCELLED' ||
      item.status.toUpperCase() == 'VOIDED' ||
      item.status.toLowerCase() == 'void';

  return Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: isCancelled ? Colors.red[50] : Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(
        color: isCancelled ? Colors.red[200]! : Colors.grey[300]!,
      ),
    ),
    child: Column(
      children: [
        Row(
          children: [
            // Product Image
            if (item.imageUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  item.imageUrl,
                  width: 60,
                  height: 60,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.fastfood, color: Colors.grey),
                  ),
                ),
              )
            else
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.fastfood, color: Colors.grey),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.productName,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      decoration: isCancelled
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  // Display variants if available
                  if (item.variants != null && item.variants!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      item.variants!.map((v) => v.optionName).join(', '),
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[600],
                        fontStyle: FontStyle.italic,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    '${item.quantity} x ${currencyFormat.format(item.unitPrice)}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                  // Display notes if available
                  if (item.note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.note, size: 12, color: Colors.orange[700]),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            item.note,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.orange[700],
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.note_outlined,
                          size: 12,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '-',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey[400],
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (isCancelled)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red[100],
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        item.status.toUpperCase(),
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.red[700],
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Text(
              currencyFormat.format(item.totalPrice),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                decoration: isCancelled ? TextDecoration.lineThrough : null,
              ),
            ),
          ],
        ),
        // Cancel buttons - only show if Captain, item is not already cancelled, and order is not completed/paid
        if (isCaptain && !isCancelled && !isCompletedAndPaid) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ElevatedButton.icon(
                onPressed: () {
                  showCancelDialog(
                    context: context,
                    orderId: orderId,
                    itemId: item.id,
                    itemName: item.productName,
                    currentQty: item.quantity,
                    cancelType: CancelType.singleItem,
                    onSuccess: onRefresh,
                  );
                },
                icon: const Icon(Icons.close, size: 14),
                label: const Text('Batalkan'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () {
                  showCancelDialog(
                    context: context,
                    orderId: orderId,
                    itemId: item.id,
                    itemName: item.productName,
                    currentQty: item.quantity,
                    cancelType: CancelType.reduceQty,
                    onSuccess: onRefresh,
                  );
                },
                icon: const Icon(Icons.remove, size: 14),
                label: const Text('Kurangi Qty'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade600,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

Widget _buildPaymentSummarySectionReal(OrderDetail order) {
  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  return Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.grey[50],
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey[200]!),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ringkasan Pembayaran',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        _buildPaymentRow('Subtotal', currencyFormat.format(order.baseAmount)),
        if (order.adjustmentAmount != 0) ...[
          const SizedBox(height: 12),
          _buildPaymentRow(
            'Penyesuaian',
            currencyFormat.format(order.adjustmentAmount.abs()),
            color: Colors.green[700],
          ),
        ],
        if (order.discounts.isNotEmpty)
          ...order.discounts.map(
            (discount) => Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _buildPaymentRow(
                discount.name,
                '- ${currencyFormat.format(discount.amount)}',
                color: Colors.red[700],
              ),
            ),
          )
        else if (order.discountAmount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _buildPaymentRow(
              'Diskon',
              '- ${currencyFormat.format(order.discountAmount)}',
              color: Colors.red[700],
            ),
          ),
        if (order.taxes.isNotEmpty)
          ...order.taxes.map(
            (tax) => Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _buildPaymentRow(
                '${tax.name} (${tax.rate.toStringAsFixed(1)}%)',
                currencyFormat.format(tax.amount),
              ),
            ),
          )
        else if (order.taxAmount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _buildPaymentRow(
              'Pajak (${order.taxRate.toStringAsFixed(1)}%)',
              currencyFormat.format(order.taxAmount),
            ),
          ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Divider(height: 1),
        ),
        _buildPaymentRow(
          'Total',
          currencyFormat.format(order.totalAmount),
          isBold: true,
          fontSize: 20,
          color: Colors.blue[900],
        ),
      ],
    ),
  );
}

Widget _buildOrderInfoSection(String orderId) {
  return Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.grey[50],
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey[200]!),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Informasi Pesanan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.orange,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'pending',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildInfoRow(Icons.receipt_long, 'Order ID', orderId),
        const Divider(height: 24),
        _buildInfoRow(Icons.store, 'Store', 'Toko Contoh'),
        const Divider(height: 24),
        _buildInfoRow(Icons.person, 'Customer', ''),
        const Divider(height: 24),
        _buildInfoRow(Icons.phone, 'Phone', ''),
        const Divider(height: 24),
        _buildInfoRow(Icons.table_restaurant, 'Table Number', 'A2'),
        const Divider(height: 24),
        _buildInfoRow(Icons.restaurant_menu, 'Order Method', 'Dine In'),
        const Divider(height: 24),
        _buildInfoRow(
          Icons.access_time,
          'Created At',
          '07 Nov 2026, 21:44 WIB',
        ),
      ],
    ),
  );
}

Widget _buildInfoRow(IconData icon, String label, String value) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.blue[50],
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 20, color: Colors.blue[700]),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _buildItemsSection() {
  return Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.grey[50],
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey[200]!),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Items',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green[200]!),
                  ),
                  child: Text(
                    '1 active',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.green[700],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildItemRow('Sate ayam', 1, 70000),
      ],
    ),
  );
}

Widget _buildItemRow(String name, int qty, int price) {
  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  return Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.grey[300]!),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$qty x ${currencyFormat.format(price ~/ qty)}',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
        Text(
          currencyFormat.format(price),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );
}

Widget _buildPaymentSummarySection() {
  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  return Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.grey[50],
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey[200]!),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Ringkasan Pembayaran',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        _buildPaymentRow('Subtotal', currencyFormat.format(70000)),
        const SizedBox(height: 12),
        _buildPaymentRow('Pajak (10%)', currencyFormat.format(7000)),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Divider(height: 1),
        ),
        _buildPaymentRow(
          'Total',
          currencyFormat.format(77000),
          isBold: true,
          fontSize: 18,
          color: Colors.blue[900],
        ),
      ],
    ),
  );
}

Widget _buildPaymentRow(
  String label,
  String value, {
  bool isBold = false,
  double fontSize = 14,
  Color? color,
}) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        label,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          color: color ?? Colors.black87,
        ),
      ),
      Text(
        value,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
          color: color ?? Colors.black87,
        ),
      ),
    ],
  );
}
