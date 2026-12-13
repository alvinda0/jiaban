import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/printer/printer_config.dart';

class PrinterRepository {
  static const String _printersKey = 'printers';
  static const String _bluetoothPrintersKey = 'bluetooth_printers';

  // Get semua printer LAN
  Future<List<PrinterConfig>> getPrinters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final printersJson = prefs.getString(_printersKey);

      if (printersJson == null || printersJson.isEmpty) {
        return [];
      }

      final List<dynamic> decoded = json.decode(printersJson);
      return decoded
          .map((json) => PrinterConfig.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw Exception('Failed to load printers: $e');
    }
  }

  // Get semua printer Bluetooth
  Future<List<Map<String, dynamic>>> getBluetoothPrinters() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final printersJson = prefs.getString(_bluetoothPrintersKey);

      if (printersJson == null || printersJson.isEmpty) {
        return [];
      }

      final List<dynamic> decoded = json.decode(printersJson);
      return decoded.cast<Map<String, dynamic>>();
    } catch (e) {
      throw Exception('Failed to load Bluetooth printers: $e');
    }
  }

  // Get printer berdasarkan ID
  Future<PrinterConfig?> getPrinterById(String id) async {
    final printers = await getPrinters();
    try {
      return printers.firstWhere((p) => p.id == id);
    } catch (e) {
      return null;
    }
  }

  // Get printer kasir (cek LAN dulu, kalau tidak ada cek Bluetooth)
  Future<dynamic> getCashierPrinter() async {
    // Try LAN first
    final lanPrinters = await getPrinters();
    try {
      final lanPrinter = lanPrinters.firstWhere(
        (p) => p.type == 'cashier' && p.isEnabled,
      );
      return lanPrinter;
    } catch (e) {
      // If no LAN printer, try Bluetooth
      final btPrinters = await getBluetoothPrinters();
      try {
        return btPrinters.firstWhere(
          (p) =>
              p['type'] == 'cashier' &&
              (p['isEnabled'] == true || p['isEnabled'] == 1),
        );
      } catch (e2) {
        return null;
      }
    }
  }

  // Get printer kitchen berdasarkan category ID (cek LAN dulu, kalau tidak ada cek Bluetooth)
  Future<dynamic> getKitchenPrinterByCategory(String categoryId) async {
    // Try LAN first
    final lanPrinters = await getPrinters();
    try {
      return lanPrinters.firstWhere(
        (p) => p.type == 'kitchen' && p.categoryId == categoryId && p.isEnabled,
      );
    } catch (e) {
      // If no LAN printer, try Bluetooth
      final btPrinters = await getBluetoothPrinters();
      try {
        return btPrinters.firstWhere(
          (p) =>
              p['type'] == 'kitchen' &&
              p['categoryId'] == categoryId &&
              (p['isEnabled'] == true || p['isEnabled'] == 1),
        );
      } catch (e2) {
        return null;
      }
    }
  }

  // Get semua printer kitchen yang aktif (LAN + Bluetooth)
  Future<List<dynamic>> getActiveKitchenPrinters() async {
    final List<dynamic> allPrinters = [];

    // Get LAN printers
    final lanPrinters = await getPrinters();
    allPrinters.addAll(
      lanPrinters.where((p) => p.type == 'kitchen' && p.isEnabled),
    );

    // Get Bluetooth printers
    final btPrinters = await getBluetoothPrinters();
    allPrinters.addAll(
      btPrinters.where(
        (p) =>
            p['type'] == 'kitchen' &&
            (p['isEnabled'] == true || p['isEnabled'] == 1),
      ),
    );

    return allPrinters;
  }

  // Save printer
  Future<void> savePrinter(PrinterConfig printer) async {
    final printers = await getPrinters();

    // Cek apakah printer sudah ada
    final index = printers.indexWhere((p) => p.id == printer.id);

    if (index >= 0) {
      // Update existing printer
      printers[index] = printer;
    } else {
      // Add new printer
      printers.add(printer);
    }

    await _savePrinters(printers);
  }

  // Update printer
  Future<void> updatePrinter(PrinterConfig printer) async {
    await savePrinter(printer); // Same logic as save
  }

  // Delete printer
  Future<void> deletePrinter(String id) async {
    final printers = await getPrinters();
    printers.removeWhere((p) => p.id == id);
    await _savePrinters(printers);
  }

  // Save all printers to SharedPreferences
  Future<void> _savePrinters(List<PrinterConfig> printers) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final printersJson = json.encode(
        printers.map((p) => p.toJson()).toList(),
      );
      await prefs.setString(_printersKey, printersJson);
    } catch (e) {
      throw Exception('Failed to save printers: $e');
    }
  }

  // Toggle printer enabled/disabled
  Future<void> togglePrinterStatus(String id) async {
    final printers = await getPrinters();
    final index = printers.indexWhere((p) => p.id == id);

    if (index >= 0) {
      printers[index] = printers[index].copyWith(
        isEnabled: !printers[index].isEnabled,
      );
      await _savePrinters(printers);
    }
  }

  // Clear all printers
  Future<void> clearAllPrinters() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_printersKey);
    await prefs.remove(_bluetoothPrintersKey);
  }

  // Check if printer is Bluetooth
  static bool isBluetoothPrinter(dynamic printer) {
    if (printer is Map) {
      return printer.containsKey('address') && !printer.containsKey('ip');
    }
    return false;
  }

  // Get printer address (IP:Port for LAN, Address for Bluetooth)
  static String? getPrinterAddress(dynamic printer) {
    if (printer is PrinterConfig) {
      return '${printer.ip}:${printer.port}';
    } else if (printer is Map) {
      return printer['address'] as String?;
    }
    return null;
  }
}
