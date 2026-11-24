import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../data/repositories/product_repository.dart';
import '../../data/models/product/product_response.dart';
import '../../core/network/dio_client.dart';

class CreatePromotionDialog extends StatefulWidget {
  final Function(Map<String, dynamic>) onSubmit;

  const CreatePromotionDialog({
    super.key,
    required this.onSubmit,
  });

  @override
  State<CreatePromotionDialog> createState() => _CreatePromotionDialogState();
}

class _CreatePromotionDialogState extends State<CreatePromotionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _discountValueController = TextEditingController();
  final _maxDiscountController = TextEditingController();
  final _minTransactionController = TextEditingController();
  final _promoCodeController = TextEditingController();
  final _usageLimitController = TextEditingController();

  String _timeType = 'period';
  String _discountType = 'percent';
  String _status = 'active';
  bool _isProductSpecific = false;
  
  DateTime? _startDate;
  DateTime? _endDate;
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 22, minute: 0);
  
  final List<String> _selectedDays = [];
  final List<Product> _selectedProducts = [];
  final List<String> _daysOfWeek = [
    'monday',
    'tuesday',
    'wednesday',
    'thursday',
    'friday',
    'saturday',
    'sunday'
  ];

  // Product selection
  List<Product> _availableProducts = [];
  bool _isLoadingProducts = false;
  String _productSearchQuery = '';
  final TextEditingController _productSearchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _discountValueController.dispose();
    _maxDiscountController.dispose();
    _minTransactionController.dispose();
    _promoCodeController.dispose();
    _usageLimitController.dispose();
    _productSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoadingProducts = true;
    });

    try {
      final productRepository = ProductRepository(DioClient());
      final response = await productRepository.getProducts(search: _productSearchQuery);
      
      setState(() {
        _availableProducts = response.data;
        _isLoadingProducts = false;
      });
    } catch (e) {
      setState(() {
        _isLoadingProducts = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading products: $e')),
        );
      }
    }
  }

  String _formatDateTimeWithTimezone(DateTime date, TimeOfDay time) {
    final dateTime = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    // Format: 2025-05-17T09:00:00+07:00
    final formatted = DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(dateTime);
    return '$formatted+07:00';
  }

  void _submitForm() {
    if (_formKey.currentState!.validate()) {
      if (_startDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pilih tanggal mulai')),
        );
        return;
      }

      if (_timeType == 'period' && _endDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pilih tanggal akhir untuk tipe period')),
        );
        return;
      }

      if (_timeType == 'daily' && _selectedDays.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pilih minimal 1 hari untuk tipe daily')),
        );
        return;
      }

      if (_isProductSpecific && _selectedProducts.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pilih minimal 1 produk untuk promo spesifik produk')),
        );
        return;
      }

      final data = <String, dynamic>{
        'name': _nameController.text,
        'description': _descriptionController.text,
        'discount_type': _discountType,
        'discount_value': double.parse(_discountValueController.text),
        'time_type': _timeType,
        'start_date': _formatDateTimeWithTimezone(_startDate!, _startTime),
        'start_time': _formatDateTimeWithTimezone(_startDate!, _startTime),
        'end_time': _formatDateTimeWithTimezone(
          _timeType == 'period' ? _endDate! : _startDate!,
          _endTime,
        ),
        'status': _status,
      };

      // Optional fields
      if (_maxDiscountController.text.isNotEmpty) {
        data['max_discount'] = double.parse(_maxDiscountController.text);
      }
      
      if (_minTransactionController.text.isNotEmpty) {
        data['min_transaction'] = double.parse(_minTransactionController.text);
      }
      
      if (_promoCodeController.text.isNotEmpty) {
        data['promo_code'] = _promoCodeController.text;
      }
      
      if (_usageLimitController.text.isNotEmpty) {
        data['usage_limit'] = int.parse(_usageLimitController.text);
      }

      // Handle time type specific fields
      if (_timeType == 'period') {
        data['end_date'] = _formatDateTimeWithTimezone(_endDate!, _endTime);
        data['days'] = null;
      } else {
        data['days'] = _selectedDays.join(',');
        // For daily type, no end_date needed
      }

      // Handle product specific promotions
      if (_isProductSpecific) {
        data['is_product_specific'] = true;
        data['product_ids'] = _selectedProducts.map((p) => p.id).toList();
      }

      widget.onSubmit(data);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        width: 800,
        constraints: const BoxConstraints(maxHeight: 900),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.add_circle, color: Colors.white),
                  const SizedBox(width: 8),
                  const Text(
                    'Tambah Promo Baru',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            // Form
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Nama Promo
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Nama Promo *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Nama promo harus diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      // Deskripsi
                      TextFormField(
                        controller: _descriptionController,
                        decoration: const InputDecoration(
                          labelText: 'Deskripsi *',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 2,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Deskripsi harus diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      // Tipe Diskon & Nilai Diskon
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _discountType,
                              decoration: const InputDecoration(
                                labelText: 'Tipe Diskon *',
                                border: OutlineInputBorder(),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'percent', child: Text('Persen (%)')),
                                DropdownMenuItem(value: 'fixed', child: Text('Nominal (Rp)')),
                              ],
                              onChanged: (value) {
                                setState(() => _discountType = value!);
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _discountValueController,
                              decoration: InputDecoration(
                                labelText: 'Nilai Diskon *',
                                border: const OutlineInputBorder(),
                                suffixText: _discountType == 'percent' ? '%' : 'Rp',
                              ),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                              ],
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Nilai diskon harus diisi';
                                }
                                final num = double.tryParse(value);
                                if (num == null || num <= 0) {
                                  return 'Nilai harus lebih dari 0';
                                }
                                if (_discountType == 'percent' && num > 100) {
                                  return 'Persen tidak boleh lebih dari 100';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Min Transaction & Max Diskon
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _minTransactionController,
                              decoration: const InputDecoration(
                                labelText: 'Min. Transaksi (Rp)',
                                border: OutlineInputBorder(),
                                hintText: 'Opsional',
                              ),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _maxDiscountController,
                              decoration: const InputDecoration(
                                labelText: 'Max. Diskon (Rp)',
                                border: OutlineInputBorder(),
                                hintText: 'Opsional',
                              ),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Tipe Waktu
                      DropdownButtonFormField<String>(
                        initialValue: _timeType,
                        decoration: const InputDecoration(
                          labelText: 'Tipe Waktu *',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'period', child: Text('Period (Rentang Tanggal)')),
                          DropdownMenuItem(value: 'daily', child: Text('Daily (Hari Tertentu)')),
                        ],
                        onChanged: (value) {
                          setState(() {
                            _timeType = value!;
                            if (_timeType == 'period') {
                              _selectedDays.clear();
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 16),
                      // Tanggal Mulai
                      InkWell(
                        onTap: () async {
                          final date = await showDatePicker(
                            context: context,
                            initialDate: _startDate ?? DateTime.now(),
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 365)),
                          );
                          if (date != null) {
                            setState(() => _startDate = date);
                          }
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Tanggal Mulai *',
                            border: OutlineInputBorder(),
                            suffixIcon: Icon(Icons.calendar_today),
                          ),
                          child: Text(
                            _startDate != null
                                ? DateFormat('dd MMM yyyy').format(_startDate!)
                                : 'Pilih tanggal',
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      // Tanggal Akhir (hanya untuk period)
                      if (_timeType == 'period') ...[
                        InkWell(
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: _endDate ?? _startDate ?? DateTime.now(),
                              firstDate: _startDate ?? DateTime.now(),
                              lastDate: DateTime.now().add(const Duration(days: 365)),
                            );
                            if (date != null) {
                              setState(() => _endDate = date);
                            }
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Tanggal Akhir *',
                              border: OutlineInputBorder(),
                              suffixIcon: Icon(Icons.calendar_today),
                            ),
                            child: Text(
                              _endDate != null
                                  ? DateFormat('dd MMM yyyy').format(_endDate!)
                                  : 'Pilih tanggal',
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      // Hari (hanya untuk daily)
                      if (_timeType == 'daily') ...[
                        const Text(
                          'Pilih Hari *',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _daysOfWeek.map((day) {
                            final isSelected = _selectedDays.contains(day);
                            return FilterChip(
                              label: Text(day.toUpperCase()),
                              selected: isSelected,
                              onSelected: (selected) {
                                setState(() {
                                  if (selected) {
                                    _selectedDays.add(day);
                                  } else {
                                    _selectedDays.remove(day);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                      ],
                      // Jam Mulai & Jam Akhir
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final time = await showTimePicker(
                                  context: context,
                                  initialTime: _startTime,
                                );
                                if (time != null) {
                                  setState(() => _startTime = time);
                                }
                              },
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Jam Mulai *',
                                  border: OutlineInputBorder(),
                                  suffixIcon: Icon(Icons.access_time),
                                ),
                                child: Text(_startTime.format(context)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final time = await showTimePicker(
                                  context: context,
                                  initialTime: _endTime,
                                );
                                if (time != null) {
                                  setState(() => _endTime = time);
                                }
                              },
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'Jam Akhir *',
                                  border: OutlineInputBorder(),
                                  suffixIcon: Icon(Icons.access_time),
                                ),
                                child: Text(_endTime.format(context)),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Kode Promo & Usage Limit
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _promoCodeController,
                              decoration: const InputDecoration(
                                labelText: 'Kode Promo',
                                border: OutlineInputBorder(),
                                hintText: 'Opsional, contoh: WEEKEND20',
                              ),
                              textCapitalization: TextCapitalization.characters,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _usageLimitController,
                              decoration: const InputDecoration(
                                labelText: 'Batas Penggunaan',
                                border: OutlineInputBorder(),
                                hintText: 'Opsional, kosong = unlimited',
                              ),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Product Specific Toggle
                      CheckboxListTile(
                        title: const Text('Promo Spesifik Produk'),
                        subtitle: const Text('Aktifkan jika promo hanya berlaku untuk produk tertentu'),
                        value: _isProductSpecific,
                        onChanged: (value) {
                          setState(() {
                            _isProductSpecific = value ?? false;
                            if (!_isProductSpecific) {
                              _selectedProducts.clear();
                            }
                          });
                        },
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                      // Product Selection (if product specific)
                      if (_isProductSpecific) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey[300]!),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Text(
                                    'Pilih Produk *',
                                    style: TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  const Spacer(),
                                  if (_isLoadingProducts)
                                    const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              // Search products
                              TextFormField(
                                controller: _productSearchController,
                                decoration: const InputDecoration(
                                  labelText: 'Cari Produk',
                                  border: OutlineInputBorder(),
                                  hintText: 'Ketik nama produk...',
                                  prefixIcon: Icon(Icons.search),
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    _productSearchQuery = value;
                                  });
                                  // Debounce search
                                  Future.delayed(const Duration(milliseconds: 500), () {
                                    if (_productSearchQuery == value) {
                                      _loadProducts();
                                    }
                                  });
                                },
                              ),
                              const SizedBox(height: 8),
                              // Available products
                              if (_availableProducts.isNotEmpty) ...[
                                const Text('Produk Tersedia:', style: TextStyle(fontWeight: FontWeight.w500)),
                                const SizedBox(height: 4),
                                Container(
                                  height: 200,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey[300]!),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: ListView.builder(
                                    itemCount: _availableProducts.length,
                                    itemBuilder: (context, index) {
                                      final product = _availableProducts[index];
                                      final isSelected = _selectedProducts.any((p) => p.id == product.id);
                                      final currencyFormat = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
                                      
                                      return ListTile(
                                        dense: true,
                                        leading: product.imageUrl.isNotEmpty
                                            ? ClipRRect(
                                                borderRadius: BorderRadius.circular(4),
                                                child: Image.network(
                                                  product.imageUrl,
                                                  width: 40,
                                                  height: 40,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (context, error, stackTrace) {
                                                    return Container(
                                                      width: 40,
                                                      height: 40,
                                                      color: Colors.grey[200],
                                                      child: const Icon(Icons.image, size: 20),
                                                    );
                                                  },
                                                ),
                                              )
                                            : Container(
                                                width: 40,
                                                height: 40,
                                                color: Colors.grey[200],
                                                child: const Icon(Icons.image, size: 20),
                                              ),
                                        title: Text(
                                          product.name,
                                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                                        ),
                                        subtitle: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              product.categoryName,
                                              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                            ),
                                            Text(
                                              currencyFormat.format(product.basePrice),
                                              style: const TextStyle(fontSize: 12, color: Colors.blue, fontWeight: FontWeight.w500),
                                            ),
                                          ],
                                        ),
                                        trailing: Checkbox(
                                          value: isSelected,
                                          onChanged: (selected) {
                                            setState(() {
                                              if (selected == true) {
                                                _selectedProducts.add(product);
                                              } else {
                                                _selectedProducts.removeWhere((p) => p.id == product.id);
                                              }
                                            });
                                          },
                                        ),
                                        onTap: () {
                                          setState(() {
                                            if (isSelected) {
                                              _selectedProducts.removeWhere((p) => p.id == product.id);
                                            } else {
                                              _selectedProducts.add(product);
                                            }
                                          });
                                        },
                                      );
                                    },
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              // Selected products
                              if (_selectedProducts.isNotEmpty) ...[
                                const Text('Produk Terpilih:', style: TextStyle(fontWeight: FontWeight.w500)),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: _selectedProducts.map((product) {
                                    return Chip(
                                      avatar: product.imageUrl.isNotEmpty
                                          ? ClipRRect(
                                              borderRadius: BorderRadius.circular(12),
                                              child: Image.network(
                                                product.imageUrl,
                                                width: 24,
                                                height: 24,
                                                fit: BoxFit.cover,
                                                errorBuilder: (context, error, stackTrace) {
                                                  return const Icon(Icons.image, size: 16);
                                                },
                                              ),
                                            )
                                          : const Icon(Icons.image, size: 16),
                                      label: Text(product.name, style: const TextStyle(fontSize: 12)),
                                      deleteIcon: const Icon(Icons.close, size: 16),
                                      onDeleted: () {
                                        setState(() {
                                          _selectedProducts.removeWhere((p) => p.id == product.id);
                                        });
                                      },
                                    );
                                  }).toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      // Status
                      DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(
                          labelText: 'Status *',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'active', child: Text('Active')),
                          DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                        ],
                        onChanged: (value) {
                          setState(() => _status = value!);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Footer
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                border: Border(top: BorderSide(color: Colors.grey[300]!)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _submitForm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Simpan'),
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
