import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/printer/printer_config.dart';

class PrinterRepository {
  static const String _printersKey = 'printers';

  // Get semua printer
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

  // Get printer berdasarkan ID
  Future<PrinterConfig?> getPrinterById(String id) async {
    final printers = await getPrinters();
    try {
      return printers.firstWhere((p) => p.id == id);
    } catch (e) {
      return null;
    }
  }

  // Get printer kasir
  Future<PrinterConfig?> getCashierPrinter() async {
    final printers = await getPrinters();
    try {
      return printers.firstWhere((p) => p.type == 'cashier' && p.isEnabled);
    } catch (e) {
      return null;
    }
  }

  // Get printer kitchen berdasarkan category ID
  Future<PrinterConfig?> getKitchenPrinterByCategory(String categoryId) async {
    final printers = await getPrinters();
    try {
      return printers.firstWhere(
        (p) =>
            p.type == 'kitchen' &&
            p.categoryId == categoryId &&
            p.isEnabled,
      );
    } catch (e) {
      return null;
    }
  }

  // Get semua printer kitchen yang aktif
  Future<List<PrinterConfig>> getActiveKitchenPrinters() async {
    final printers = await getPrinters();
    return printers
        .where((p) => p.type == 'kitchen' && p.isEnabled)
        .toList();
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
  }
}
