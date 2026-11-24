import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../data/repositories/printer_repository.dart';
import '../../data/models/printer/printer_config.dart';
import 'chinese_text_to_image_service.dart';

/// Service untuk mengirim data ke printer LAN
/// Menggunakan socket connection ke printer thermal
class PrinterService {
  final PrinterRepository _printerRepository;

  PrinterService(this._printerRepository);

  /// Print struk kasir (untuk pembayaran) - dengan BuildContext untuk render Mandarin
  Future<bool> printCashierReceipt(
    String receiptData, {
    required BuildContext context,
  }) async {
    try {
      final printer = await _printerRepository.getCashierPrinter();
      
      if (printer == null) {
        throw Exception('Printer kasir tidak ditemukan atau tidak aktif');
      }

      return await _sendToPrinter(printer, receiptData, context: context);
    } catch (e) {
      throw Exception('Gagal mencetak struk kasir: $e');
    }
  }

  /// Print kitchen order berdasarkan kategori produk
  /// Digunakan saat ada order baru untuk dikirim ke kitchen/dapur
  Future<Map<String, bool>> printKitchenOrders(
    Map<String, String> ordersByCategory, {
    required BuildContext context,
  }) async {
    final results = <String, bool>{};

    for (var entry in ordersByCategory.entries) {
      final categoryId = entry.key;
      final orderData = entry.value;

      try {
        final printer = await _printerRepository.getKitchenPrinterByCategory(
          categoryId,
        );

        if (printer != null) {
          final success = await _sendToPrinter(
            printer,
            orderData,
            context: context,
          );
          results[categoryId] = success;
        } else {
          // Tidak ada printer untuk kategori ini, skip
          results[categoryId] = false;
        }
      } catch (e) {
        results[categoryId] = false;
      }
    }

    return results;
  }

  /// Send data ke printer via socket
  /// Handle teks Mandarin dengan konversi ke bitmap
  Future<bool> _sendToPrinter(
    PrinterConfig printer,
    String data, {
    required BuildContext context,
  }) async {
    Socket? socket;
    
    try {
      // Konversi teks ke bytes (handle Mandarin dengan context)
      final bytes = await _convertToPrinterBytes(data, context: context);

      // Koneksi ke printer via IP dan Port
      socket = await Socket.connect(
        printer.ip,
        int.parse(printer.port),
        timeout: const Duration(seconds: 5),
      );

      // Kirim data ke printer
      socket.add(bytes);
      await socket.flush();

      // Tutup koneksi
      await socket.close();

      return true;
    } catch (e) {
      throw Exception('Gagal mengirim ke printer ${printer.name}: $e');
    } finally {
      socket?.destroy();
    }
  }

  /// Convert text ke bytes untuk thermal printer
  /// Handle teks Mandarin dengan konversi ke bitmap image
  Future<Uint8List> _convertToPrinterBytes(
    String text, {
    required BuildContext context,
  }) async {
    // Gunakan new method yang handle character-by-character conversion
    final bytes = await ChineseTextToImageService.convertTextWithChineseToBytes(
      text,
      context: context,
    );
    return Uint8List.fromList(bytes);
  }

  /// Test koneksi printer
  Future<bool> testPrinterConnection(
    PrinterConfig printer, {
    required BuildContext context,
  }) async {
    Socket? socket;
    
    try {
      socket = await Socket.connect(
        printer.ip,
        int.parse(printer.port),
        timeout: const Duration(seconds: 5),
      );

      // Kirim test print
      const testData = '=== TEST PRINT ===\nPrinter Connected\n\n\n';
      final bytes = await _convertToPrinterBytes(testData, context: context);
      
      socket.add(bytes);
      await socket.flush();
      await socket.close();

      return true;
    } catch (e) {
      return false;
    } finally {
      socket?.destroy();
    }
  }

  /// Format struk kasir
  String formatCashierReceipt({
    required String storeName,
    required String orderNumber,
    required DateTime date,
    required List<Map<String, dynamic>> items,
    required double subtotal,
    required double tax,
    required double discount,
    required double total,
    required String paymentMethod,
  }) {
    final buffer = StringBuffer();
    
    // Header
    buffer.writeln('================================');
    buffer.writeln(storeName.toUpperCase().padLeft((32 + storeName.length) ~/ 2));
    buffer.writeln('================================');
    buffer.writeln('');
    buffer.writeln('Order: $orderNumber');
    buffer.writeln('Date : ${_formatDate(date)}');
    buffer.writeln('--------------------------------');
    buffer.writeln('');
    
    // Items
    for (var item in items) {
      final name = item['name'] as String;
      final qty = item['qty'] as int;
      final price = item['price'] as double;
      final subtotal = item['subtotal'] as double;
      
      buffer.writeln(name);
      buffer.writeln('  ${qty}x @ ${_formatCurrency(price)} = ${_formatCurrency(subtotal)}');
    }
    
    buffer.writeln('--------------------------------');
    
    // Totals
    buffer.writeln('Subtotal : ${_formatCurrency(subtotal).padLeft(20)}');
    
    if (tax > 0) {
      buffer.writeln('Tax      : ${_formatCurrency(tax).padLeft(20)}');
    }
    
    if (discount > 0) {
      buffer.writeln('Discount : ${_formatCurrency(discount).padLeft(20)}');
    }
    
    buffer.writeln('================================');
    buffer.writeln('TOTAL    : ${_formatCurrency(total).padLeft(20)}');
    buffer.writeln('================================');
    buffer.writeln('');
    buffer.writeln('Payment : $paymentMethod');
    buffer.writeln('');
    buffer.writeln('     TERIMA KASIH     ');
    buffer.writeln('================================');
    
    return buffer.toString();
  }

  /// Format kitchen order
  String formatKitchenOrder({
    required String categoryName,
    required String orderNumber,
    required String tableNumber,
    required DateTime date,
    required List<Map<String, dynamic>> items,
    String? notes,
  }) {
    final buffer = StringBuffer();
    
    // Header
    buffer.writeln('================================');
    buffer.writeln('KITCHEN ORDER'.padLeft(22));
    buffer.writeln('================================');
    buffer.writeln('');
    buffer.writeln('Category: $categoryName');
    buffer.writeln('Order   : $orderNumber');
    buffer.writeln('Table   : $tableNumber');
    buffer.writeln('Time    : ${_formatTime(date)}');
    buffer.writeln('--------------------------------');
    buffer.writeln('');
    
    // Items
    for (var item in items) {
      final name = item['name'] as String;
      final qty = item['qty'] as int;
      final variants = item['variants'] as List<String>?;
      final itemNotes = item['notes'] as String?;
      
      buffer.writeln('${qty}x $name');
      
      if (variants != null && variants.isNotEmpty) {
        for (var variant in variants) {
          buffer.writeln('   + $variant');
        }
      }
      
      if (itemNotes != null && itemNotes.isNotEmpty) {
        buffer.writeln('   Note: $itemNotes');
      }
      
      buffer.writeln('');
    }
    
    if (notes != null && notes.isNotEmpty) {
      buffer.writeln('--------------------------------');
      buffer.writeln('NOTES:');
      buffer.writeln(notes);
    }
    
    buffer.writeln('================================');
    
    return buffer.toString();
  }

  String _formatCurrency(double amount) {
    return 'Rp ${amount.toStringAsFixed(0).replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        )}';
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year} ${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  String _formatTime(DateTime date) {
    return '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }
}
