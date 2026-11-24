import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/models/category/category_model.dart';
import '../../data/models/stock/stock_product_model.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/stock_product_repository.dart';
import '../../data/repositories/product_repository.dart';
import '../../core/network/dio_client.dart';

class CreateProductDialog extends StatefulWidget {
  const CreateProductDialog({super.key});

  @override
  State<CreateProductDialog> createState() => _CreateProductDialogState();
}

class _CreateProductDialogState extends State<CreateProductDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _basePriceController = TextEditingController();
  
  String? _selectedCategoryId;
  String? _selectedStockProductId;
  bool _isAvailable = true;
  File? _selectedImage;
  
  List<CategoryModel> _categories = [];
  List<StockProductModel> _stockProducts = [];
  bool _isLoadingData = true;
  bool _isCreating = false;
  
  late CategoryRepository _categoryRepository;
  late StockProductRepository _stockProductRepository;
  late ProductRepository _productRepository;

  @override
  void initState() {
    super.initState();
    _categoryRepository = CategoryRepository(DioClient());
    _stockProductRepository = StockProductRepository(DioClient());
    _productRepository = ProductRepository(DioClient());
    _loadData();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    
    try {
      debugPrint('🔄 Starting to load data for dialog...');

      // Load categories
      debugPrint('📦 Loading categories...');
      try {
        final categoryResponse = await _categoryRepository.getCategories();
        
        if (mounted) {
          setState(() {
            _categories = categoryResponse.data;
          });
          debugPrint('✅ Categories loaded: ${_categories.length}');
        }
      } catch (e) {
        debugPrint('❌ Error loading categories: $e');
      }

      // Load stock products
      debugPrint('📦 Loading stock products...');
      try {
        final stockResponse = await _stockProductRepository.getStockProducts(limit: 100);
        
        if (mounted) {
          setState(() {
            _stockProducts = stockResponse.data;
          });
          debugPrint('✅ Stock products loaded: ${_stockProducts.length}');
        }
      } catch (e) {
        debugPrint('❌ Error loading stock products: $e');
      }

      if (mounted) {
        setState(() {
          _isLoadingData = false;
        });
        debugPrint('✅ Data loading complete for dialog');
      }
    } catch (e) {
      debugPrint('❌ Critical error in _loadData: $e');
      if (mounted) {
        setState(() {
          _isLoadingData = false;
        });
      }
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    
    if (pickedFile != null) {
      setState(() {
        _selectedImage = File(pickedFile.path);
      });
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih kategori terlebih dahulu')),
      );
      return;
    }

    setState(() {
      _isCreating = true;
    });

    try {
      final productData = {
        'name': _nameController.text.trim(),
        'description': _descriptionController.text.trim(),
        'base_price': int.parse(_basePriceController.text.trim()),
        'category_id': _selectedCategoryId,
        'is_available': _isAvailable,
        if (_selectedStockProductId != null) 'stock_product_id': _selectedStockProductId,
      };

      await _productRepository.createProduct(productData, _selectedImage?.path);
      
      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Produk berhasil dibuat')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isCreating = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _basePriceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        width: 500,
        constraints: const BoxConstraints(maxHeight: 700),
        child: _isLoadingData
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppBar(
                    title: const Text('Buat Produk Baru'),
                    automaticallyImplyLeading: false,
                    actions: [
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const Expanded(
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 16),
                          Text('Memuat data...'),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppBar(
                          title: const Text('Buat Produk Baru'),
                          automaticallyImplyLeading: false,
                          actions: [
                            IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: _isCreating ? null : () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                        Flexible(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Image Picker
                                  GestureDetector(
                                    onTap: _isCreating ? null : _pickImage,
                                    child: Container(
                                      height: 150,
                                      decoration: BoxDecoration(
                                        border: Border.all(color: Colors.grey),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: _selectedImage != null
                                          ? ClipRRect(
                                              borderRadius: BorderRadius.circular(8),
                                              child: Image.file(
                                                _selectedImage!,
                                                fit: BoxFit.cover,
                                              ),
                                            )
                                          : const Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Icon(Icons.add_photo_alternate, size: 48),
                                                SizedBox(height: 8),
                                                Text('Pilih Gambar Produk'),
                                              ],
                                            ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  
                                  // Name
                                  TextFormField(
                                    controller: _nameController,
                                    decoration: const InputDecoration(
                                      labelText: 'Nama Produk',
                                      border: OutlineInputBorder(),
                                    ),
                                    enabled: !_isCreating,
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Nama produk harus diisi';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                  
                                  // Description
                                  TextFormField(
                                    controller: _descriptionController,
                                    decoration: const InputDecoration(
                                      labelText: 'Deskripsi',
                                      border: OutlineInputBorder(),
                                    ),
                                    maxLines: 3,
                                    enabled: !_isCreating,
                                  ),
                                  const SizedBox(height: 16),
                                  
                                  // Base Price
                                  TextFormField(
                                    controller: _basePriceController,
                                    decoration: const InputDecoration(
                                      labelText: 'Harga Dasar',
                                      border: OutlineInputBorder(),
                                      prefixText: 'Rp ',
                                    ),
                                    keyboardType: TextInputType.number,
                                    enabled: !_isCreating,
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Harga harus diisi';
                                      }
                                      if (int.tryParse(value) == null) {
                                        return 'Harga harus berupa angka';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                  
                                  // Category Dropdown
                                  DropdownButtonFormField<String>(
                                    initialValue: _selectedCategoryId,
                                    decoration: InputDecoration(
                                      labelText: 'Kategori',
                                      border: const OutlineInputBorder(),
                                      helperText: _categories.isEmpty 
                                          ? 'Tidak ada kategori' 
                                          : '${_categories.length} kategori tersedia',
                                    ),
                                    items: _categories.map((category) {
                                      return DropdownMenuItem(
                                        value: category.id,
                                        child: Text(category.name),
                                      );
                                    }).toList(),
                                    onChanged: _isCreating || _categories.isEmpty 
                                        ? null 
                                        : (value) {
                                            debugPrint('✅ Selected category: $value');
                                            setState(() {
                                              _selectedCategoryId = value;
                                            });
                                          },
                                    validator: (value) {
                                      if (value == null || value.isEmpty) {
                                        return 'Pilih kategori';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 16),
                                  
                                  // Stock Product Dropdown (Optional)
                                  DropdownButtonFormField<String>(
                                    initialValue: _selectedStockProductId,
                                    decoration: InputDecoration(
                                      labelText: 'Stock Product (Opsional)',
                                      border: const OutlineInputBorder(),
                                      helperText: _stockProducts.isEmpty 
                                          ? 'Tidak ada stock product' 
                                          : '${_stockProducts.length} stock product tersedia',
                                    ),
                                    items: _stockProducts.map((stock) {
                                      return DropdownMenuItem(
                                        value: stock.id,
                                        child: Text('${stock.name} (${stock.sku})'),
                                      );
                                    }).toList(),
                                    onChanged: _isCreating || _stockProducts.isEmpty 
                                        ? null 
                                        : (value) {
                                            debugPrint('✅ Selected stock product: $value');
                                            setState(() {
                                              _selectedStockProductId = value;
                                            });
                                          },
                                  ),
                                  const SizedBox(height: 16),
                                  
                                  // Is Available Switch
                                  SwitchListTile(
                                    title: const Text('Tersedia'),
                                    value: _isAvailable,
                                    onChanged: _isCreating ? null : (value) {
                                      setState(() {
                                        _isAvailable = value;
                                      });
                                    },
                                  ),
                                  const SizedBox(height: 24),
                                  
                                  // Submit Button
                                  ElevatedButton(
                                    onPressed: _isCreating ? null : _submitForm,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.blue[600],
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 16),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: _isCreating
                                        ? const SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Text(
                                            'Buat Produk',
                                            style: TextStyle(fontWeight: FontWeight.w600),
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
      ),
    );
  }
}
