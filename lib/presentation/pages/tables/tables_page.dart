import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/dio_client.dart';
import '../../../data/repositories/qr_code_repository.dart';
import '../../../data/repositories/order_repository.dart';
import '../../bloc/qr_code/qr_code_bloc.dart';
import '../../bloc/qr_code/qr_code_event.dart';
import '../../bloc/qr_code/qr_code_state.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/table_qr_dialog.dart';
import '../../widgets/create_qr_dialog.dart';

// Type Labels dan Colors seperti di frontend website
const Map<String, String> TYPE_LABELS = {
  'reguler': 'Reguler (Lantai 1)',
  'lantai2': 'Lantai 2',
  'takeaway': 'Takeaway',
  'vvip': 'VVIP',
};

const Map<String, Color> TYPE_COLORS = {
  'reguler': Color(0xFF6366F1),
  'lantai2': Color(0xFFF59E0B),
  'takeaway': Color(0xFF0EA5E9),
  'vvip': Color(0xFFA855F7),
};

const List<String> TYPE_ORDER = ['reguler', 'lantai2', 'takeaway', 'vvip'];

class TablesPage extends StatelessWidget {
  const TablesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final dioClient = DioClient();
    return BlocProvider(
      create: (context) =>
          QrCodeBloc(QrCodeRepository(dioClient.dio))..add(const LoadQrCodes()),
      child: const TablesView(),
    );
  }
}

class TablesView extends StatefulWidget {
  const TablesView({super.key});

  @override
  State<TablesView> createState() => _TablesViewState();
}

class _TablesViewState extends State<TablesView> {
  late OrderRepository _orderRepository;
  final Map<String, bool> _tableHasActiveOrder =
      {}; // Cache untuk tracking table dengan order active

  @override
  void initState() {
    super.initState();
    _orderRepository = OrderRepository(DioClient());
    _loadTableOrderStatus();
  }

