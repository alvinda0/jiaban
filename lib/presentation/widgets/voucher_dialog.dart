import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/models/voucher/voucher_model.dart';
import '../../data/models/product/product_response.dart';
import '../../data/repositories/product_repository.dart';
import '../bloc/voucher/voucher_bloc.dart';
import '../bloc/voucher/voucher_event.dart';
import '../../core/network/dio_client.dart';

class VoucherDialog extends StatefulWidget {
  final VoucherModel? voucher; // null = create, not null = edit

  const VoucherDialog({super.key, this.voucher});

  @override
  State<VoucherDialog> createState() => _VoucherDialogState();
}

class _VoucherDialogState extends State<VoucherDialog> {
  final _formKey = GlobalKey<FormState>();
  
  // Form controllers
  late TextEditingController _codeController;
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late TextEditingController _discountValueController;
  late TextEditingController _bundleQtyController;
  late TextEditingController _bundlePriceController;
  late TextEditingController _minPurchaseController;
  late TextEditingController _maxDiscountController;
  late TextEditingController _usageLimitController;
  late TextEditingController _usagePerUserController;
  late TextEditingController _validFromController;
  late TextEditingController _validUntilController;

  // Form values
  String _type = 'discount'; // 'discount' or 'bundle'
  String _discountType = 'percentage'; // 'percentage' or 'fixed'
  String? _bundleProductId;
  int _isActive = 1;

  // Products for bundle
  List<Product> _products = [];
  bool _loadingProducts = false;

  @override
  void initState() {
    super.initState();
    
    // Initialize controllers
    _codeController = TextEditingController(text: widget.voucher?.code ?? '');
    _nameController = TextEditingController(text: widget.voucher?.name ?? '');
    _descriptionController = TextEditingController(text: widget.voucher?.description ?? '');
    _discountValueController = TextEditingController(
      text: widget.voucher?.discountValue?.toString() ?? '',
    );
    _bundleQtyController = TextEditingController(
      text: widget.voucher?.bundleQty?.toString() ?? '',
    );
    _bundlePriceController = TextEditingController(
      text: widget.voucher?.bundlePrice?.toString() ?? '',
    );
    _minPurchaseController = TextEditingController(
      text: widget.voucher?.minPurchase?.toString() ?? '0',
    );
    _maxDiscountController = TextEditingController(
      text: widget.voucher?.maxDiscount?.toString() ?? '',
    );
    _usageLimitController = TextEditingController(
      text: widget.voucher?.usageLimit?.toString() ?? '',
    );
    _usagePerUserController = TextEditingController(
      text: widget.voucher?.usagePerUser?.toString() ?? '',
    );

    // Initialize dates
    if (widget.voucher != null) {
      _type = widget.voucher!.type;
      _discountType = widget.voucher!.discountType ?? 'percentage';
      _bundleProductId = widget.voucher!.bundleProductId;
      _isActive = widget.voucher!.isActive;
      
      // Format dates for datetime-local input
      _validFromController = TextEditingController(
        text: _formatDateTimeForInput(widget.voucher!.validFrom),
      );
      _validUntilController = TextEditingController(
        text: _formatDateTimeForInput(widget.voucher!.validUntil),
      );
    } else {
      _validFromController = TextEditingController();
      _validUntilController = TextEditingController();
    }

    // Load products if editing bundle voucher or for bundle creation
    if (_type == 'bundle' || widget.voucher?.type == 'bundle') {
      _loadProducts();
    }
  }

