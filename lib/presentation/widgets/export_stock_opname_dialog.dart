import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ExportStockOpnameDialog extends StatefulWidget {
  final Function(String? startDate, String? endDate) onExport;

  const ExportStockOpnameDialog({
    super.key,
    required this.onExport,
  });

  @override
  State<ExportStockOpnameDialog> createState() => _ExportStockOpnameDialogState();
}

class _ExportStockOpnameDialogState extends State<ExportStockOpnameDialog> {
  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();
  
  DateTime? _startDate;
  DateTime? _endDate;
  bool _isExporting = false;

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isStartDate ? (_startDate ?? DateTime.now()) : (_endDate ?? DateTime.now()),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    
    if (picked != null) {
      setState(() {
        if (isStartDate) {
          _startDate = picked;
          _startDateController.text = DateFormat('yyyy-MM-dd').format(picked);
        } else {
          _endDate = picked;
          _endDateController.text = DateFormat('yyyy-MM-dd').format(picked);
        }
      });
    }
  }

  void _clearDates() {
    setState(() {
      _startDate = null;
      _endDate = null;
      _startDateController.clear();
      _endDateController.clear();
    });
  }

  void _export() {
    setState(() => _isExporting = true);
    
    final startDate = _startDate != null ? DateFormat('yyyy-MM-dd').format(_startDate!) : null;
    final endDate = _endDate != null ? DateFormat('yyyy-MM-dd').format(_endDate!) : null;
    
    widget.onExport(startDate, endDate);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Export Stock Opname'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pilih rentang tanggal untuk export data stock opname. Kosongkan untuk export semua data.',
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _startDateController,
              decoration: InputDecoration(
                labelText: 'Tanggal Mulai (Opsional)',
                prefixIcon: const Icon(Icons.calendar_today),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                suffixIcon: _startDate != null
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          setState(() {
                            _startDate = null;
                            _startDateController.clear();
                          });
                        },
                      )
                    : null,
              ),
              readOnly: true,
              onTap: () => _selectDate(context, true),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _endDateController,
              decoration: InputDecoration(
                labelText: 'Tanggal Akhir (Opsional)',
                prefixIcon: const Icon(Icons.calendar_today),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                suffixIcon: _endDate != null
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          setState(() {
                            _endDate = null;
                            _endDateController.clear();
                          });
                        },
                      )
                    : null,
              ),
              readOnly: true,
              onTap: () => _selectDate(context, false),
            ),
            if (_startDate != null || _endDate != null) ...[
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: _clearDates,
                icon: const Icon(Icons.clear_all, size: 18),
                label: const Text('Hapus Semua Filter'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.orange,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isExporting ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton.icon(
          onPressed: _isExporting ? null : _export,
          icon: _isExporting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.download),
          label: Text(_isExporting ? 'Mengunduh...' : 'Download'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
