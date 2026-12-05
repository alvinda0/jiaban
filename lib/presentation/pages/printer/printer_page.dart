import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:convert';
import 'dart:io';

import '../../bloc/category/category_bloc.dart';
import '../../bloc/category/category_event.dart';
import '../../bloc/category/category_state.dart';
import '../../../data/models/category/category_model.dart';

class PrinterPage extends StatefulWidget {
  const PrinterPage({Key? key}) : super(key: key);

  @override
  State<PrinterPage> createState() => _PrinterPageState();
}

class _PrinterPageState extends State<PrinterPage> {
  final _paperWidthController = TextEditingController(text: '80');
  final _printerNameController = TextEditingController();
  final _manualIpController = TextEditingController();
  final _manualPortController = TextEditingController(text: '9100');

  bool _isScanning = false;
  List<Map<String, dynamic>> _savedPrinters = [];
  List<CategoryModel> _categories = [];
  List<Map<String, String>> _discoveredPrinters = [];

  String _printerType = 'cashier';
  String? _selectedCategoryId;
  String _inputMode = 'scan'; // 'scan' or 'manual'

  @override
  void initState() {
    super.initState();
    _loadPrinters();
    _loadCategories();
  }

  @override
  void dispose() {
    _paperWidthController.dispose();
    _printerNameController.dispose();
    _manualIpController.dispose();
    _manualPortController.dispose();
    super.dispose();
  }

  void _loadCategories() {
    context.read<CategoryBloc>().add(LoadCategories());
  }

  Future<void> _loadPrinters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final printersJson = prefs.getString('printers');

