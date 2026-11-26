/// Service untuk format checker receipt
/// Checker adalah ringkasan item untuk kitchen/kitchen display system
/// Support teks Mandarin yang akan dikonversi ke gambar saat print
/// Optimized untuk full 80mm paper width (42 characters normal font)

import 'receipt_formatter.dart';

class CheckerFormatter {
  // ESC/POS commands untuk text formatting
  static const String textNormal = '\u001B\u0021\u0000'; // Reset
  static const String textDoubleSize = '\u001B\u0021\u0010'; // 2x size
  static const String textLargeSize =
      '\u001B\u0021\u0030'; // 2x height + 2x width (= 4x total)
  static const String textExtraLargeSize =
      '\u001B\u0021\u0030\u001B\u0021\u0010'; // Extra large (tidak standard, tapi bisa combine)

  // Paper width constants
  static const int normalCharWidth = 42; // 80mm kertas = 42 chars @ 12pt
  static const int largeCharWidth =
      21; // 80mm kertas = 21 chars @ 24pt (2x font)
  static const int extraLargeCharWidth =
      11; // Extra large untuk product name saja

  /// Format item checker untuk 1 item saja (per kitchen print) - dengan Mandarin SUPPORT
  /// Gunakan ini untuk image printing (checker dan per-item kitchen)
  /// Optimized untuk full 80mm width
  static String formatItemCheckerWithMandarin({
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

    // JANGAN strip Mandarin - keep productName as is untuk image rendering
    final displayProductName = productName;

    // Full width dash lines untuk maximize 80mm
    final dashLineLarge = '=' * largeCharWidth; // 21 chars @ 24pt
    final dashLineNormal = '=' * normalCharWidth; // 42 chars @ 12pt

    // Header dengan centered text @ large font
    buffer.writeln(textLargeSize);
    _centerText(buffer, dashLineLarge, largeCharWidth);
    _centerText(
      buffer,
      isAddedItems ? 'PESANAN BARU' : 'PESANAN DAPUR',
      largeCharWidth,
    );
    _centerText(buffer, dashLineLarge, largeCharWidth);
    buffer.writeln(textNormal);

    // Order info @ normal font - left aligned, full width
    buffer.writeln('');
    buffer.writeln(_padRight('No. Pesanan: $orderNumber', normalCharWidth));
    buffer.writeln(_padRight('Meja: $tableNumber', normalCharWidth));
    buffer.writeln(_padRight('Item: $itemNumber', normalCharWidth));
    final timeStr = DateTime.now().toString().substring(0, 16);
    buffer.writeln(_padRight('Waktu: $timeStr', normalCharWidth));
    buffer.writeln(_padRight(dashLineNormal, normalCharWidth));

    // Product detail @ extra large font untuk maximize focus ke product name
    buffer.writeln('');
    buffer.writeln(textLargeSize);

    // Quantity pada baris pertama
    buffer.writeln(_padRight('QTY: $quantity', largeCharWidth));

    // Product name @ extra large (biggest!)
    buffer.writeln(textExtraLargeSize); // Extra besar untuk product name!

    // Product name - wrap untuk extra large font
    final productLines = _wrapText(displayProductName, extraLargeCharWidth - 1);
    for (final line in productLines) {
      buffer.writeln(_padRight(line, extraLargeCharWidth));
    }

    buffer.writeln(textNormal);

    // Category info @ normal font
    if (categoryName.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln(_padRight('Kategori: $categoryName', normalCharWidth));
    }

    // Add variants jika ada
    if (variants != null && variants is List && variants.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln(_padRight('VARIAN:', normalCharWidth));
      for (var v in variants) {
        if (v is Map) {
          final groupName = v['group_name'] ?? '';
          final optionName = v['option_name'] ?? '';
          if (optionName.isNotEmpty) {
            final variantStr = '$groupName: $optionName';
            buffer.writeln(_padRight('  - $variantStr', normalCharWidth));
          }
        }
      }
    }

    // Add notes jika ada
    if (notes != null && notes.toString().isNotEmpty) {
      buffer.writeln('');
      buffer.writeln(_padRight('CATATAN:', normalCharWidth));
      final noteLines = _wrapText(notes.toString(), normalCharWidth - 2);
      for (final line in noteLines) {
        buffer.writeln(_padRight('  $line', normalCharWidth));
      }
    }

    // Footer
    buffer.writeln('');
    buffer.writeln(textLargeSize);
    _centerText(buffer, dashLineLarge, largeCharWidth);
    buffer.writeln(textNormal);
    buffer.writeln('');

    return buffer.toString();
  }

  /// Format item checker untuk 1 item saja (per kitchen print) - full width 80mm dengan LARGE FONT
  /// Strip Mandarin - untuk text-only printing (open bill, close bill)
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

    // Strip Mandarin dari product name (untuk text-only printing)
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
  /// Dengan Mandarin support untuk image printing
  static String formatCheckerSummaryWithMandarin({
    required String orderNumber,
    required String tableNumber,
    required List<Map<String, dynamic>> items,
    bool isAddedItems = false,
  }) {
    final buffer = StringBuffer();

    final dashLineLarge = '=' * largeCharWidth; // 21 chars @ 24pt
    final dashLineNormal = '=' * normalCharWidth; // 42 chars @ 12pt

    // Header @ large font - centered dan maximize width
    buffer.writeln(textLargeSize);
    _centerText(buffer, dashLineLarge, largeCharWidth);
    _centerText(
      buffer,
      isAddedItems ? 'CHECKER - BARU' : 'CHECKER - DAPUR',
      largeCharWidth,
    );
    _centerText(buffer, dashLineLarge, largeCharWidth);
    buffer.writeln(textNormal);

    // Order info @ normal font
    buffer.writeln('');
    buffer.writeln(_padRight('No. Pesanan: $orderNumber', normalCharWidth));
    buffer.writeln(_padRight('Meja: $tableNumber', normalCharWidth));
    final timeStr = DateTime.now().toString().substring(0, 16);
    buffer.writeln(_padRight('Waktu: $timeStr', normalCharWidth));
    buffer.writeln(_padRight(dashLineNormal, normalCharWidth));

    // List items @ large font dengan checkbox
    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      var productName = item['product_name'] ?? 'Unknown';
      final qty = item['qty'] ?? 0;

      buffer.writeln('');
      buffer.writeln(textLargeSize);

      // Checkbox + quantity + product name
      final itemLine = '[] $qty x $productName';
      final itemLines = _wrapText(itemLine, largeCharWidth - 2);
      for (final line in itemLines) {
        buffer.writeln(_padRight(line, largeCharWidth));
      }

      buffer.writeln(textNormal);

      // Add variants @ normal font
      if (item['variants'] != null &&
          item['variants'] is List &&
          item['variants'].isNotEmpty) {
        for (var v in item['variants']) {
          if (v is Map) {
            final groupName = v['group_name'] ?? '';
            final optionName = v['option_name'] ?? '';
            if (optionName.isNotEmpty) {
              final variantStr = '$groupName: $optionName';
              buffer.writeln(_padRight('  + $variantStr', normalCharWidth));
            }
          }
        }
      }
    }

    // Footer @ large font
    buffer.writeln('');
    buffer.writeln(textLargeSize);
    _centerText(buffer, dashLineLarge, largeCharWidth);
    buffer.writeln(_padRight('TOTAL: ${items.length} Item', largeCharWidth));
    _centerText(buffer, dashLineLarge, largeCharWidth);
    buffer.writeln(textNormal);
    buffer.writeln('');

    return buffer.toString();
  }

