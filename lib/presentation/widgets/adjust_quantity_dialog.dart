import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/models/stock/stock_product_model.dart';

class AdjustQuantityDialog extends StatefulWidget {
  final StockProductModel product;
  final Function({required double delta, String? notes}) onSubmit;

  const AdjustQuantityDialog({
    super.key,
    required this.product,
    required this.onSubmit,
  });

  @override
  State<AdjustQuantityDialog> createState() => _AdjustQuantityDialogState();
}

class _AdjustQuantityDialogState extends State<AdjustQuantityDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _notesController = TextEditingController();
  bool _isAdding = true;

  @override
  void dispose() {
    _quantityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final quantity = double.parse(_quantityController.text);
      final delta = _isAdding ? quantity : -quantity;

      widget.onSubmit(
        delta: delta,
        notes: _notesController.text.isEmpty ? null : _notesController.text,
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final isSmallScreen = screenWidth < 600;
    final isMediumScreen = screenWidth >= 600 && screenWidth < 900;
    
    // Responsive width
    double dialogWidth;
    if (isSmallScreen) {
      dialogWidth = screenWidth * 0.95; // 95% on small screens
    } else if (isMediumScreen) {
      dialogWidth = screenWidth * 0.7; // 70% on medium screens
    } else {
      dialogWidth = 500; // Fixed 500px on large screens
    }
    
    return Dialog(
      child: Container(
        width: dialogWidth,
        constraints: BoxConstraints(
          maxHeight: screenHeight * 0.9,
          maxWidth: 600,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                border: Border(
                  bottom: BorderSide(color: Colors.grey[300]!),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Adjust Quantity',
                      style: TextStyle(
                        fontSize: isSmallScreen ? 18 : 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),
            // Content
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [

                      Container(
                        padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.product.name,
                              style: TextStyle(
                                fontSize: isSmallScreen ? 13 : 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'SKU: ${widget.product.sku}',
                              style: TextStyle(
                                fontSize: isSmallScreen ? 11 : 12,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 4,
                              children: [
                                Text(
                                  'Stock saat ini: ',
                                  style: TextStyle(fontSize: isSmallScreen ? 11 : 12),
                                ),
                                Text(
                                  '${widget.product.quantity} ${widget.product.unit}',
                                  style: TextStyle(
                                    fontSize: isSmallScreen ? 11 : 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: isSmallScreen ? 16 : 24),
                      
                      // Add or Remove Toggle
                      isSmallScreen
                          ? Column(
                              children: [
                                SizedBox(
                                  width: double.infinity,
                                  child: ChoiceChip(
                                    label: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.add,
                                          size: 18,
                                          color: _isAdding ? Colors.white : Colors.green,
                                        ),
                                        const SizedBox(width: 4),
                                        const Text('Tambah Stock'),
                                      ],
                                    ),
                                    selected: _isAdding,
                                    onSelected: (selected) {
                                      setState(() {
                                        _isAdding = true;
                                      });
                                    },
                                    selectedColor: Colors.green,
                                    labelStyle: TextStyle(
                                      color: _isAdding ? Colors.white : Colors.green,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: ChoiceChip(
                                    label: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.remove,
                                          size: 18,
                                          color: !_isAdding ? Colors.white : Colors.red,
                                        ),
                                        const SizedBox(width: 4),
                                        const Text('Kurangi Stock'),
                                      ],
                                    ),
                                    selected: !_isAdding,
                                    onSelected: (selected) {
                                      setState(() {
                                        _isAdding = false;
                                      });
                                    },
                                    selectedColor: Colors.red,
                                    labelStyle: TextStyle(
                                      color: !_isAdding ? Colors.white : Colors.red,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: ChoiceChip(
                                    label: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.add,
                                          size: 18,
                                          color: _isAdding ? Colors.white : Colors.green,
                                        ),
                                        const SizedBox(width: 4),
                                        const Text('Tambah Stock'),
                                      ],
                                    ),
                                    selected: _isAdding,
                                    onSelected: (selected) {
                                      setState(() {
                                        _isAdding = true;
                                      });
                                    },
                                    selectedColor: Colors.green,
                                    labelStyle: TextStyle(
                                      color: _isAdding ? Colors.white : Colors.green,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ChoiceChip(
                                    label: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.remove,
                                          size: 18,
                                          color: !_isAdding ? Colors.white : Colors.red,
                                        ),
                                        const SizedBox(width: 4),
                                        const Text('Kurangi Stock'),
                                      ],
                                    ),
                                    selected: !_isAdding,
                                    onSelected: (selected) {
                                      setState(() {
                                        _isAdding = false;
                                      });
                                    },
                                    selectedColor: Colors.red,
                                    labelStyle: TextStyle(
                                      color: !_isAdding ? Colors.white : Colors.red,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                      const SizedBox(height: 16),
                      
                      // Quantity Input
                      TextFormField(
                        controller: _quantityController,
                        decoration: InputDecoration(
                          labelText: 'Jumlah *',
                          border: const OutlineInputBorder(),
                          suffixText: widget.product.unit,
                          prefixIcon: Icon(
                            _isAdding ? Icons.add : Icons.remove,
                            color: _isAdding ? Colors.green : Colors.red,
                          ),
                        ),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                        ],
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Jumlah harus diisi';
                          }
                          final quantity = double.tryParse(value);
                          if (quantity == null || quantity <= 0) {
                            return 'Jumlah harus lebih dari 0';
                          }
                          if (!_isAdding && quantity > widget.product.quantity) {
                            return 'Jumlah tidak boleh lebih dari stock saat ini';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      
                      // Notes
                      TextFormField(
                        controller: _notesController,
                        decoration: const InputDecoration(
                          labelText: 'Catatan',
                          border: OutlineInputBorder(),
                          hintText: 'Alasan adjustment (opsional)',
                        ),
                        maxLines: isSmallScreen ? 2 : 3,
                      ),
                      SizedBox(height: isSmallScreen ? 16 : 24),
                      
                      // Preview
                      if (_quantityController.text.isNotEmpty) ...[
                        Container(
                          padding: EdgeInsets.all(isSmallScreen ? 10 : 12),
                          decoration: BoxDecoration(
                            color: (_isAdding ? Colors.green : Colors.red).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: (_isAdding ? Colors.green : Colors.red).withValues(alpha: 0.3),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Stock setelah adjustment:',
                                style: TextStyle(
                                  fontSize: isSmallScreen ? 11 : 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${widget.product.quantity} ${_isAdding ? '+' : '-'} ${_quantityController.text} = ${widget.product.quantity + (_isAdding ? 1 : -1) * (double.tryParse(_quantityController.text) ?? 0)} ${widget.product.unit}',
                                style: TextStyle(
                                  fontSize: isSmallScreen ? 13 : 14,
                                  fontWeight: FontWeight.bold,
                                  color: _isAdding ? Colors.green : Colors.red,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            // Footer with buttons
            Container(
              padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                border: Border(
                  top: BorderSide(color: Colors.grey[300]!),
                ),
              ),
              child: isSmallScreen
                  ? Column(
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _isAdding ? Colors.green : Colors.red,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: Text(_isAdding ? 'Tambah Stock' : 'Kurangi Stock'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Batal'),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Batal'),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: _submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isAdding ? Colors.green : Colors.red,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                          ),
                          child: Text(_isAdding ? 'Tambah Stock' : 'Kurangi Stock'),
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
