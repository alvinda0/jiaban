import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../../core/network/dio_client.dart';
import '../../../data/repositories/voucher_repository.dart';
import '../../../data/models/voucher/voucher_model.dart';
import '../../bloc/voucher/voucher_bloc.dart';
import '../../bloc/voucher/voucher_event.dart';
import '../../bloc/voucher/voucher_state.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/voucher_dialog.dart';

class VouchersPage extends StatelessWidget {
  const VouchersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final dioClient = DioClient();
    return BlocProvider(
      create: (context) => VoucherBloc(VoucherRepository(dioClient.dio))
        ..add(const LoadVouchers()),
      child: const VouchersView(),
    );
  }
}

class VouchersView extends StatefulWidget {
  const VouchersView({super.key});

  @override
  State<VouchersView> createState() => _VouchersViewState();
}

class _VouchersViewState extends State<VouchersView> {
  @override
  Widget build(BuildContext context) {
    return BlocListener<VoucherBloc, VoucherState>(
      listener: (context, state) {
        if (state is VoucherCreated) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Voucher berhasil ditambahkan'),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state is VoucherUpdated) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Voucher berhasil diperbarui'),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state is VoucherDeleted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Voucher ${state.voucherName} berhasil dihapus'),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state is VoucherError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Voucher'),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
        ),
        drawer: const AppDrawer(),
        backgroundColor: const Color(0xFFF9FAFB),
        floatingActionButton: FloatingActionButton(
          heroTag: 'tambah_voucher',
          onPressed: () {
            showDialog(
              context: context,
              builder: (dialogContext) => BlocProvider.value(
                value: context.read<VoucherBloc>(),
                child: const VoucherDialog(),
              ),
            );
          },
          backgroundColor: const Color(0xFFEF4444),
          foregroundColor: Colors.white,
          elevation: 2,
          child: const Icon(Icons.add),
          tooltip: 'Tambah Voucher',
        ),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Vouchers Grid
              Expanded(
                child: BlocBuilder<VoucherBloc, VoucherState>(
                  builder: (context, state) {
                    if (state is VoucherLoading) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (state is VoucherError) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error_outline,
                                size: 48, color: Colors.red[300]),
                            const SizedBox(height: 16),
                            Text(
                              'Gagal memuat data voucher',
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              state.message,
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey[500]),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () {
                                context
                                    .read<VoucherBloc>()
                                    .add(const LoadVouchers());
                              },
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      );
                    }

                    if (state is VoucherLoaded) {
                      // Empty state
                      if (state.vouchers.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                '🎟️',
                                style: TextStyle(fontSize: 48),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Belum ada voucher',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey[600],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Klik "Tambah Voucher" untuk membuat',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[500],
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        );
                      }

                      // Responsive grid - sama seperti tables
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

                      return GridView.builder(
                        padding: EdgeInsets.zero,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 0.85, // Slightly taller for voucher info
                        ),
                        itemCount: state.vouchers.length,
                        itemBuilder: (context, index) {
                          return _buildVoucherCard(
                              context, state.vouchers[index]);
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
      ),
    );
  }

  Widget _buildVoucherCard(BuildContext context, VoucherModel voucher) {
    final isActive = voucher.isActive == 1;
    final screenWidth = MediaQuery.of(context).size.width;
    
    // Responsive font sizes - sama seperti tables
    double fontSize = screenWidth > 600 ? 13 : 12;
    double badgeFontSize = screenWidth > 600 ? 8 : 7;
    double iconSize = screenWidth > 600 ? 14 : 12;
    double buttonHeight = screenWidth > 600 ? 28 : 24;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.black, width: 1),
      ),
      child: Column(
        children: [
          // Header: Code & Status Badge
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Voucher Code
                  Text(
                    voucher.code,
                    style: TextStyle(
                      fontSize: fontSize,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFEF4444),
                      fontFamily: 'Courier New',
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  // Voucher Name
                  Text(
                    voucher.name,
                    style: TextStyle(
                      fontSize: fontSize - 2,
                      fontWeight: FontWeight.w500,
                      color: Colors.black,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  // Type Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: voucher.type == 'discount'
                          ? const Color(0x1492400E)
                          : const Color(0x1460A5FA),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      _getVoucherTypeShort(voucher),
                      style: TextStyle(
                        color: voucher.type == 'discount'
                            ? const Color(0xFFAD6800)
                            : const Color(0xFF60A5FA),
                        fontSize: badgeFontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  // Status Badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: isActive
                          ? const Color(0xFF10B981).withOpacity(0.15)
                          : const Color(0xFFEF4444).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      isActive ? 'Aktif' : 'Off',
                      style: TextStyle(
                        fontSize: badgeFontSize,
                        fontWeight: FontWeight.w500,
                        color: isActive
                            ? const Color(0xFF34D399)
                            : const Color(0xFFF87171),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Action Buttons - Full Width
          Container(
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Colors.black, width: 1),
              ),
            ),
            child: Row(
              children: [
                // Edit Button
                Expanded(
                  child: _buildIconButton(
                    icon: Icons.edit,
                    iconSize: iconSize,
                    buttonHeight: buttonHeight,
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (dialogContext) => BlocProvider.value(
                          value: context.read<VoucherBloc>(),
                          child: VoucherDialog(voucher: voucher),
                        ),
                      );
                    },
                    tooltip: 'Edit',
                    isFirst: true,
                  ),
                ),
                Container(width: 1, height: buttonHeight, color: Colors.black),
                // Delete Button
                Expanded(
                  child: _buildIconButton(
                    icon: Icons.delete,
                    iconSize: iconSize,
                    buttonHeight: buttonHeight,
                    onPressed: () {
                      _showDeleteConfirmation(context, voucher);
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
    );
  }

  // Helper untuk icon button - sama seperti tables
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

  String _getVoucherTypeShort(VoucherModel voucher) {
    if (voucher.type == 'discount') {
      if (voucher.discountType == 'percentage') {
        return '${voucher.discountValue?.toStringAsFixed(0)}%';
      } else {
        return '${(voucher.discountValue ?? 0).toInt()}K';
      }
    } else {
      return '${voucher.bundleQty}x';
    }
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('d MMM y', 'id_ID').format(date);
    } catch (e) {
      return dateStr;
    }
  }

  void _showDeleteConfirmation(BuildContext context, VoucherModel voucher) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text('Hapus Voucher'),
        content: RichText(
          text: TextSpan(
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF525252),
              height: 1.6,
            ),
            children: [
              const TextSpan(text: 'Yakin ingin menghapus voucher '),
              TextSpan(
                text: voucher.name,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const TextSpan(text: ' (Kode: '),
              TextSpan(
                text: voucher.code,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const TextSpan(text: ')?'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              context.read<VoucherBloc>().add(
                    DeleteVoucher(
                      id: voucher.id,
                      voucherName: voucher.name,
                    ),
                  );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
            ),
            child: const Text('🗑️ Hapus'),
          ),
        ],
      ),
    );
  }
}