      if (printersJson != null) {
        final List<dynamic> decoded = json.decode(printersJson);
        setState(() {
          _savedPrinters = decoded.cast<Map<String, dynamic>>();
        });
      }
    } catch (e) {
      debugPrint('Error loading printers: $e');
    }
  }

  Future<void> _savePrintersToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final printersJson = json.encode(_savedPrinters);
      await prefs.setString('printers', printersJson);
    } catch (e) {
      debugPrint('Error saving printers: $e');
    }
  }

  Future<void> _scanPrinters() async {
    setState(() => _isScanning = true);
    if (!mounted) return;

    try {
      final String networkPrefix = await _getNetworkPrefix();

      if (networkPrefix.isEmpty) {
        throw Exception('Tidak bisa mendapatkan IP lokal device');
      }

      const int concurrentLimit = 20;
      const int printerPort = 9100;

      final List<Map<String, String>> foundPrinters = [];
      final List<String> ipList = [];

      for (int i = 1; i <= 254; i++) {
        ipList.add('$networkPrefix$i');
      }

      for (int i = 0; i < ipList.length; i += concurrentLimit) {
        if (!mounted) return;

        final batch = ipList.sublist(
          i,
          i + concurrentLimit > ipList.length
              ? ipList.length
              : i + concurrentLimit,
        );

        final futures = batch.map((ip) => _checkPrinterAtIP(ip, printerPort));
        final results = await Future.wait(futures);

        for (final result in results) {
          if (result != null) {
            foundPrinters.add(result);
          }
        }

        if (mounted) {
          _discoveredPrinters = foundPrinters;
          // Don't call onStateChange here - will cause setState on disposed dialog
        }
      }

      if (mounted) {
        if (foundPrinters.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tidak ada printer ditemukan'),
              backgroundColor: Colors.orange,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Ditemukan ${foundPrinters.length} printer'),
              backgroundColor: Colors.green,
            ),
          );
        }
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
      // Don't call onStateChange in finally - it will setState on disposed dialog
      if (mounted) {
        setState(() => _isScanning = false);
      }
    }
  }

  Future<String> _getNetworkPrefix() async {
    try {
      final interfaces = await NetworkInterface.list();

      for (var interface in interfaces) {
        for (var addr in interface.addresses) {
          if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
            final parts = addr.address.split('.');
            if (parts.length == 4) {
              return '${parts[0]}.${parts[1]}.${parts[2]}.';
            }
          }
        }
      }

      return '192.168.1.';
    } catch (e) {
      debugPrint('Error getting network prefix: $e');
      return '192.168.1.';
    }
  }

  Future<Map<String, String>?> _checkPrinterAtIP(String ip, int port) async {
    try {
      final socket = await Socket.connect(
        ip,
        port,
        timeout: const Duration(milliseconds: 800),
      );

      await socket.close();

      return {'ip': ip, 'port': port.toString(), 'name': 'Printer di $ip'};
    } catch (e) {
      return null;
    }
  }

  Future<void> _testPrint(String ip, String port) async {
    // Validasi input
    if (ip.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Masukkan IP address terlebih dahulu'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (port.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Masukkan port terlebih dahulu'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    try {
      // Parse port, kalau error gunakan default 9100
      int parsedPort = 9100;
      try {
        parsedPort = int.parse(port);
      } catch (e) {
        debugPrint('Port invalid, using default 9100');
        parsedPort = 9100;
      }

      // Try multiple ports: start with provided, then try common printer ports
      final List<int> portsToTry = [
        parsedPort,
        9100, // Most common thermal printer port
        515, // LPR (Line Printer Remote)
        631, // IPP (Internet Printing Protocol)
        80, // HTTP
        8080, // HTTP alternative
        9000, // Alternative thermal printer port
      ];

      bool printed = false;
      String lastError = '';
      int successPort = 0;

      for (final tryPort in portsToTry) {
        Socket? socket;
        try {
          debugPrint('🧪 Trying to connect to $ip:$tryPort');

          socket = await Socket.connect(
            ip,
            tryPort,
            timeout: const Duration(milliseconds: 2000),
          );

          // ✅ PLAIN TEXT ONLY - No ESC/POS commands (this printer doesn't support them)
          final bytes = <int>[];

          // Print text with CR+LF (some printers require carriage return)
          final now = DateTime.now().toString().split('.')[0];
          final text = 'TEST PRINT\r\n$now\r\n';
          bytes.addAll(text.codeUnits);

          // Add extra line feeds (CR+LF) for spacing
          for (int i = 0; i < 10; i++) {
            bytes.add(0x0D); // CR
            bytes.add(0x0A); // LF
          }

          // Add form feed to trigger actual print
          bytes.add(0x0C); // FF (Form Feed) - tells printer to output buffer

          // Add more line feeds after form feed
          for (int i = 0; i < 5; i++) {
            bytes.add(0x0D); // CR
            bytes.add(0x0A); // LF
          }

          // Add paper cut command
          bytes.addAll([0x1D, 0x56, 0x00]); // GS V 0 - full cut

          debugPrint(
            '📤 Sending ${bytes.length} bytes to port $tryPort (CR+LF + Form Feed + Cut)...',
          );
          debugPrint(
            '📤 Content: TEST PRINT + timestamp + 10x CR+LF + FF + 5x CR+LF + CUT',
          );
          socket.add(bytes);
          await socket.flush();

          // Wait for printer to process
          await Future.delayed(const Duration(milliseconds: 1000));

          // Try to close properly
          try {
            await socket.close();
          } catch (_) {}

          debugPrint('✅ Successfully connected and sent to $ip:$tryPort');
          printed = true;
          successPort = tryPort;
          break;
        } catch (e) {
          lastError = e.toString();
          debugPrint('❌ Port $tryPort failed: $lastError');
          try {
            socket?.destroy();
          } catch (_) {}
          continue;
        }
      }

      if (mounted) {
        if (printed) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '✅ Test print berhasil dikirim ke port $successPort!\n'
                'Gunakan port ini untuk printer Anda.',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '❌ Printer tidak respond di ports manapun.\n'
                'Pastikan printer ON dan IP benar.\n'
                'Last error: $lastError',
              ),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        }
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
        'ip': printer['ip'],
        'port': printer['port'],
        'paperWidth': _paperWidthController.text,
        'type': _printerType,
        'categoryId': _selectedCategoryId,
        'categoryName': categoryName,
        'isEnabled': true,
      });

      _discoveredPrinters.clear();
      _paperWidthController.text = '80';
      _printerType = 'cashier';
      _selectedCategoryId = null;
      _printerNameController.clear();
    });

    _savePrintersToStorage();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Printer berhasil ditambahkan!'),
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
    _discoveredPrinters.clear();
    _printerType = 'cashier';
    _selectedCategoryId = null;
    _paperWidthController.text = '80';
    _printerNameController.clear();
    _manualIpController.clear();
    _manualPortController.text = '9100';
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
                      'Tambah Printer',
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
                                // Filter hanya top-level categories (tanpa parent/sub-kategori)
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
                                      // Auto-generate printer name: "Printer Kitchen {CategoryName}"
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
                          // Show generated printer name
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
                              icon: Icon(Icons.search),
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
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _isScanning
                                  ? null
                                  : () async {
                                      setDialogState(() {
                                        _discoveredPrinters.clear();
                                      });
                                      await _scanPrinters();
                                      // After scan completes, rebuild dialog to show results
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
                                  : const Icon(Icons.search),
                              label: Text(
                                _isScanning
                                    ? 'Scanning...'
                                    : 'Scan Printer LAN',
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          if (_discoveredPrinters.isNotEmpty) ...[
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
                                    'Printer Ditemukan (${_discoveredPrinters.length})',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.blue.shade900,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  ...(_discoveredPrinters.map(
                                    (p) => Container(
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
                                              Icon(
                                                Icons.print,
                                                color: Colors.blue,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      p['name']?.toString() ??
                                                          'Printer',
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                    Text(
                                                      p['ip']?.toString() ??
                                                          'Unknown IP',
                                                      style: TextStyle(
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
                                                    final ip =
                                                        p['ip'] as String?;
                                                    final port =
                                                        p['port'] as String?;
                                                    if (ip != null &&
                                                        port != null) {
                                                      _testPrint(ip, port);
                                                    }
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
                                                    _selectAndSavePrinter(p);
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
                              child: CircularProgressIndicator(),
                            ),
                        ],

                        // Manual Mode
                        if (_inputMode == 'manual') ...[
                          TextFormField(
                            controller: _manualIpController,
                            decoration: const InputDecoration(
                              labelText: 'IP Address',
                              border: OutlineInputBorder(),
                              hintText: '192.168.1.100',
                            ),
                            keyboardType: TextInputType.number,
                            onChanged: (_) {
                              setDialogState(() {});
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _manualPortController,
                            decoration: const InputDecoration(
                              labelText: 'Port',
                              border: OutlineInputBorder(),
                              hintText: '9100',
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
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
                                    _manualIpController.text,
                                    _manualPortController.text,
                                  ),
                                  icon: const Icon(Icons.print),
                                  label: const Text('Test Print'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: _manualIpController.text.isEmpty
                                      ? null
                                      : () {
                                          _selectAndSavePrinter({
                                            'ip': _manualIpController.text,
                                            'port': _manualPortController.text,
                                            'name':
                                                _printerNameController
                                                    .text
                                                    .isNotEmpty
                                                ? _printerNameController.text
                                                : 'Printer di ${_manualIpController.text}',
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
      appBar: AppBar(title: const Text('Pengaturan Printer LAN')),
      body: _savedPrinters.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.print_disabled,
                    size: 100,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Belum ada printer',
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
            Text('IP: ${p['ip']}:${p['port']}'),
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
              onPressed: () => _testPrint(p['ip'], p['port']),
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
