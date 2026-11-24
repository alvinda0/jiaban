import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../data/models/inventory/inventory_model.dart';
import '../bloc/inventory/inventory_bloc.dart';
import '../bloc/inventory/inventory_event.dart';

class CreateStockOpnameDialog extends StatefulWidget {
  final List<InventoryModel> inventories;
  final VoidCallback onSuccess;

  const CreateStockOpnameDialog({
    super.key,
    required this.inventories,
    required this.onSuccess,
  });

  @override
  State<CreateStockOpnameDialog> createState() => _CreateStockOpnameDialogState();
}

class _CreateStockOpnameDialogState extends State<CreateStockOpnameDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _notesController = TextEditingController();
  final _dateController = TextEditingController();
  
  InventoryModel? _selectedInventory;
  DateTime? _selectedDate;
  bool _isLoading = false;

  @override
  void dispose() {
    _quantityController.dispose();
    _notesController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    if (!mounted) return;
    
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    
    if (picked != null && mounted) {
      final TimeOfDay? time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.now(),
      );
      
      if (time != null && mounted) {
        setState(() {
          _selectedDate = DateTime(
            picked.year,
            picked.month,
            picked.day,
            time.hour,
            time.minute,
          );
          _dateController.text = DateFormat('dd MMM yyyy, HH:mm').format(_selectedDate!);
        });
      }
    }
  }

  void _submit() async {
    if (_formKey.currentState!.validate()) {
      if (_selectedInventory == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pilih bahan terlebih dahulu')),
        );
        return;
      }

      setState(() => _isLoading = true);

      try {
        final quantity = num.parse(_quantityController.text);
        final notes = _notesController.text.trim();
        final date = _selectedDate?.toUtc().toIso8601String();

        context.read<InventoryBloc>().add(
          CreateStockOpname(
            inventoryId: _selectedInventory!.id,
            quantity: quantity,
            unit: _selectedInventory!.unit,
            notes: notes.isEmpty ? null : notes,
            date: date,
          ),
        );

        widget.onSuccess();
        if (mounted) {
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Catat Stock Opname'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<InventoryModel>(
                initialValue: _selectedInventory,
                decoration: const InputDecoration(
                  labelText: 'Pilih Bahan',
                  border: OutlineInputBorder(),
                ),
                items: widget.inventories.map((inventory) {
                  return DropdownMenuItem(
                    value: inventory,
                    child: Text('${inventory.name} (${inventory.sku})'),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() => _selectedInventory = value);
                },
                validator: (value) {
                  if (value == null) return 'Pilih bahan';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              if (_selectedInventory != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue[200]!),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Stok Saat Ini',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_selectedInventory!.quantity} ${_selectedInventory!.unit}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _quantityController,
                decoration: InputDecoration(
                  labelText: 'Jumlah Dihitung',
                  border: const OutlineInputBorder(),
                  suffixText: _selectedInventory?.unit ?? '',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Masukkan jumlah';
                  }
                  if (num.tryParse(value) == null) {
                    return 'Masukkan angka yang valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _dateController,
                decoration: const InputDecoration(
                  labelText: 'Tanggal & Waktu (Opsional)',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_today),
                  hintText: 'Kosongkan untuk waktu sekarang',
                ),
                readOnly: true,
                onTap: _selectDate,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Catatan (Opsional)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}