  /// Format checker summary - ringkasan SEMUA items (untuk admin/koordinasi) dengan checkbox
  /// Strip Mandarin - untuk text-only printing (open bill, close bill)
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

  /// Helper: Center text dalam buffer dengan max width
  /// Gunakan untuk header dan separator
  static void _centerText(StringBuffer buffer, String text, int maxWidth) {
    if (text.length >= maxWidth) {
      buffer.writeln(text.substring(0, maxWidth));
    } else {
      final padding = (maxWidth - text.length) ~/ 2;
      final paddedText = (' ' * padding) + text;
      buffer.writeln(_padRight(paddedText, maxWidth));
    }
  }

  /// Helper: Pad string to right dengan spaces
  static String _padRight(String text, int width) {
    if (text.length >= width) {
      return text.substring(0, width);
    }
    return text.padRight(width);
  }

  /// Helper: Wrap text ke multiple lines dengan max width
  /// Properly handle word wrapping tanpa potong di tengah kata
  static List<String> _wrapText(String text, int maxWidth) {
    if (text.length <= maxWidth) {
      return [text];
    }

    final lines = <String>[];
    final words = text.split(' ');
    String currentLine = '';

    for (final word in words) {
      if (currentLine.isEmpty) {
        currentLine = word;
      } else if ((currentLine.length + 1 + word.length) <= maxWidth) {
        currentLine += ' $word';
      } else {
        if (currentLine.isNotEmpty) {
          lines.add(currentLine);
        }
        currentLine = word;
      }
    }

    if (currentLine.isNotEmpty) {
      lines.add(currentLine);
    }

    return lines;
  }
}
