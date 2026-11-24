import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'product_selection_dialog.dart';
import '../../data/models/product/product_response.dart';
import '../bloc/product/product_bloc.dart';

import '../bloc/product/product_state.dart';

class TabbedCreatePromotionDialog extends StatefulWidget {
  final Function(Map<String, dynamic>) onSubmit;

  const TabbedCreatePromotionDialog({
    super.key,
    required this.onSubmit,
  });

  @override
  State<TabbedCreatePromotionDialog> createState() => _TabbedCreatePromotionDialogState();
}

class _TabbedCreatePromotionDialogState extends State<TabbedCreatePromotionDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        width: 900,
        constraints: const BoxConstraints(maxHeight: 900),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.blue,
                borderRadius: BorderRadius.only(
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
            // Tab Bar
            Container(
              color: Colors.grey[100],
              child: TabBar(
                controller: _tabController,
                labelColor: Colors.blue,
                unselectedLabelColor: Colors.grey[600],
                indicatorColor: Colors.blue,
                tabs: const [
                  Tab(
                    icon: Icon(Icons.percent),
                    text: 'Normal',
                  ),
                  Tab(
                    icon: Icon(Icons.inventory),
                    text: 'Bundle',
                  ),
                  Tab(
                    icon: Icon(Icons.shopping_bag),
                    text: 'Produk Spesifik',
                  ),
                ],
              ),
            ),
            // Tab Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  NormalPromotionTab(onSubmit: widget.onSubmit),
                  BundlePromotionTab(onSubmit: widget.onSubmit),
                  ProductSpecificPromotionTab(onSubmit: widget.onSubmit),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Normal Promotion Tab
class NormalPromotionTab extends StatefulWidget {
  final Function(Map<String, dynamic>) onSubmit;

  const NormalPromotionTab({super.key, required this.onSubmit});

  @override
  State<NormalPromotionTab> createState() => _NormalPromotionTabState();
}

class _NormalPromotionTabState extends State<NormalPromotionTab> {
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
  
  DateTime? _startDate;
  DateTime? _endDate;
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 22, minute: 0);
  
  final List<String> _selectedDays = [];
  final List<String> _daysOfWeek = [
    'monday', 'tuesday', 'wednesday', 'thursday', 
    'friday', 'saturday', 'sunday'
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _discountValueController.dispose();
    _maxDiscountController.dispose();
    _minTransactionController.dispose();
    _promoCodeController.dispose();
    _usageLimitController.dispose();
    super.dispose();
  }

  String _formatDateTimeWithTimezone(DateTime date, TimeOfDay time) {
    final dateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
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
      }

      widget.onSubmit(data);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Basic Info
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Promo *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value?.isEmpty == true ? 'Nama promo harus diisi' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi *',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                    validator: (value) => value?.isEmpty == true ? 'Deskripsi harus diisi' : null,
                  ),
                  const SizedBox(height: 16),
                  
                  // Discount Info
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
                          onChanged: (value) => setState(() => _discountType = value!),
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
                            if (value?.isEmpty == true) return 'Nilai diskon harus diisi';
                            final num = double.tryParse(value!);
                            if (num == null || num <= 0) return 'Nilai harus lebih dari 0';
                            if (_discountType == 'percent' && num > 100) return 'Persen tidak boleh lebih dari 100';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // Transaction Limits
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
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // Time Configuration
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
                        if (_timeType == 'period') _selectedDays.clear();
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  
                  // Date Selection
                  InkWell(
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _startDate ?? DateTime.now(),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (date != null) setState(() => _startDate = date);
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
                  
                  if (_timeType == 'period') ...[
                    InkWell(
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _endDate ?? _startDate ?? DateTime.now(),
                          firstDate: _startDate ?? DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (date != null) setState(() => _endDate = date);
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
                  
                  if (_timeType == 'daily') ...[
                    const Text('Pilih Hari *', style: TextStyle(fontSize: 12, color: Colors.grey)),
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
                  
                  // Time Selection
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final time = await showTimePicker(
                              context: context,
                              initialTime: _startTime,
                            );
                            if (time != null) setState(() => _startTime = time);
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
                            if (time != null) setState(() => _endTime = time);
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
                  
                  // Promo Code & Usage Limit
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
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        ),
                      ),
                    ],
                  ),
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
                    onChanged: (value) => setState(() => _status = value!),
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
    );
  }
}

