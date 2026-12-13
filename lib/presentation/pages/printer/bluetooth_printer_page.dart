import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:convert';

import '../../bloc/category/category_bloc.dart';
import '../../bloc/category/category_event.dart';
import '../../bloc/category/category_state.dart';
import '../../../data/models/category/category_model.dart';

class BluetoothPrinterPage extends StatefulWidget {
  const BluetoothPrinterPage({Key? key}) : super(key: key);

  @override
  State<BluetoothPrinterPage> createState() => _BluetoothPrinterPageState();
}

class _BluetoothPrinterPageState extends State<BluetoothPrinterPage> {
  static const platform = MethodChannel('com.example.jiaban/bluetooth');

  final _paperWidthController = TextEditingController(text: '80');
  final _printerNameController = TextEditingController();
  final _deviceAddressController = TextEditingController();

  bool _isScanning = false;
  bool _isBluetoothOn = false;
  List<Map<String, dynamic>> _savedPrinters = [];
  List<CategoryModel> _categories = [];
  List<Map<String, String>> _discoveredDevices = [];

  String _printerType = 'cashier';
  String? _selectedCategoryId;
  String _inputMode = 'scan';

  @override
  void initState() {
    super.initState();
    _loadPrinters();
    _loadCategories();
    _checkBluetoothStatus();
  }

  @override
  void dispose() {
    _paperWidthController.dispose();
    _printerNameController.dispose();
    _deviceAddressController.dispose();
    super.dispose();
  }

  Future<void> _checkBluetoothStatus() async {
    try {
      final bool isEnabled = await platform.invokeMethod('isBluetoothEnabled');
      setState(() {
        _isBluetoothOn = isEnabled;
      });
    } catch (e) {
      debugPrint('Error checking Bluetooth status: $e');
    }
  }

  void _loadCategories() {
    context.read<CategoryBloc>().add(LoadCategories());
  }

  Future<void> _loadPrinters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final printersJson = prefs.getString('bluetooth_printers');

