import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/dio_client.dart';
import '../../../data/repositories/tax_repository.dart';
import '../../../data/models/tax/tax_model.dart';
import '../../bloc/tax/tax_bloc.dart';
import '../../bloc/tax/tax_event.dart';
import '../../bloc/tax/tax_state.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/tax_dialog.dart';

class TaxesPage extends StatelessWidget {
  const TaxesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final dioClient = DioClient();
    return BlocProvider(
      create: (context) => TaxBloc(TaxRepository(dioClient))
        ..add(const LoadTaxRules()),
      child: const TaxesView(),
    );
  }
}

class TaxesView extends StatefulWidget {
  const TaxesView({super.key});

  @override
  State<TaxesView> createState() => _TaxesViewState();
}

class _TaxesViewState extends State<TaxesView> {
  @override
  Widget build(BuildContext context) {
    return BlocListener<TaxBloc, TaxState>(
      listener: (context, state) {
        if (state is TaxCreated) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pajak berhasil ditambahkan'),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state is TaxUpdated) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pajak berhasil diperbarui'),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state is TaxDeleted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Pajak ${state.taxName} berhasil dihapus'),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state is TaxError) {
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
          title: const Text('Aturan Pajak'),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
        ),
        drawer: const AppDrawer(),
        backgroundColor: const Color(0xFFF9FAFB),
        floatingActionButton: FloatingActionButton(
          heroTag: 'tambah_pajak',
          onPressed: () {
            showDialog(
              context: context,
              builder: (dialogContext) => BlocProvider.value(
                value: context.read<TaxBloc>(),
                child: const TaxDialog(),
              ),
            );
          },
          backgroundColor: const Color(0xFFEF4444),
          foregroundColor: Colors.white,
          elevation: 2,
          child: const Icon(Icons.add),
          tooltip: 'Tambah Pajak',
        ),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Tax Rules Grid
              Expanded(
                child: BlocBuilder<TaxBloc, TaxState>(
                  builder: (context, state) {
                    if (state is TaxLoading) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (state is TaxError) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error_outline,
                                size: 48, color: Colors.red[300]),
                            const SizedBox(height: 16),
                            Text(
                              'Gagal memuat data pajak',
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
                                    .read<TaxBloc>()
                                    .add(const LoadTaxRules());
                              },
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      );
                    }

                    if (state is TaxLoaded) {
                      // Empty state
                      if (state.taxRules.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                '💰',
                                style: TextStyle(fontSize: 48),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Belum ada aturan pajak',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.grey[600],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Klik "Tambah Pajak" untuk membuat',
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

                      // Responsive grid - sama seperti vouchers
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
                          childAspectRatio: 0.85,
                        ),
                        itemCount: state.taxRules.length,
                        itemBuilder: (context, index) {
                          return _buildTaxCard(context, state.taxRules[index]);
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

  Widget _buildTaxCard(BuildContext context, TaxRule taxRule) {
    final isActive = taxRule.isActiveStatus;
    final screenWidth = MediaQuery.of(context).size.width;
    
    // Responsive font sizes - better mobile experience
    double fontSize = screenWidth > 900 ? 10 : (screenWidth > 600 ? 9 : 11);
    double titleFontSize = screenWidth > 900 ? 12 : (screenWidth > 600 ? 11 : 13);
    double rateFontSize = screenWidth > 900 ? 22 : (screenWidth > 600 ? 20 : 26);
    double badgeFontSize = screenWidth > 900 ? 8 : (screenWidth > 600 ? 7 : 9);
    double iconSize = screenWidth > 900 ? 12 : (screenWidth > 600 ? 11 : 14);
    double buttonFontSize = screenWidth > 900 ? 11 : (screenWidth > 600 ? 10 : 12);
    
    // Padding responsif
    double cardPadding = screenWidth > 900 ? 6 : (screenWidth > 600 ? 6 : 10);
    double sectionPadding = screenWidth > 900 ? 4 : (screenWidth > 600 ? 4 : 6);
    double rowSpacing = screenWidth > 900 ? 1 : (screenWidth > 600 ? 1 : 2);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 1,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header: Code & Status
          Padding(
            padding: EdgeInsets.all(cardPadding),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Tax Code Badge
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth > 600 ? 4 : 6,
                    vertical: screenWidth > 600 ? 1 : 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    taxRule.code,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: badgeFontSize,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Courier New',
                    ),
                  ),
                ),
                // Status Badge
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth > 600 ? 4 : 6,
                    vertical: screenWidth > 600 ? 1 : 2,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? const Color(0xFFD9F7BE)
                        : Colors.grey[300],
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isActive ? 'Aktif' : 'Off',
                    style: TextStyle(
                      fontSize: badgeFontSize,
                      fontWeight: FontWeight.w600,
                      color: isActive
                          ? const Color(0xFF22C55E)
                          : Colors.grey[700],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Tax Name
          Padding(
            padding: EdgeInsets.symmetric(horizontal: cardPadding),
            child: Text(
              taxRule.name,
              style: TextStyle(
                fontSize: titleFontSize,
                fontWeight: FontWeight.w600,
                color: Colors.black,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),

          SizedBox(height: rowSpacing),

          // Rate - Large Display
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: cardPadding,
              vertical: screenWidth > 600 ? 2 : 4,
            ),
            child: Center(
              child: Text(
                '${taxRule.rate.toStringAsFixed(taxRule.rate.truncateToDouble() == taxRule.rate ? 0 : 2)}%',
                style: TextStyle(
                  fontSize: rateFontSize,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF22C55E),
                ),
              ),
            ),
          ),

          // Applies To Section
          Container(
            margin: EdgeInsets.symmetric(horizontal: cardPadding),
            padding: EdgeInsets.all(sectionPadding),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F5F5),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Column(
              children: [
                _buildApplyRow('Dine In', taxRule.isDineInApplied, fontSize),
                SizedBox(height: rowSpacing),
                _buildApplyRow('Take Away', taxRule.isTakeAwayApplied, fontSize),
                SizedBox(height: rowSpacing),
                _buildApplyRow('Delivery', taxRule.isDeliveryApplied, fontSize),
                if (taxRule.code == 'PB1') ...[
                  SizedBox(height: rowSpacing),
                  _buildApplyRow('Include SC', taxRule.isScIncludedInBase, fontSize),
                ],
              ],
            ),
          ),

          SizedBox(height: rowSpacing),

          // Action Buttons
          Container(
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Colors.black, width: 2),
              ),
            ),
            child: Row(
              children: [
                // Edit Button
                Expanded(
                  child: _buildActionButton(
                    icon: Icons.edit,
                    label: 'Edit',
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (dialogContext) => BlocProvider.value(
                          value: context.read<TaxBloc>(),
                          child: TaxDialog(taxRule: taxRule),
                        ),
                      );
                    },
                    isFirst: true,
                    fontSize: buttonFontSize,
                    iconSize: iconSize,
                    screenWidth: screenWidth,
                  ),
                ),
                Container(width: 2, color: Colors.black),
                // Delete Button
                Expanded(
                  child: _buildActionButton(
                    icon: Icons.delete,
                    label: 'Hapus',
                    onPressed: () {
                      _showDeleteConfirmation(context, taxRule);
                    },
                    isLast: true,
                    fontSize: buttonFontSize,
                    iconSize: iconSize,
                    screenWidth: screenWidth,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildApplyRow(String label, bool applied, double fontSize) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: fontSize,
            color: const Color(0xFF525252),
          ),
        ),
        Text(
          applied ? '✓ Ya' : '✗ Tidak',
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
            color: applied ? const Color(0xFF22C55E) : const Color(0xFF737373),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    bool isFirst = false,
    bool isLast = false,
    required double fontSize,
    required double iconSize,
    required double screenWidth,
  }) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.only(
        bottomLeft: isFirst ? const Radius.circular(18) : Radius.zero,
        bottomRight: isLast ? const Radius.circular(18) : Radius.zero,
      ),
      child: Container(
        padding: EdgeInsets.symmetric(
          vertical: screenWidth > 600 ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            bottomLeft: isFirst ? const Radius.circular(18) : Radius.zero,
            bottomRight: isLast ? const Radius.circular(18) : Radius.zero,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: iconSize, color: Colors.black),
            SizedBox(width: screenWidth > 600 ? 2 : 4),
            Text(
              label,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w500,
                color: Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirmation(BuildContext context, TaxRule taxRule) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text('Hapus Pajak'),
        content: RichText(
          text: TextSpan(
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF525252),
              height: 1.6,
            ),
            children: [
              const TextSpan(text: 'Yakin ingin menghapus pajak '),
              TextSpan(
                text: taxRule.name,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const TextSpan(text: '?\n\n'),
              const TextSpan(
                text: '⚠️ Pajak yang sudah digunakan di order tidak bisa dihapus. Set ke non-aktif saja.',
                style: TextStyle(
                  color: Color(0xFFEF4444),
                  fontSize: 13,
                ),
              ),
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
              context.read<TaxBloc>().add(
                    DeleteTaxRule(
                      id: taxRule.id,
                      taxName: taxRule.name,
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