// Bundle Promotion Tab
class BundlePromotionTab extends StatefulWidget {
  final Function(Map<String, dynamic>) onSubmit;

  const BundlePromotionTab({super.key, required this.onSubmit});

  @override
  State<BundlePromotionTab> createState() => _BundlePromotionTabState();
}

class _BundlePromotionTabState extends State<BundlePromotionTab> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _promoCodeController = TextEditingController();
  final _requiredQtyController = TextEditingController();
  final _bundlePriceController = TextEditingController();
  final _maxBundlesController = TextEditingController();
  final _usageLimitController = TextEditingController();

  String _timeType = 'period';
  String _status = 'active';
  DateTime? _startDate;
  DateTime? _endDate;
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 22, minute: 0);
  
  String? _selectedProductId;
  String _selectedProductName = '';
  final List<String> _selectedDays = [];
  final List<String> _daysOfWeek = [
    'monday', 'tuesday', 'wednesday', 'thursday', 
    'friday', 'saturday', 'sunday'
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _promoCodeController.dispose();
    _requiredQtyController.dispose();
    _bundlePriceController.dispose();
    _maxBundlesController.dispose();
    _usageLimitController.dispose();
    super.dispose();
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

      if (_selectedProductId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pilih produk untuk bundle')),
        );
        return;
      }

      String formatDateTimeWithTimezone(DateTime date, TimeOfDay time) {
        final dateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
        final formatted = DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(dateTime);
        return '$formatted+07:00';
      }

      final data = <String, dynamic>{
        'name': _nameController.text,
        'description': _descriptionController.text,
        'time_type': _timeType,
        'start_date': formatDateTimeWithTimezone(_startDate!, const TimeOfDay(hour: 0, minute: 0)),
        'start_time': formatDateTimeWithTimezone(_startDate!, _startTime),
        'end_time': formatDateTimeWithTimezone(
          _timeType == 'period' ? _endDate! : _startDate!,
          _endTime,
        ),
        'status': _status,
        'bundle': {
          'product_id': _selectedProductId!,
          'required_qty': int.parse(_requiredQtyController.text),
          'bundle_price': double.parse(_bundlePriceController.text),
        },
      };

      // Handle time type specific fields
      if (_timeType == 'period') {
        data['end_date'] = formatDateTimeWithTimezone(_endDate!, const TimeOfDay(hour: 23, minute: 59));
        data['days'] = null;
      } else {
        data['days'] = _selectedDays.join(',');
      }

      if (_promoCodeController.text.isNotEmpty) {
        data['promo_code'] = _promoCodeController.text;
      }
      
      if (_maxBundlesController.text.isNotEmpty) {
        data['bundle']['max_bundles_per_order'] = int.parse(_maxBundlesController.text);
      }
      
      if (_usageLimitController.text.isNotEmpty) {
        data['usage_limit'] = int.parse(_usageLimitController.text);
      }

      widget.onSubmit(data);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Bundle *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value?.isEmpty == true ? 'Nama bundle harus diisi' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi *',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                    validator: (value) => value?.isEmpty == true ? 'Deskripsi harus diisi' : null,
                  ),
                  const SizedBox(height: 16),
                  
                  // Product Selection
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('Produk Bundle *', style: TextStyle(fontWeight: FontWeight.bold)),
                            const Spacer(),
                            ElevatedButton.icon(
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (dialogContext) => BlocProvider.value(
                                    value: context.read<ProductBloc>(),
                                    child: ProductSelectionDialog(
                                      selectedProductIds: _selectedProductId != null ? [_selectedProductId!] : [],
                                      onSelectionChanged: (selectedIds) {
                                        if (selectedIds.isNotEmpty) {
                                          setState(() {
                                            _selectedProductId = selectedIds.first;
                                            
                                            // Get product name from current state
                                            final currentState = context.read<ProductBloc>().state;
                                            if (currentState is ProductLoaded) {
                                              final product = currentState.products.firstWhere(
                                                (p) => p.id == _selectedProductId,
                                                orElse: () => Product(
                                                  id: _selectedProductId!,
                                                  storeId: '',
                                                  categoryId: '',
                                                  sku: null,
                                                  name: 'Produk $_selectedProductId',
                                                  description: null,
                                                  imageUrl: '',
                                                  price: 0,
                                                  costPrice: 0,
                                                  trackStock: false,
                                                  stockQty: 0,
                                                  minStock: 0,
                                                  isAvailable: true,
                                                  isActive: true,
                                                  sortOrder: 0,
                                                  createdAt: '',
                                                  updatedAt: '',
                                                  categoryName: '',
                                                  variants: [],
                                                ),
                                              );
                                              _selectedProductName = product.name;
                                            }
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('Pilih Produk'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_selectedProductId == null)
                          const Text('Belum ada produk dipilih', style: TextStyle(color: Colors.grey))
                        else
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.blue[300]!),
                              borderRadius: BorderRadius.circular(8),
                              color: Colors.blue[50],
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.inventory_2, color: Colors.blue),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _selectedProductName.isNotEmpty ? _selectedProductName : 'Produk $_selectedProductId',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    setState(() {
                                      _selectedProductId = null;
                                      _selectedProductName = '';
                                    });
                                  },
                                  icon: const Icon(Icons.close, size: 16),
                                  style: IconButton.styleFrom(
                                    backgroundColor: Colors.red[50],
                                    foregroundColor: Colors.red,
                                    padding: const EdgeInsets.all(4),
                                    minimumSize: Size.zero,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Time Configuration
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
                        if (_timeType == 'period') _selectedDays.clear();
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _requiredQtyController,
                          decoration: const InputDecoration(
                            labelText: 'Jumlah Item Required *',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          validator: (value) {
                            if (value?.isEmpty == true) return 'Jumlah item harus diisi';
                            final num = int.tryParse(value!);
                            if (num == null || num <= 0) return 'Jumlah harus lebih dari 0';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextFormField(
                          controller: _bundlePriceController,
                          decoration: const InputDecoration(
                            labelText: 'Harga Bundle (Rp) *',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          validator: (value) {
                            if (value?.isEmpty == true) return 'Harga bundle harus diisi';
                            final num = double.tryParse(value!);
                            if (num == null || num <= 0) return 'Harga harus lebih dari 0';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // Date Selection
                  InkWell(
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _startDate ?? DateTime.now(),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (date != null) setState(() => _startDate = date);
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
                  
                  if (_timeType == 'period') ...[
                    InkWell(
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _endDate ?? _startDate ?? DateTime.now(),
                          firstDate: _startDate ?? DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (date != null) setState(() => _endDate = date);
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
                  
                  if (_timeType == 'daily') ...[
                    const Text('Pilih Hari *', style: TextStyle(fontSize: 12, color: Colors.grey)),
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
                  const SizedBox(height: 16),
                  
                  // Time Selection
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final time = await showTimePicker(
                              context: context,
                              initialTime: _startTime,
                            );
                            if (time != null) setState(() => _startTime = time);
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
                            if (time != null) setState(() => _endTime = time);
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
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _promoCodeController,
                          decoration: const InputDecoration(
                            labelText: 'Kode Promo',
                            border: OutlineInputBorder(),
                            hintText: 'Opsional',
                          ),
                          textCapitalization: TextCapitalization.characters,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextFormField(
                          controller: _maxBundlesController,
                          decoration: const InputDecoration(
                            labelText: 'Max Bundle per Customer',
                            border: OutlineInputBorder(),
                            hintText: 'Opsional',
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _usageLimitController,
                          decoration: const InputDecoration(
                            labelText: 'Batas Penggunaan Total',
                            border: OutlineInputBorder(),
                            hintText: 'Opsional',
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _status,
                          decoration: const InputDecoration(
                            labelText: 'Status *',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'active', child: Text('Active')),
                            DropdownMenuItem(value: 'inactive', child: Text('Inactive')),
                          ],
                          onChanged: (value) => setState(() => _status = value!),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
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
    );
  }
}

// Product Specific Promotion Tab
class ProductSpecificPromotionTab extends StatefulWidget {
  final Function(Map<String, dynamic>) onSubmit;

  const ProductSpecificPromotionTab({super.key, required this.onSubmit});

  @override
  State<ProductSpecificPromotionTab> createState() => _ProductSpecificPromotionTabState();
}

class _ProductSpecificPromotionTabState extends State<ProductSpecificPromotionTab> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _discountValueController = TextEditingController();
  final _promoCodeController = TextEditingController();
  final _usageLimitController = TextEditingController();

  String _discountType = 'percent';
  String _status = 'active';
  DateTime? _startDate;
  DateTime? _endDate;
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 22, minute: 0);
  final List<String> _selectedProductIds = [];
  final Map<String, Product> _selectedProducts = {};

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _discountValueController.dispose();
    _promoCodeController.dispose();
    _usageLimitController.dispose();
    super.dispose();
  }

  void _submitForm() {
    if (_formKey.currentState!.validate()) {
      if (_startDate == null || _endDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pilih tanggal mulai dan akhir')),
        );
        return;
      }

      if (_selectedProductIds.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pilih minimal 1 produk')),
        );
        return;
      }

      String formatDateTimeWithTimezone(DateTime date, TimeOfDay time) {
        final dateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
        final formatted = DateFormat("yyyy-MM-dd'T'HH:mm:ss").format(dateTime);
        return '$formatted+07:00';
      }

      final data = <String, dynamic>{
        'name': _nameController.text,
        'description': _descriptionController.text,
        'promotion_type': 'product_specific',
        'time_type': 'period',
        'discount_type': _discountType,
        'discount_value': double.parse(_discountValueController.text),
        'product_ids': _selectedProductIds,
        'start_date': formatDateTimeWithTimezone(_startDate!, _startTime),
        'start_time': formatDateTimeWithTimezone(_startDate!, _startTime),
        'end_date': formatDateTimeWithTimezone(_endDate!, _endTime),
        'end_time': formatDateTimeWithTimezone(_endDate!, _endTime),
        'status': _status,
      };

      if (_promoCodeController.text.isNotEmpty) {
        data['promo_code'] = _promoCodeController.text;
      }
      
      if (_usageLimitController.text.isNotEmpty) {
        data['usage_limit'] = int.parse(_usageLimitController.text);
      }

      widget.onSubmit(data);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Promo *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value?.isEmpty == true ? 'Nama promo harus diisi' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _descriptionController,
                    decoration: const InputDecoration(
                      labelText: 'Deskripsi *',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                    validator: (value) => value?.isEmpty == true ? 'Deskripsi harus diisi' : null,
                  ),
                  const SizedBox(height: 16),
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
                          onChanged: (value) => setState(() => _discountType = value!),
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
                            if (value?.isEmpty == true) return 'Nilai diskon harus diisi';
                            final num = double.tryParse(value!);
                            if (num == null || num <= 0) return 'Nilai harus lebih dari 0';
                            if (_discountType == 'percent' && num > 100) return 'Persen tidak boleh lebih dari 100';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: _startDate ?? DateTime.now(),
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(const Duration(days: 365)),
                            );
                            if (date != null) setState(() => _startDate = date);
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
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: _endDate ?? _startDate ?? DateTime.now(),
                              firstDate: _startDate ?? DateTime.now(),
                              lastDate: DateTime.now().add(const Duration(days: 365)),
                            );
                            if (date != null) setState(() => _endDate = date);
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
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // Time Selection
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final time = await showTimePicker(
                              context: context,
                              initialTime: _startTime,
                            );
                            if (time != null) setState(() => _startTime = time);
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
                            if (time != null) setState(() => _endTime = time);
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
                  
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('Produk Terpilih *', style: TextStyle(fontWeight: FontWeight.bold)),
                            const Spacer(),
                            ElevatedButton.icon(
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (dialogContext) => BlocProvider.value(
                                    value: context.read<ProductBloc>(),
                                    child: ProductSelectionDialog(
                                      selectedProductIds: _selectedProductIds,
                                      onSelectionChanged: (selectedIds) {
                                        setState(() {
                                          _selectedProductIds.clear();
                                          _selectedProductIds.addAll(selectedIds);
                                          
                                          // Update selected products map
                                          final currentState = context.read<ProductBloc>().state;
                                          if (currentState is ProductLoaded) {
                                            _selectedProducts.clear();
                                            for (final product in currentState.products) {
                                              if (selectedIds.contains(product.id)) {
                                                _selectedProducts[product.id] = product;
                                              }
                                            }
                                          }
                                        });
                                      },
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('Pilih Produk'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_selectedProductIds.isEmpty)
                          const Text('Belum ada produk dipilih', style: TextStyle(color: Colors.grey))
                        else
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_selectedProductIds.length} produk dipilih:',
                                style: const TextStyle(fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                constraints: const BoxConstraints(maxHeight: 200),
                                child: SingleChildScrollView(
                                  child: Column(
                                    children: _selectedProductIds.map((id) {
                                      final product = _selectedProducts[id];
                                      return Container(
                                        margin: const EdgeInsets.only(bottom: 8),
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          border: Border.all(color: Colors.grey[300]!),
                                          borderRadius: BorderRadius.circular(8),
                                          color: Colors.grey[50],
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 40,
                                              height: 40,
                                              decoration: BoxDecoration(
                                                color: Colors.grey[200],
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: product?.imageUrl.isNotEmpty == true
                                                  ? ClipRRect(
                                                      borderRadius: BorderRadius.circular(6),
                                                      child: Image.network(
                                                        product!.imageUrl,
                                                        fit: BoxFit.cover,
                                                        errorBuilder: (context, error, stackTrace) {
                                                          return const Icon(Icons.image_not_supported, size: 20, color: Colors.grey);
                                                        },
                                                      ),
                                                    )
                                                  : const Icon(Icons.inventory_2, size: 20, color: Colors.grey),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    product?.name ?? 'Produk $id',
                                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                                  ),
                                                  if (product?.categoryName.isNotEmpty == true)
                                                    Text(
                                                      product!.categoryName,
                                                      style: TextStyle(fontSize: 10, color: Colors.grey[600]),
                                                    ),
                                                  Text(
                                                    NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0).format(product?.basePrice ?? 0),
                                                    style: const TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.w500),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              onPressed: () {
                                                setState(() {
                                                  _selectedProductIds.remove(id);
                                                  _selectedProducts.remove(id);
                                                });
                                              },
                                              icon: const Icon(Icons.close, size: 16),
                                              style: IconButton.styleFrom(
                                                backgroundColor: Colors.red[50],
                                                foregroundColor: Colors.red,
                                                padding: const EdgeInsets.all(4),
                                                minimumSize: Size.zero,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _promoCodeController,
                          decoration: const InputDecoration(
                            labelText: 'Kode Promo',
                            border: OutlineInputBorder(),
                            hintText: 'Opsional',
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
                            hintText: 'Opsional',
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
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
                    onChanged: (value) => setState(() => _status = value!),
                  ),
                ],
              ),
            ),
          ),
        ),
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
    );
  }
}