  /// Load status order untuk semua meja (pending/processing)
  Future<void> _loadTableOrderStatus() async {
    try {
      final orderResponse = await _orderRepository.getOrders();
      final activeStatuses = ['pending', 'processing'];

      // Cache tables yang punya active orders
      _tableHasActiveOrder.clear();
      for (var order in orderResponse.data) {
        final tableNumber = order.tableNumber;
        final status = order.status.toLowerCase();

        if (tableNumber.isNotEmpty && activeStatuses.contains(status)) {
          _tableHasActiveOrder[tableNumber] = true;
          debugPrint('📊 Table $tableNumber has $status order');
        }
      }

      if (mounted) {
        setState(() {}); // Refresh UI dengan data baru
      }

      debugPrint(
        '📊 Loaded active orders for ${_tableHasActiveOrder.length} tables',
      );
    } catch (e) {
      debugPrint('❌ Error loading table order status: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<QrCodeBloc, QrCodeState>(
      listener: (context, state) {
        if (state is QrCodeDeleted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Meja ${state.tableNumber} berhasil dihapus'),
              backgroundColor: Colors.green,
            ),
          );
        }
        // Refresh table order status ketika state berubah
        _loadTableOrderStatus();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Manajemen Meja'),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
        ),
        drawer: const AppDrawer(),
        backgroundColor: const Color(0xFFF9FAFB),
        floatingActionButton: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            // Generate Button
            FloatingActionButton(
              heroTag: 'generate',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (dialogContext) => BlocProvider.value(
                    value: context.read<QrCodeBloc>(),
                    child: CreateQrDialog(
                      existingQrCodes:
                          context.read<QrCodeBloc>().state is QrCodeLoaded
                          ? (context.read<QrCodeBloc>().state as QrCodeLoaded)
                                .qrcodes
                          : [],
                    ),
                  ),
                );
              },
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: Colors.white,
              elevation: 2,
              child: const Icon(Icons.bolt),
              tooltip: 'Generate Meja',
            ),
            const SizedBox(height: 12),
            // Tambah Button
            FloatingActionButton(
              heroTag: 'tambah',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (dialogContext) => BlocProvider.value(
                    value: context.read<QrCodeBloc>(),
                    child: CreateQrDialog(
                      existingQrCodes:
                          context.read<QrCodeBloc>().state is QrCodeLoaded
                          ? (context.read<QrCodeBloc>().state as QrCodeLoaded)
                                .qrcodes
                          : [],
                    ),
                  ),
                );
              },
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              elevation: 2,
              child: const Icon(Icons.add),
              tooltip: 'Tambah Meja',
            ),
          ],
        ),
        body: Column(
          children: [
            // Tables Grid
            Expanded(
              child: BlocBuilder<QrCodeBloc, QrCodeState>(
                builder: (context, state) {
                  if (state is QrCodeLoading) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (state is QrCodeError) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 48,
                            color: Colors.red[300],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Gagal memuat data meja',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                          const SizedBox(height: 8),
                          ElevatedButton(
                            onPressed: () {
                              context.read<QrCodeBloc>().add(
                                const LoadQrCodes(),
                              );
                            },
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    );
                  }

                  if (state is QrCodeLoaded) {
                    // Group tables by type (reguler, lantai2, takeaway, vvip)
                    final Map<String, List<dynamic>> groupedByType = {};

                    for (var qrCode in state.qrcodes) {
                      final tableNumber = qrCode.tableNumber;
                      String type = 'reguler'; // default

                      // Tentukan type berdasarkan prefix atau serviceType
                      if (tableNumber.startsWith('TA') ||
                          qrCode.serviceType == 'take_away') {
                        type = 'takeaway';
                      } else if (tableNumber.startsWith('B')) {
                        type = 'lantai2';
                      } else if (tableNumber.startsWith('V')) {
                        type = 'vvip';
                      }
                      // A atau nomor biasa = reguler

                      if (!groupedByType.containsKey(type)) {
                        groupedByType[type] = [];
                      }
                      groupedByType[type]!.add(qrCode);
                    }

                    // Empty state
                    if (groupedByType.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.table_bar,
                              size: 48,
                              color: Color(0xFFD1D5DB),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Belum ada meja',
                              style: TextStyle(
                                fontSize: 16,
                                color: Color(0xFF525252),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Klik "Generate" atau "Tambah" untuk membuat meja',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.all(16.0),
                      itemCount: TYPE_ORDER.length,
                      itemBuilder: (context, index) {
                        final type = TYPE_ORDER[index];
                        final tables = groupedByType[type];

                        if (tables == null || tables.isEmpty) {
                          return const SizedBox.shrink();
                        }

                        return _buildTypeSection(context, type, tables);
                      },
                    );
                  }

                  return const SizedBox();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Build section untuk setiap type (reguler, lantai2, takeaway, vvip)
  Widget _buildTypeSection(
    BuildContext context,
    String type,
    List<dynamic> tables,
  ) {
    // Responsive column count based on screen width
    final screenWidth = MediaQuery.of(context).size.width;
    int crossAxisCount;

    if (screenWidth > 1200) {
      crossAxisCount = 8; // Desktop large
    } else if (screenWidth > 900) {
      crossAxisCount = 6; // Desktop/Tablet landscape
    } else if (screenWidth > 600) {
      crossAxisCount = 4; // Tablet portrait
    } else {
      crossAxisCount = 3; // Mobile
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Row(
            children: [
              Text(
                TYPE_LABELS[type] ?? type,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: TYPE_COLORS[type] ?? Colors.black,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '${tables.length} meja',
                style: const TextStyle(fontSize: 12, color: Color(0xFF737373)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Tables Grid
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1,
            ),
            itemCount: tables.length,
            itemBuilder: (context, index) {
              final qrCode = tables[index];
              return _buildTableCard(context, qrCode, type);
            },
          ),
        ],
      ),
    );
  }

  // Build card untuk setiap meja - mirip frontend website
  Widget _buildTableCard(BuildContext context, dynamic qrCode, String type) {
    final isActive = qrCode.isActive ?? true;
    final screenWidth = MediaQuery.of(context).size.width;

    // Responsive font sizes
    double fontSize = screenWidth > 600 ? 16 : 14;
    double badgeFontSize = screenWidth > 600 ? 8 : 7;
    double iconSize = screenWidth > 600 ? 14 : 12;
    double buttonHeight = screenWidth > 600 ? 28 : 24;

    // Check if table has active order (pending/processing)
    final hasActiveOrder = _tableHasActiveOrder[qrCode.tableNumber] ?? false;

    // Warna card - Merah jika ada order active, Indigo jika kosong
    final Color cardColor = hasActiveOrder
        ? const Color(0xFFEF4444) // Merah untuk table yang sedang diisi
        : const Color(0xFF6366F1); // Indigo untuk table kosong
    final Color borderColor = cardColor;

    return InkWell(
      onTap: () {
        showDialog(
          context: context,
          builder: (context) => TableQrDialog(qrCode: qrCode),
        );
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          color: cardColor,
          border: Border.all(color: borderColor, width: 1.5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            // Content Area - Nomor Meja & Badge
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      qrCode.tableNumber,
                      style: TextStyle(
                        fontSize: fontSize,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    // Badge Status
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: isActive
                            ? const Color(0xFF10B981).withOpacity(0.15)
                            : const Color(0xFFEF4444).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isActive ? 'Aktif' : 'Off',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Action Buttons - Full Width
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: borderColor, width: 1.5)),
              ),
              child: Row(
                children: [
                  // QR Button
                  Expanded(
                    child: _buildIconButton(
                      icon: Icons.qr_code,
                      iconSize: iconSize,
                      buttonHeight: buttonHeight,
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (context) => TableQrDialog(qrCode: qrCode),
                        );
                      },
                      tooltip: 'Lihat QR',
                      isFirst: true,
                    ),
                  ),
                  Container(width: 1, height: buttonHeight, color: borderColor),
                  // Edit Button
                  Expanded(
                    child: _buildIconButton(
                      icon: Icons.edit,
                      iconSize: iconSize,
                      buttonHeight: buttonHeight,
                      onPressed: () {
                        // TODO: Implement edit dialog
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Fitur edit akan segera hadir'),
                          ),
                        );
                      },
                      tooltip: 'Edit',
                    ),
                  ),
                  Container(width: 1, height: buttonHeight, color: borderColor),
                  // Delete Button
                  Expanded(
                    child: _buildIconButton(
                      icon: Icons.delete,
                      iconSize: iconSize,
                      buttonHeight: buttonHeight,
                      onPressed: () {
                        _showDeleteConfirmation(context, qrCode);
                      },
                      tooltip: 'Hapus',
                      isLast: true,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Helper untuk icon button
  Widget _buildIconButton({
    required IconData icon,
    required double iconSize,
    required double buttonHeight,
    required VoidCallback onPressed,
    required String tooltip,
    bool isFirst = false,
    bool isLast = false,
  }) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.only(
        bottomLeft: isFirst ? const Radius.circular(10) : Radius.zero,
        bottomRight: isLast ? const Radius.circular(10) : Radius.zero,
      ),
      child: Container(
        height: buttonHeight,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            bottomLeft: isFirst ? const Radius.circular(10) : Radius.zero,
            bottomRight: isLast ? const Radius.circular(10) : Radius.zero,
          ),
        ),
        child: Center(
          child: Icon(icon, size: iconSize, color: Colors.black),
        ),
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context, dynamic qrCode) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Meja'),
        content: Text(
          'Apakah Anda yakin ingin menghapus meja ${qrCode.tableNumber}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              context.read<QrCodeBloc>().add(
                DeleteQrCode(id: qrCode.id, tableNumber: qrCode.tableNumber),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }
}
