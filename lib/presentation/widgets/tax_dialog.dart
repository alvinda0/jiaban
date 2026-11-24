import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/models/tax/tax_model.dart';
import '../bloc/tax/tax_bloc.dart';
import '../bloc/tax/tax_event.dart';

class TaxDialog extends StatefulWidget {
  final TaxRule? taxRule; // null = create, not null = edit

  const TaxDialog({super.key, this.taxRule});

  @override
  State<TaxDialog> createState() => _TaxDialogState();
}

class _TaxDialogState extends State<TaxDialog> {
  final _formKey = GlobalKey<FormState>();

  // Form controllers
  late TextEditingController _nameController;
  late TextEditingController _rateController;

  // Form values
  String _code = 'PB1'; // 'PB1' or 'SC'
  int _applyDineIn = 1;
  int _applyTakeAway = 1;
  int _applyDelivery = 1;
  int _includeScInBase = 0;
  int _isActive = 1;

  @override
  void initState() {
    super.initState();

    // Initialize controllers
    _nameController = TextEditingController(text: widget.taxRule?.name ?? '');
    _rateController = TextEditingController(
      text: widget.taxRule?.rate.toString() ?? '',
    );

    // Initialize form values from existing tax rule
    if (widget.taxRule != null) {
      _code = widget.taxRule!.code;
      _applyDineIn = widget.taxRule!.applyDineIn;
      _applyTakeAway = widget.taxRule!.applyTakeAway;
      _applyDelivery = widget.taxRule!.applyDelivery;
      _includeScInBase = widget.taxRule!.includeScInBase;
      _isActive = widget.taxRule!.isActive;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.taxRule != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 700),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFF374151), width: 1),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEdit ? '✏️ Edit Pajak' : '💰 Tambah Pajak Baru',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.grey[200],
                    ),
                  ),
                ],
              ),
            ),

            // Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Code Selection (only for create)
                      if (!isEdit) ...[
                        _buildLabel('Kode Pajak *'),
                        Row(
                          children: [
                            Expanded(
                              child: _buildCodeOption(
                                'PB1',
                                'PB1',
                                _code == 'PB1',
                                (value) {
                                  setState(() => _code = 'PB1');
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildCodeOption(
                                'SC',
                                'SC',
                                _code == 'SC',
                                (value) {
                                  setState(() {
                                    _code = 'SC';
                                    // SC tidak bisa include SC in base
                                    _includeScInBase = 0;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ] else ...[
                        _buildLabel('Kode Pajak'),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF374151)),
                          ),
                          child: Text(
                            _code,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'Courier New',
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Name
                      _buildLabel('Nama Pajak *'),
                      TextFormField(
                        controller: _nameController,
                        decoration:
                            _buildInputDecoration('Contoh: PB1, Service Charge'),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Nama pajak wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Rate
                      _buildLabel('Rate (%) *'),
                      TextFormField(
                        controller: _rateController,
                        decoration: _buildInputDecoration('Contoh: 10'),
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Rate wajib diisi';
                          }
                          final rate = double.tryParse(value);
                          if (rate == null) {
                            return 'Rate harus berupa angka';
                          }
                          if (rate < 0 || rate > 100) {
                            return 'Rate harus antara 0-100';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // Apply To Section
                      _buildLabel('Berlaku Untuk:'),
                      const SizedBox(height: 8),
                      _buildCheckbox(
                        'Dine In',
                        _applyDineIn == 1,
                        (value) {
                          setState(() => _applyDineIn = value ? 1 : 0);
                        },
                      ),
                      _buildCheckbox(
                        'Take Away',
                        _applyTakeAway == 1,
                        (value) {
                          setState(() => _applyTakeAway = value ? 1 : 0);
                        },
                      ),
                      _buildCheckbox(
                        'Delivery',
                        _applyDelivery == 1,
                        (value) {
                          setState(() => _applyDelivery = value ? 1 : 0);
                        },
                      ),

                      // Include SC in Base (only for PB1)
                      if (_code == 'PB1') ...[
                        const SizedBox(height: 12),
                        _buildCheckbox(
                          'Include SC in base (PB1 dihitung dari subtotal + SC)',
                          _includeScInBase == 1,
                          (value) {
                            setState(() => _includeScInBase = value ? 1 : 0);
                          },
                        ),
                      ],

                      // Status Toggle (only for edit)
                      if (isEdit) ...[
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            border: Border.all(color: const Color(0xFF374151)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Status Pajak',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF404040),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _isActive == 1
                                        ? 'Pajak aktif dan akan diterapkan'
                                        : 'Pajak tidak aktif',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF737373),
                                    ),
                                  ),
                                ],
                              ),
                              Switch(
                                value: _isActive == 1,
                                onChanged: (value) {
                                  setState(() => _isActive = value ? 1 : 0);
                                },
                                activeColor: const Color(0xFFEF4444),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // Footer
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: Color(0xFF374151), width: 1),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                    ),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _handleSubmit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      isEdit ? '✓ Simpan Perubahan' : '✓ Tambah Pajak',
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

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: Color(0xFF404040),
        ),
      ),
    );
  }

  InputDecoration _buildInputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF737373)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF374151)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFF374151)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xFFEF4444), width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.red, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }

  Widget _buildCodeOption(
    String label,
    String value,
    bool selected,
    Function(String?) onChanged,
  ) {
    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEF4444) : Colors.white,
          border: Border.all(
            color: selected ? const Color(0xFFEF4444) : const Color(0xFF374151),
            width: 2,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : Colors.black,
              fontFamily: 'Courier New',
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCheckbox(String label, bool value, Function(bool) onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(4),
        child: Row(
          children: [
            Checkbox(
              value: value,
              onChanged: (val) => onChanged(val ?? false),
              activeColor: const Color(0xFFEF4444),
            ),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF525252),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleSubmit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final rate = double.parse(_rateController.text);

    if (widget.taxRule == null) {
      // Create
      context.read<TaxBloc>().add(
            CreateTaxRule(
              code: _code,
              name: _nameController.text.trim(),
              rate: rate,
              applyDineIn: _applyDineIn,
              applyTakeAway: _applyTakeAway,
              applyDelivery: _applyDelivery,
              includeScInBase: _includeScInBase,
              isActive: _isActive,
            ),
          );
    } else {
      // Update
      context.read<TaxBloc>().add(
            UpdateTaxRule(
              id: widget.taxRule!.id,
              name: _nameController.text.trim(),
              rate: rate,
              applyDineIn: _applyDineIn,
              applyTakeAway: _applyTakeAway,
              applyDelivery: _applyDelivery,
              includeScInBase: _includeScInBase,
              isActive: _isActive,
            ),
          );
    }

    Navigator.pop(context);
  }
}
