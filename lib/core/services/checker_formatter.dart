/// Service untuk format checker receipt
/// Checker adalah ringkasan item untuk kitchen/kitchen display system
/// Support teks Mandarin yang akan dikonversi ke gambar saat print

import 'receipt_formatter.dart';

class CheckerFormatter {
  // ESC/POS commands untuk text formatting
  static const String textNormal = '\u001B\u0021\u0000'; // Reset
  static const String textDoubleSize = '\u001B\u0021\u0010'; // 2x size
  static const String textLargeSize =
      '\u001B\u0021\u0030'; // 2x height + 2x width
  /// Format item checker untuk 1 item saja (per kitchen print) - full width 80mm dengan LARGE FONT
  static String formatItemChecker({
    required String orderNumber,
    required String tableNumber,
    required int itemNumber,
    required String categoryName,
    required String productName,
    required int quantity,
    dynamic variants,
    dynamic notes,
    bool isAddedItems = false,
  }) {
    final buffer = StringBuffer();

    // Strip Mandarin dari product name
    final cleanProductName = ReceiptFormatter.stripChineseCharacters(
      productName,
    );
    final displayProductName = cleanProductName.isEmpty
        ? productName
        : cleanProductName;

    // Untuk PESANAN DAPUR: kurangi lebar karena font 2x lipatnya
    // Untuk PESANAN ADD: full 42 karakter
    final dashLine = isAddedItems
        ? '=========================================='
        : '====================';

    if (!isAddedItems) {
      // PESANAN DAPUR - LARGE FONT dengan lebar lebih kecil
      buffer.writeln(textLargeSize);
      buffer.writeln(dashLine);
      buffer.writeln('  PESANAN');
      buffer.writeln(dashLine);
      buffer.writeln(textNormal);
    } else {
      // PESANAN ADD - juga LARGE FONT seperti pesanan dapur
      buffer.writeln(textLargeSize);
      buffer.writeln('==========================================');
      buffer.writeln('      PESANAN ADD');
      buffer.writeln('==========================================');
      buffer.writeln(textNormal);
    }

    buffer.writeln('Order: $orderNumber');
    buffer.writeln('Meja : $tableNumber');
    buffer.writeln('Item : $itemNumber');
    buffer.writeln('Waktu: ${DateTime.now().toString().substring(0, 19)}');
    buffer.writeln('');
    buffer.writeln('DETAIL:');
    buffer.writeln('------------------------------------------');

    if (!isAddedItems) {
      // PESANAN DAPUR - LARGE FONT untuk produk (wrap jika panjang)
      buffer.writeln(textLargeSize);
      if (displayProductName.length > 15) {
        // Wrap product name untuk 2x font
        final words = displayProductName.split(' ');
        String line = '';
        for (var word in words) {
          if ((line + word).length > 10) {
            if (line.isNotEmpty) buffer.writeln(line.trim());
            line = word;
          } else {
            line += ' $word';
          }
        }
        if (line.isNotEmpty) buffer.writeln(line.trim());
      } else {
        buffer.writeln('$quantity x');
        buffer.writeln(displayProductName);
      }
      buffer.writeln(textNormal);
    } else {
      // PESANAN ADD - juga LARGE FONT
      buffer.writeln(textLargeSize);
      if (displayProductName.length > 15) {
        // Wrap product name untuk 2x font
        final words = displayProductName.split(' ');
        String line = '';
        for (var word in words) {
          if ((line + word).length > 10) {
            if (line.isNotEmpty) buffer.writeln(line.trim());
            line = word;
          } else {
            line += ' $word';
          }
        }
        if (line.isNotEmpty) buffer.writeln(line.trim());
      } else {
        buffer.writeln('$quantity x');
        buffer.writeln(displayProductName);
      }
      buffer.writeln(textNormal);
    }

    // Add variants jika ada
    if (variants != null && variants is List && variants.isNotEmpty) {
      for (var v in variants) {
        if (v is Map) {
          final groupName = v['group_name'] ?? '';
          final optionName = v['option_name'] ?? '';
          if (optionName.isNotEmpty) {
            buffer.writeln('  + $groupName: $optionName');
          }
        }
      }
    }

    // Add notes jika ada
    if (notes != null && notes.toString().isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('CATATAN:');
      buffer.writeln(notes.toString());
    }

    buffer.writeln('');
    if (!isAddedItems) {
      buffer.writeln(textLargeSize);
      buffer.writeln(dashLine);
      buffer.writeln(textNormal);
    } else {
      buffer.writeln(textLargeSize);
      buffer.writeln('==========================================');
      buffer.writeln(textNormal);
    }

    return buffer.toString();
  }

  /// Format checker summary - ringkasan SEMUA items (untuk admin/koordinasi) dengan checkbox
  static String formatCheckerSummary({
    required String orderNumber,
    required String tableNumber,
    required List<Map<String, dynamic>> items,
    bool isAddedItems = false,
  }) {
    final buffer = StringBuffer();

    // Full width untuk 80mm printer - 42 karakter dengan 2x size font
    buffer.writeln(textLargeSize);
    buffer.writeln('==========================================');
    if (isAddedItems) {
      buffer.writeln('   CHECKER - TAMBAH PESANAN');
    } else {
      buffer.writeln('   CHECKER - PESANAN DAPUR');
    }
    buffer.writeln('==========================================');
    buffer.writeln(textNormal);
    buffer.writeln('Order : $orderNumber');
    buffer.writeln('Meja  : $tableNumber');
    buffer.writeln('Waktu : ${DateTime.now().toString().substring(0, 16)}');
    buffer.writeln('');
    buffer.writeln('DAFTAR PESANAN:');
    buffer.writeln('------------------------------------------');

    // List semua items dengan checkbox []
    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      var productName = item['product_name'] ?? 'Unknown';
      final qty = item['qty'] ?? 0;

      // Strip Mandarin dari product name
      final cleanProductName = ReceiptFormatter.stripChineseCharacters(
        productName,
      );
      if (cleanProductName.isNotEmpty) {
        productName = cleanProductName;
      }

      // Format dengan checkbox - full width 42 karakter dengan 2x size
      buffer.writeln(textLargeSize);
      buffer.writeln('[] $qty x $productName');
      buffer.writeln(textNormal);

      // Add variants jika ada
      if (item['variants'] != null &&
          item['variants'] is List &&
          item['variants'].isNotEmpty) {
        for (var v in item['variants']) {
          if (v is Map) {
            final groupName = v['group_name'] ?? '';
            final optionName = v['option_name'] ?? '';
            if (optionName.isNotEmpty) {
              buffer.writeln('  + $groupName: $optionName');
            }
          }
        }
      }
    }

    buffer.writeln('');
    buffer.writeln(textLargeSize);
    buffer.writeln('==========================================');
    buffer.writeln('TOTAL: ${items.length} items');
    buffer.writeln('==========================================');
    buffer.writeln(textNormal);
    buffer.writeln('');
    buffer.writeln('');

    return buffer.toString();
  }
}
