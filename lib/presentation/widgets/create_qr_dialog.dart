import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/qr_code/qr_code_bloc.dart';
import '../bloc/qr_code/qr_code_event.dart';
import '../bloc/qr_code/qr_code_state.dart';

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

class CreateQrDialog extends StatefulWidget {
  final List<dynamic> existingQrCodes;

  const CreateQrDialog({
    super.key,
    required this.existingQrCodes,
  });

  @override
  State<CreateQrDialog> createState() => _CreateQrDialogState();
}

class _CreateQrDialogState extends State<CreateQrDialog> {
  final _formKey = GlobalKey<FormState>();
  final _tableCountController = TextEditingController(text: '5');
  final _startNumberController = TextEditingController(text: '1');
  final _prefixController = TextEditingController(text: 'A');
  final _menuUrlController = TextEditingController(text: 'https://smkmuhse.sch.id');
  
  String _selectedType = 'reguler';

  @override
  void dispose() {
    _tableCountController.dispose();
    _startNumberController.dispose();
    _prefixController.dispose();
    _menuUrlController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final count = int.parse(_tableCountController.text);
      final startNum = int.parse(_startNumberController.text);
      final prefix = _prefixController.text.toUpperCase();
      
      context.read<QrCodeBloc>().add(
            CreateQrCodesBulk(
              tableCount: count,
              startNumber: startNum,
              prefix: prefix,
              serviceType: _selectedType == 'takeaway' ? 'take_away' : 'dine_in',
              type: 'menu',
              menuUrl: _menuUrlController.text,
              expiresAt: null,
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<QrCodeBloc, QrCodeState>(
      listener: (context, state) {
        if (state is QrCodeCreated) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Berhasil membuat ${state.newQrCodes.length} meja'),
              backgroundColor: Colors.green,
            ),
          );
        } else if (state is QrCodeError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: ${state.message}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      child: Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 700),
          child: BlocBuilder<QrCodeBloc, QrCodeState>(
            builder: (context, state) {
              final isLoading = state is QrCodeCreating;

              return Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.bolt, color: Color(0xFFEF4444)),
                                SizedBox(width: 8),
                                Text(
                                  'Generate Meja Otomatis',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF1F1F1F),
                                  ),
                                ),
                              ],
                            ),
                            IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: isLoading
                                  ? null
                                  : () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // Prefix, Nomor Awal, Jumlah Meja dalam 3 kolom
                        Row(
                          children: [
                            // Prefix
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Prefix',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF737373),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _prefixController,
                                    decoration: InputDecoration(
                                      hintText: 'A, B, TA, V',
                                      hintStyle: const TextStyle(color: Color(0xFF525252)),
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: const BorderSide(color: Colors.black),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 10),
                                    ),
                                    enabled: !isLoading,
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Wajib diisi';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Huruf depan nomor meja',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF525252),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Nomor Awal
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Nomor Awal',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF737373),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _startNumberController,
                                    decoration: InputDecoration(
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: const BorderSide(color: Colors.black),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 10),
                                    ),
                                    keyboardType: TextInputType.number,
                                    enabled: !isLoading,
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Wajib';
                                      }
                                      final number = int.tryParse(value);
                                      if (number == null || number < 1) {
                                        return 'Min 1';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Jumlah Meja
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Jumlah Meja',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF737373),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _tableCountController,
                                    decoration: InputDecoration(
                                      filled: true,
                                      fillColor: Colors.white,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(8),
                                        borderSide: const BorderSide(color: Colors.black),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 10),
                                    ),
                                    keyboardType: TextInputType.number,
                                    enabled: !isLoading,
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Wajib';
                                      }
                                      final number = int.tryParse(value);
                                      if (number == null || number < 1) {
                                        return 'Min 1';
                                      }
                                      if (number > 100) {
                                        return 'Max 100';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Tipe
                        const Text(
                          'Tipe',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF737373),
                          ),
                        ),
                        const SizedBox(height: 8),
                        GridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          childAspectRatio: 3.5,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          children: TYPE_LABELS.entries.map((entry) {
                            final isSelected = _selectedType == entry.key;
                            return InkWell(
                              onTap: isLoading
                                  ? null
                                  : () {
                                      setState(() {
                                        _selectedType = entry.key;
                                      });
                                    },
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? TYPE_COLORS[entry.key]!.withOpacity(0.1)
                                      : Colors.white,
                                  border: Border.all(
                                    color: isSelected
                                        ? TYPE_COLORS[entry.key]!
                                        : Colors.black,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Center(
                                  child: Text(
                                    entry.value,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? TYPE_COLORS[entry.key]
                                          : const Color(0xFF737373),
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),

                        // Base URL QR
                        const Text(
                          'Base URL QR',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF737373),
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          '(opsional)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF737373),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _menuUrlController,
                          decoration: InputDecoration(
                            hintText: 'https://smkmuhse.sch.id',
                            hintStyle: const TextStyle(color: Color(0xFF525252)),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: Colors.black),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                          ),
                          keyboardType: TextInputType.url,
                          enabled: !isLoading,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Parameter ?table=A1&store_id=xxx akan ditambahkan otomatis ke URL ini.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF525252),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Preview Box
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: Colors.black),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Preview',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF737373),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: _buildPreviewChips(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Buttons
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: isLoading
                                    ? null
                                    : () => Navigator.of(context).pop(),
                                style: OutlinedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  side: const BorderSide(
                                      color: Color(0xFFE5E5E5)),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: const Text(
                                  'Batal',
                                  style: TextStyle(color: Color(0xFF737373)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: isLoading ? null : _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFEF4444),
                                  foregroundColor: Colors.white,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  elevation: 0,
                                ),
                                child: isLoading
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                  Colors.white),
                                        ),
                                      )
                                    : Text('Buat ${_getPreviewCount()} Meja'),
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
        ),
      ),
    );
  }

  int _getPreviewCount() {
    final count = int.tryParse(_tableCountController.text) ?? 0;
    return count > 100 ? 100 : count;
  }

  List<Widget> _buildPreviewChips() {
    final count = _getPreviewCount();
    final startNum = int.tryParse(_startNumberController.text) ?? 1;
    final prefix = _prefixController.text.toUpperCase();
    
    if (count < 1 || count > 100) {
      return [
        const Text(
          'Masukkan jumlah meja (1-100)',
          style: TextStyle(
            fontSize: 11,
            color: Color(0xFF737373),
          ),
        ),
      ];
    }
    
    final chips = <Widget>[];
    for (int i = 0; i < count && i < 10; i++) {
      final num = startNum + i;
      chips.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            border: Border.all(
              color: TYPE_COLORS[_selectedType]!,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            '$prefix$num',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: TYPE_COLORS[_selectedType],
            ),
          ),
        ),
      );
    }
    
    if (count > 10) {
      chips.add(
        Text(
          '... +${count - 10} lagi',
          style: const TextStyle(
            fontSize: 11,
            color: Color(0xFF737373),
          ),
        ),
      );
    }
    
    return chips;
  }
}