      if (printersJson != null) {
        final List<dynamic> decoded = json.decode(printersJson);
        setState(() {
          _savedPrinters = decoded.cast<Map<String, dynamic>>();
        });
      }
    } catch (e) {
      debugPrint('Error loading bluetooth printers: $e');
    }
  }

  Future<void> _savePrintersToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final printersJson = json.encode(_savedPrinters);
      await prefs.setString('bluetooth_printers', printersJson);
    } catch (e) {
      debugPrint('Error saving bluetooth printers: $e');
    }
  }

  Future<void> _scanBluetoothPrinters() async {
    setState(() {
      _isScanning = true;
      _discoveredDevices.clear();
    });

    try {
      // Check if Bluetooth is enabled
      final bool isEnabled = await platform.invokeMethod('isBluetoothEnabled');

      if (!isEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Bluetooth tidak aktif. Silakan aktifkan Bluetooth dari pengaturan HP.',
              ),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
        return;
      }

      // Get bonded (paired) devices
      final List<dynamic> devices = await platform.invokeMethod(
        'getBondedDevices',
      );

      if (mounted) {
        setState(() {
          _discoveredDevices = devices
              .map(
                (device) => {
                  'name': device['name'].toString(),
                  'address': device['address'].toString(),
                },
              )
              .toList();
        });

        if (_discoveredDevices.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Tidak ada perangkat Bluetooth yang dipasangkan.\n'
                'Silakan pair printer dari pengaturan Bluetooth HP Anda.',
              ),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 4),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Ditemukan ${_discoveredDevices.length} perangkat Bluetooth',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } on PlatformException catch (e) {
      if (mounted) {
        String errorMsg = 'Error: ${e.message}';
        if (e.code == 'PERMISSION_DENIED') {
          errorMsg = 'Izin Bluetooth diperlukan. Silakan berikan izin dari pengaturan aplikasi.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  Future<void> _testPrint(String address, String? deviceName) async {
    if (address.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Address Bluetooth tidak valid'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    try {
      // Show loading
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(Colors.white),
                  ),
                ),
                SizedBox(width: 16),
                Text('Mengirim test print...'),
              ],
            ),
            duration: Duration(seconds: 10),
          ),
        );
      }

      final bool success = await platform.invokeMethod('printTest', {
        'address': address,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();

        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Test print berhasil dikirim!'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } on PlatformException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();

        String errorMsg = 'Error: ${e.message}';
        if (e.code == 'CONNECTION_ERROR') {
          errorMsg = 'Koneksi gagal. Pastikan printer dalam jangkauan dan tidak terhubung ke perangkat lain.';
        } else if (e.code == 'PERMISSION_DENIED') {
          errorMsg = 'Izin Bluetooth diperlukan untuk mencetak.';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _selectAndSavePrinter(Map<String, String> printer) {
    if (_printerType == 'cashier') {
      final hasCashierPrinter = _savedPrinters.any(
        (p) => p['type'] == 'cashier',
      );
      if (hasCashierPrinter) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sudah ada printer kasir.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    }

    if (_printerType == 'chacker') {
      final hasChackerPrinter = _savedPrinters.any(
        (p) => p['type'] == 'chacker',
      );
      if (hasChackerPrinter) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sudah ada printer chacker.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    }

    if (_printerType == 'kitchen') {
      if (_selectedCategoryId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pilih kategori terlebih dahulu'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      final hasCategoryPrinter = _savedPrinters.any(
        (p) => p['type'] == 'kitchen' && p['categoryId'] == _selectedCategoryId,
      );
      if (hasCategoryPrinter) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sudah ada printer untuk kategori ini.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    }

    final categoryName = _selectedCategoryId != null
        ? _categories.firstWhere((c) => c.id == _selectedCategoryId).name
        : null;

    setState(() {
      _savedPrinters.add({
        'id': DateTime.now().millisecondsSinceEpoch.toString(),
        'name': _printerNameController.text.isNotEmpty
            ? _printerNameController.text
            : printer['name'],
        'address': printer['address'],
        'paperWidth': _paperWidthController.text,
        'type': _printerType,
        'categoryId': _selectedCategoryId,
        'categoryName': categoryName,
        'isEnabled': true,
      });

      _discoveredDevices.clear();
      _paperWidthController.text = '80';
      _printerType = 'cashier';
      _selectedCategoryId = null;
      _printerNameController.clear();
    });

    _savePrintersToStorage();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Printer Bluetooth berhasil ditambahkan!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  void _deletePrinter(String id) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Printer'),
        content: const Text('Apakah Anda yakin?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _savedPrinters.removeWhere((p) => p['id'] == id);
              });
              _savePrintersToStorage();
              Navigator.of(context).pop();
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  void _showScanDialog() {
    _discoveredDevices.clear();
    _printerType = 'cashier';
    _selectedCategoryId = null;
    _paperWidthController.text = '80';
    _printerNameController.clear();
    _deviceAddressController.clear();
    _inputMode = 'scan';

    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: SizedBox(
          width: 600,
          height: 800,
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Tambah Printer Bluetooth',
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
              ),

              // Content (scrollable)
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: StatefulBuilder(
                    builder: (context, setDialogState) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tipe Printer',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'cashier',
                              label: Text('Kasir'),
                              icon: Icon(Icons.point_of_sale),
                            ),
                            ButtonSegment(
                              value: 'chacker',
                              label: Text('Chacker'),
                              icon: Icon(Icons.checklist),
                            ),
                            ButtonSegment(
                              value: 'kitchen',
                              label: Text('Kitchen'),
                              icon: Icon(Icons.restaurant),
                            ),
                          ],
                          selected: {_printerType},
                          onSelectionChanged: (v) {
                            setDialogState(() {
                              _printerType = v.first;
                            });
                          },
                        ),
                        const SizedBox(height: 16),

                        if (_printerType == 'kitchen') ...[
                          BlocBuilder<CategoryBloc, CategoryState>(
                            builder: (context, state) {
                              if (state is CategoryLoaded) {
                                _categories = state.categories;
                                final topLevelCategories = state.categories
                                    .where(
                                      (c) =>
                                          c.parentId == null ||
                                          c.parentId == '',
                                    )
                                    .toList();

                                return DropdownButtonFormField<String>(
                                  value: _selectedCategoryId,
                                  decoration: const InputDecoration(
                                    labelText: 'Kategori',
                                    border: OutlineInputBorder(),
                                  ),
                                  items: topLevelCategories
                                      .map(
                                        (c) => DropdownMenuItem(
                                          value: c.id,
                                          child: Text(c.name),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    setDialogState(() {
                                      _selectedCategoryId = v;
                                      if (v != null) {
                                        final category = topLevelCategories
                                            .firstWhere((c) => c.id == v);
                                        _printerNameController.text =
                                            'Printer Kitchen ${category.name}';
                                      }
                                    });
                                  },
                                );
                              }
                              return const CircularProgressIndicator();
                            },
                          ),
                          const SizedBox(height: 16),
                          if (_printerNameController.text.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: Colors.green.shade200,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    color: Colors.green.shade600,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Nama Printer:',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey,
                                          ),
                                        ),
                                        Text(
                                          _printerNameController.text,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 16),
                        ],

                        TextFormField(
                          controller: _paperWidthController,
                          decoration: const InputDecoration(
                            labelText: 'Lebar Kertas (mm)',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                        ),
                        const SizedBox(height: 24),

                        // Input Mode Toggle
                        const Text(
                          'Cara Input',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          segments: const [
                            ButtonSegment(
                              value: 'scan',
                              label: Text('Scan Otomatis'),
                              icon: Icon(Icons.bluetooth_searching),
                            ),
                            ButtonSegment(
                              value: 'manual',
                              label: Text('Input Manual'),
                              icon: Icon(Icons.edit),
                            ),
                          ],
                          selected: {_inputMode},
                          onSelectionChanged: (v) {
                            setDialogState(() {
                              _inputMode = v.first;
                            });
                          },
                        ),
                        const SizedBox(height: 24),

                        // Scan Mode
                        if (_inputMode == 'scan') ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue.shade200),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Colors.blue.shade700,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Pastikan printer sudah dipasangkan (paired) di pengaturan Bluetooth HP',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.blue.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _isScanning
                                  ? null
                                  : () async {
                                      setDialogState(() {
                                        _discoveredDevices.clear();
                                      });
                                      await _scanBluetoothPrinters();
                                      if (mounted &&
                                          Navigator.of(context).canPop()) {
                                        setDialogState(() {});
                                      }
                                    },
                              icon: _isScanning
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation(
                                          Colors.white,
                                        ),
                                      ),
                                    )
                                  : const Icon(Icons.bluetooth_searching),
                              label: Text(
                                _isScanning
                                    ? 'Scanning...'
                                    : 'Scan Perangkat Paired',
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          if (_discoveredDevices.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.blue.shade200),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Perangkat Ditemukan (${_discoveredDevices.length})',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue.shade900,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  ...(_discoveredDevices.map(
                                    (device) => Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: Colors.blue.shade100,
                                        ),
                                      ),
                                      child: Column(
                                        children: [
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.bluetooth,
                                                color: Colors.blue,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      device['name'] ??
                                                          'Unknown Printer',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                    Text(
                                                      device['address'] ??
                                                          'Unknown Address',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        color: Colors.grey,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: OutlinedButton.icon(
                                                  onPressed: () {
                                                    _testPrint(
                                                      device['address']!,
                                                      device['name'],
                                                    );
                                                  },
                                                  icon: const Icon(
                                                    Icons.print,
                                                    size: 16,
                                                  ),
                                                  label: const Text('Test'),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: ElevatedButton.icon(
                                                  onPressed: () {
                                                    _selectAndSavePrinter(
                                                      device,
                                                    );
                                                    Navigator.pop(context);
                                                  },
                                                  icon: const Icon(
                                                    Icons.check,
                                                    size: 16,
                                                  ),
                                                  label: const Text('Pilih'),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  )),
                                ],
                              ),
                            ),
                          ],
                          if (_isScanning)
                            const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                        ],

                        // Manual Mode
                        if (_inputMode == 'manual') ...[
                          TextFormField(
                            controller: _deviceAddressController,
                            decoration: const InputDecoration(
                              labelText: 'Bluetooth Address',
                              border: OutlineInputBorder(),
                              hintText: '00:11:22:33:44:55',
                              helperText: 'Lihat di pengaturan Bluetooth HP',
                            ),
                            onChanged: (_) {
                              setDialogState(() {});
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _printerNameController,
                            decoration: const InputDecoration(
                              labelText: 'Nama Printer (Opsional)',
                              border: OutlineInputBorder(),
                              hintText: 'Printer Kasir 1',
                            ),
                            onChanged: (_) {
                              setDialogState(() {});
                            },
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => _testPrint(
                                    _deviceAddressController.text,
                                    _printerNameController.text,
                                  ),
                                  icon: const Icon(Icons.print),
                                  label: const Text('Test Print'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed:
                                      _deviceAddressController.text.isEmpty
                                      ? null
                                      : () {
                                          _selectAndSavePrinter({
                                            'address':
                                                _deviceAddressController.text,
                                            'name':
                                                _printerNameController
                                                    .text
                                                    .isNotEmpty
                                                ? _printerNameController.text
                                                : 'BT Printer ${_deviceAddressController.text}',
                                          });
                                          Navigator.pop(context);
                                        },
                                  icon: const Icon(Icons.check),
                                  label: const Text('Simpan'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Printer Bluetooth'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                Icon(
                  _isBluetoothOn ? Icons.bluetooth : Icons.bluetooth_disabled,
                  color: _isBluetoothOn ? Colors.blue : Colors.grey,
                ),
                const SizedBox(width: 8),
                Text(
                  _isBluetoothOn ? 'ON' : 'OFF',
                  style: TextStyle(
                    color: _isBluetoothOn ? Colors.blue : Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: _savedPrinters.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.bluetooth_disabled,
                    size: 100,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Belum ada printer Bluetooth',
                    style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Printer Kasir',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _savedPrinters.any((p) => p['type'] == 'cashier')
                        ? Colors.black
                        : Colors.grey,
                  ),
                ),
                const SizedBox(height: 8),
                ..._savedPrinters
                    .where((p) => p['type'] == 'cashier')
                    .map(_buildCard),
                const SizedBox(height: 24),
                Text(
                  'Printer Chacker',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _savedPrinters.any((p) => p['type'] == 'chacker')
                        ? Colors.black
                        : Colors.grey,
                  ),
                ),
                const SizedBox(height: 8),
                ..._savedPrinters
                    .where((p) => p['type'] == 'chacker')
                    .map(_buildCard),
                const SizedBox(height: 24),
                Text(
                  'Printer Kitchen',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _savedPrinters.any((p) => p['type'] == 'kitchen')
                        ? Colors.black
                        : Colors.grey,
                  ),
                ),
                const SizedBox(height: 8),
                ..._savedPrinters
                    .where((p) => p['type'] == 'kitchen')
                    .map(_buildCard),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showScanDialog,
        icon: const Icon(Icons.add),
        label: const Text('Tambah Printer'),
      ),
    );
  }

  Widget _buildCard(Map<String, dynamic> p) {
    final String printerType = p['type'] ?? 'cashier';
    Color bgColor;
    Color iconColor;
    IconData icon;

    if (printerType == 'cashier') {
      bgColor = Colors.blue.shade100;
      iconColor = Colors.blue;
      icon = Icons.point_of_sale;
    } else if (printerType == 'chacker') {
      bgColor = Colors.purple.shade100;
      iconColor = Colors.purple;
      icon = Icons.checklist;
    } else {
      // kitchen
      bgColor = Colors.green.shade100;
      iconColor = Colors.green;
      icon = Icons.restaurant;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: bgColor,
          child: Icon(icon, color: iconColor),
        ),
        title: Text(
          p['name'],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.bluetooth, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Address: ${p['address']}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            Text('Kertas: ${p['paperWidth']}mm'),
            if (printerType == 'kitchen' && p['categoryName'] != null)
              Text(
                'Kategori: ${p['categoryName']}',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.print),
              color: Colors.blue,
              onPressed: () => _testPrint(p['address'], p['name']),
            ),
            IconButton(
              icon: const Icon(Icons.delete),
              color: Colors.red,
              onPressed: () => _deletePrinter(p['id']),
            ),
          ],
        ),
        isThreeLine: true,
      ),
    );
  }
}