  String _formatDateTimeForInput(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      // Format: yyyy-MM-ddTHH:mm
      return date.toIso8601String().substring(0, 16);
    } catch (e) {
      return '';
    }
  }

  Future<void> _loadProducts() async {
    setState(() => _loadingProducts = true);
    try {
      final dioClient = DioClient();
      final repository = ProductRepository(dioClient);
      final response = await repository.getProducts();
      setState(() {
        _products = response.data;
        _loadingProducts = false;
      });
    } catch (e) {
      setState(() => _loadingProducts = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memuat produk: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _discountValueController.dispose();
    _bundleQtyController.dispose();
    _bundlePriceController.dispose();
    _minPurchaseController.dispose();
    _maxDiscountController.dispose();
    _usageLimitController.dispose();
    _usagePerUserController.dispose();
    _validFromController.dispose();
    _validUntilController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.voucher != null;
    
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 700),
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
                    isEdit ? '✏️ Edit Voucher' : '✨ Tambah Voucher Baru',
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
                      // Code
                      _buildLabel('Kode Voucher *'),
                      TextFormField(
                        controller: _codeController,
                        decoration: _buildInputDecoration('Contoh: DISKON50'),
                        textCapitalization: TextCapitalization.characters,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Kode voucher wajib diisi';
                          }
                          return null;
                        },
                        onChanged: (value) {
                          _codeController.value = _codeController.value.copyWith(
                            text: value.toUpperCase(),
                            selection: TextSelection.collapsed(
                              offset: value.length,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      
                      // Name
                      _buildLabel('Nama Voucher *'),
                      TextFormField(
                        controller: _nameController,
                        decoration: _buildInputDecoration('Contoh: Diskon 50% Semua Menu'),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Nama voucher wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      
                      // Description
                      _buildLabel('Deskripsi'),
                      TextFormField(
                        controller: _descriptionController,
                        decoration: _buildInputDecoration('Deskripsi voucher'),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 16),
                      
                      // Type Selection
                      _buildLabel('Tipe Voucher *'),
                      Row(
                        children: [
                          Expanded(
                            child: _buildRadioOption(
                              '💰 Diskon',
                              'discount',
                              _type == 'discount',
                              (value) {
                                setState(() => _type = 'discount');
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _buildRadioOption(
                              '🎁 Bundling',
                              'bundle',
                              _type == 'bundle',
                              (value) {
                                setState(() {
                                  _type = 'bundle';
                                  if (_products.isEmpty) {
                                    _loadProducts();
                                  }
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      
                      // Conditional Fields - Discount
                      if (_type == 'discount') ...[
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildLabel('Tipe Diskon *'),
                                  DropdownButtonFormField<String>(
                                    value: _discountType,
                                    decoration: _buildInputDecoration(''),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'percentage',
                                        child: Text('Persentase (%)'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'fixed',
                                        child: Text('Nominal (Rp)'),
                                      ),
                                    ],
                                    onChanged: (value) {
                                      setState(() => _discountType = value!);
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildLabel('Nilai Diskon *'),
                                  TextFormField(
                                    controller: _discountValueController,
                                    decoration: _buildInputDecoration(
                                      _discountType == 'percentage' ? '0-100' : '10000',
                                    ),
                                    keyboardType: TextInputType.number,
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Wajib diisi';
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
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildLabel('Min. Pembelian'),
                                  TextFormField(
                                    controller: _minPurchaseController,
                                    decoration: _buildInputDecoration('0'),
                                    keyboardType: TextInputType.number,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildLabel('Max. Diskon'),
                                  TextFormField(
                                    controller: _maxDiscountController,
                                    decoration: _buildInputDecoration('Tanpa batas'),
                                    keyboardType: TextInputType.number,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                      
                      // Conditional Fields - Bundle
                      if (_type == 'bundle') ...[
                        _buildLabel('Produk Bundle *'),
                        _loadingProducts
                            ? const Center(child: CircularProgressIndicator())
                            : DropdownButtonFormField<String>(
                                value: _bundleProductId,
                                decoration: _buildInputDecoration('-- Pilih Produk --'),
                                items: _products.map<DropdownMenuItem<String>>((product) {
                                  return DropdownMenuItem<String>(
                                    value: product.id,
                                    child: Text(
                                      '${product.name} (Rp ${product.price.toStringAsFixed(0)})',
                                    ),
                                  );
                                }).toList(),
                                onChanged: (value) {
                                  setState(() => _bundleProductId = value);
                                },
                                validator: (value) {
                                  if (_type == 'bundle' && (value == null || value.isEmpty)) {
                                    return 'Produk bundle wajib dipilih';
                                  }
                                  return null;
                                },
                              ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildLabel('Jumlah Item *'),
                                  TextFormField(
                                    controller: _bundleQtyController,
                                    decoration: _buildInputDecoration('5'),
                                    keyboardType: TextInputType.number,
                                    validator: (value) {
                                      if (_type == 'bundle' && (value == null || value.isEmpty)) {
                                        return 'Wajib diisi';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _buildLabel('Harga Bundle *'),
                                  TextFormField(
                                    controller: _bundlePriceController,
                                    decoration: _buildInputDecoration('100000'),
                                    keyboardType: TextInputType.number,
                                    validator: (value) {
                                      if (_type == 'bundle' && (value == null || value.isEmpty)) {
                                        return 'Wajib diisi';
                                      }
                                      return null;
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      
                      // Validity Dates
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildLabel('Berlaku Dari *'),
                                TextFormField(
                                  controller: _validFromController,
                                  decoration: _buildInputDecoration(''),
                                  readOnly: true,
                                  onTap: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate: DateTime.now(),
                                      firstDate: DateTime.now(),
                                      lastDate: DateTime(2100),
                                    );
                                    if (date != null) {
                                      final time = await showTimePicker(
                                        context: context,
                                        initialTime: TimeOfDay.now(),
                                      );
                                      if (time != null) {
                                        final dateTime = DateTime(
                                          date.year,
                                          date.month,
                                          date.day,
                                          time.hour,
                                          time.minute,
                                        );
                                        _validFromController.text =
                                            dateTime.toIso8601String().substring(0, 16);
                                      }
                                    }
                                  },
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Wajib diisi';
                                    }
                                    return null;
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildLabel('Berlaku Sampai *'),
                                TextFormField(
                                  controller: _validUntilController,
                                  decoration: _buildInputDecoration(''),
                                  readOnly: true,
                                  onTap: () async {
                                    final date = await showDatePicker(
                                      context: context,
                                      initialDate: DateTime.now(),
                                      firstDate: DateTime.now(),
                                      lastDate: DateTime(2100),
                                    );
                                    if (date != null) {
                                      final time = await showTimePicker(
                                        context: context,
                                        initialTime: TimeOfDay.now(),
                                      );
                                      if (time != null) {
                                        final dateTime = DateTime(
                                          date.year,
                                          date.month,
                                          date.day,
                                          time.hour,
                                          time.minute,
                                        );
                                        _validUntilController.text =
                                            dateTime.toIso8601String().substring(0, 16);
                                      }
                                    }
                                  },
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Wajib diisi';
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
                      
                      // Usage Limits
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildLabel('Limit Penggunaan'),
                                TextFormField(
                                  controller: _usageLimitController,
                                  decoration: _buildInputDecoration('Unlimited'),
                                  keyboardType: TextInputType.number,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildLabel('Limit Per User'),
                                TextFormField(
                                  controller: _usagePerUserController,
                                  decoration: _buildInputDecoration('Unlimited'),
                                  keyboardType: TextInputType.number,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      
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
                                    'Status Voucher',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF404040),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _isActive == 1
                                        ? 'Voucher aktif dan dapat digunakan'
                                        : 'Voucher tidak aktif',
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
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _handleSubmit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      isEdit ? '✓ Simpan Perubahan' : '✓ Tambah Voucher',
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      filled: true,
      fillColor: Colors.white,
    );
  }

  Widget _buildRadioOption(String label, String value, bool selected, Function(String?) onChanged) {
    return InkWell(
      onTap: () => onChanged(value),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? const Color(0xFFEF4444) : const Color(0xFF374151),
            width: 2,
          ),
          borderRadius: BorderRadius.circular(8),
          color: selected ? const Color(0xFFFEF2F2) : Colors.white,
        ),
        child: Row(
          children: [
            Radio<String>(
              value: value,
              groupValue: _type,
              onChanged: onChanged,
              activeColor: const Color(0xFFEF4444),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                color: const Color(0xFF404040),
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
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

    final isEdit = widget.voucher != null;

    if (isEdit) {
      // Update voucher
      context.read<VoucherBloc>().add(
            UpdateVoucher(
              id: widget.voucher!.id,
              code: _codeController.text.trim(),
              name: _nameController.text.trim(),
              description: _descriptionController.text.trim().isEmpty
                  ? null
                  : _descriptionController.text.trim(),
              type: _type,
              discountType: _type == 'discount' ? _discountType : null,
              discountValue: _type == 'discount' && _discountValueController.text.isNotEmpty
                  ? double.tryParse(_discountValueController.text)
                  : null,
              bundleProductId: _type == 'bundle' ? _bundleProductId : null,
              bundleQty: _type == 'bundle' && _bundleQtyController.text.isNotEmpty
                  ? int.tryParse(_bundleQtyController.text)
                  : null,
              bundlePrice: _type == 'bundle' && _bundlePriceController.text.isNotEmpty
                  ? double.tryParse(_bundlePriceController.text)
                  : null,
              minPurchase: _minPurchaseController.text.isNotEmpty
                  ? double.tryParse(_minPurchaseController.text)
                  : 0,
              maxDiscount: _maxDiscountController.text.isNotEmpty
                  ? double.tryParse(_maxDiscountController.text)
                  : null,
              usageLimit: _usageLimitController.text.isNotEmpty
                  ? int.tryParse(_usageLimitController.text)
                  : null,
              usagePerUser: _usagePerUserController.text.isNotEmpty
                  ? int.tryParse(_usagePerUserController.text)
                  : null,
              validFrom: _validFromController.text,
              validUntil: _validUntilController.text,
              isActive: _isActive,
            ),
          );
    } else {
      // Create voucher
      context.read<VoucherBloc>().add(
            CreateVoucher(
              code: _codeController.text.trim(),
              name: _nameController.text.trim(),
              description: _descriptionController.text.trim().isEmpty
                  ? null
                  : _descriptionController.text.trim(),
              type: _type,
              discountType: _type == 'discount' ? _discountType : null,
              discountValue: _type == 'discount' && _discountValueController.text.isNotEmpty
                  ? double.tryParse(_discountValueController.text)
                  : null,
              bundleProductId: _type == 'bundle' ? _bundleProductId : null,
              bundleQty: _type == 'bundle' && _bundleQtyController.text.isNotEmpty
                  ? int.tryParse(_bundleQtyController.text)
                  : null,
              bundlePrice: _type == 'bundle' && _bundlePriceController.text.isNotEmpty
                  ? double.tryParse(_bundlePriceController.text)
                  : null,
              minPurchase: _minPurchaseController.text.isNotEmpty
                  ? double.tryParse(_minPurchaseController.text)
                  : 0,
              maxDiscount: _maxDiscountController.text.isNotEmpty
                  ? double.tryParse(_maxDiscountController.text)
                  : null,
              usageLimit: _usageLimitController.text.isNotEmpty
                  ? int.tryParse(_usageLimitController.text)
                  : null,
              usagePerUser: _usagePerUserController.text.isNotEmpty
                  ? int.tryParse(_usagePerUserController.text)
                  : null,
              validFrom: _validFromController.text,
              validUntil: _validUntilController.text,
              isActive: 1,
            ),
          );
    }

    Navigator.pop(context);
  }
}
