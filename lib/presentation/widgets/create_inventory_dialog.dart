import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CreateInventoryDialog extends StatefulWidget {
  final Function(Map<String, dynamic>) onSubmit;

  const CreateInventoryDialog({
    super.key,
    required this.onSubmit,
  });

  @override
  State<CreateInventoryDialog> createState() => _CreateInventoryDialogState();
}

class _CreateInventoryDialogState extends State<CreateInventoryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _quantityController = TextEditingController();
  final _priceController = TextEditingController();
  final _minimumStockController = TextEditingController();
  final _vendorNameController = TextEditingController();
  
  String _unit = 'kg';
  String _paymentStatus = 'UNPAID';

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    _minimumStockController.dispose();
    _vendorNameController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final data = {
        'name': _nameController.text,
        'quantity': num.parse(_quantityController.text),
        'unit': _unit,
        'price': num.parse(_priceController.text),
        'minimum_stock': num.parse(_minimumStockController.text),
        'vendor_name': _vendorNameController.text,
        'vendor_payment_status': _paymentStatus,
      };
      
      widget.onSubmit(data);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        width: 500,
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Tambah Bahan',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                
                // Nama Bahan
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Bahan *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Nama bahan harus diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                
                // Quantity & Unit
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _quantityController,
                        decoration: const InputDecoration(
                          labelText: 'Jumlah *',
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                        ],
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Jumlah harus diisi';
                          }
                          if (num.tryParse(value) == null) {
                            return 'Jumlah tidak valid';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _unit,
                        decoration: const InputDecoration(
                          labelText: 'Satuan *',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'kg', child: Text('kg')),
                          DropdownMenuItem(value: 'gram', child: Text('gram')),
                          DropdownMenuItem(value: 'liter', child: Text('liter')),
                          DropdownMenuItem(value: 'ml', child: Text('ml')),
                          DropdownMenuItem(value: 'pcs', child: Text('pcs')),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _unit = value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                
                // Price
                TextFormField(
                  controller: _priceController,
                  decoration: const InputDecoration(
                    labelText: 'Harga per Satuan *',
                    border: OutlineInputBorder(),
                    prefixText: 'Rp ',
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Harga harus diisi';
                    }
                    if (num.tryParse(value) == null) {
                      return 'Harga tidak valid';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                
                // Minimum Stock
                TextFormField(
                  controller: _minimumStockController,
                  decoration: const InputDecoration(
                    labelText: 'Stok Minimum *',
                    border: OutlineInputBorder(),
                    helperText: 'Notifikasi akan muncul jika stok di bawah nilai ini',
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                  ],
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Stok minimum harus diisi';
                    }
                    if (num.tryParse(value) == null) {
                      return 'Stok minimum tidak valid';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                
                // Vendor Name
                TextFormField(
                  controller: _vendorNameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Vendor *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Nama vendor harus diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                
                // Payment Status
                DropdownButtonFormField<String>(
                  initialValue: _paymentStatus,
                  decoration: const InputDecoration(
                    labelText: 'Status Pembayaran *',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'PAID', child: Text('Lunas (PAID)')),
                    DropdownMenuItem(value: 'UNPAID', child: Text('Belum Bayar (UNPAID)')),
                    DropdownMenuItem(value: 'PENDING', child: Text('Pending (PENDING)')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _paymentStatus = value);
                    }
                  },
                ),
                const SizedBox(height: 24),
                
                // Buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Simpan'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
