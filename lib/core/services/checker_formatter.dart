/// Service untuk format checker receipt
/// Checker adalah ringkasan item untuk kitchen/kitchen display system
/// Support teks Mandarin yang akan dikonversi ke gambar saat print
/// Optimized untuk full 80mm paper width (42 characters normal font)

import 'package:intl/intl.dart';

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
  /// SUPER SIMPLE: hanya qty + nama + varian aja
  static String formatItemCheckerWithMandarin({
    required String orderNumber,
    required String tableNumber,
    required int itemNumber,
    required String categoryName,
    required String productName,
    required int quantity,
    required DateTime orderTime,
    dynamic variants,
    dynamic notes,
    bool isAddedItems = false,
  }) {
    final buffer = StringBuffer();

    // JANGAN strip Mandarin - keep productName as is untuk image rendering
    final displayProductName = productName;

    // Convert to UTC+7
    final utc7Time = orderTime.add(const Duration(hours: 7));
    final timeFormat = DateFormat('dd/MM/yyyy HH:mm').format(utc7Time);

    // Header sederhana
    buffer.writeln(textLargeSize);

    final dashLine = '=' * largeCharWidth; // 21 chars @ 24pt
    buffer.writeln(_padRight(dashLine, largeCharWidth));
    buffer.writeln('');
    final headerLabel = isAddedItems ? 'ADD' : 'NEW';
    buffer.writeln(
      _padRight('Dapur $categoryName / $headerLabel', largeCharWidth),
    );
    buffer.writeln('');
    buffer.writeln(_padRight(dashLine, largeCharWidth));
    buffer.writeln('');

    // Order info - nomor meja dan jam pesan (double size - lebih besar tapi masih fit)
    buffer.writeln(textDoubleSize);
    buffer.writeln('Meja : $tableNumber');
    buffer.writeln('Jam  : $timeFormat');
    buffer.writeln('');

    // Item detail - wrap product name properly jika terlalu panjang
    buffer.writeln(textLargeSize);

    final itemLine = '$quantity $displayProductName';
    final itemLines = _wrapText(itemLine, largeCharWidth - 2);
    for (final line in itemLines) {
      buffer.writeln(_padRight(line, largeCharWidth));
    }

    buffer.writeln(textNormal);

    // Add variants jika ada @ large font
    if (variants != null && variants is List && variants.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln(textLargeSize);
      for (var v in variants) {
        if (v is Map) {
          final optionName = v['option_name'] ?? '';
          if (optionName.isNotEmpty) {
            // Wrap varian text jika terlalu panjang
            final variantLines = _wrapText(optionName, largeCharWidth - 2);
            for (final line in variantLines) {
              buffer.writeln(_padRight(line, largeCharWidth));
            }
          }
        }
      }
      buffer.writeln(textNormal);
    }

    // Add notes jika ada
    if (notes != null && notes.toString().isNotEmpty) {
      buffer.writeln('');
      buffer.writeln(textNormal);
      buffer.writeln(
        _padRight('catatan : ${notes.toString()}', normalCharWidth),
      );
    }

    // Footer
    buffer.writeln('');
    buffer.writeln(textLargeSize);
    buffer.writeln(_padRight(dashLine, largeCharWidth));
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
    required DateTime orderTime,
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
    final utc7ItemCheckerTime = orderTime.add(const Duration(hours: 7));
    final itemCheckerTime = DateFormat('dd/MM/yyyy HH:mm:ss')
        .format(utc7ItemCheckerTime);
    buffer.writeln('Waktu: $itemCheckerTime');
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
    required DateTime orderTime,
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
      isAddedItems ? 'CHECKER - ADD' : 'CHECKER - NEW',
      largeCharWidth,
    );
    _centerText(buffer, dashLineLarge, largeCharWidth);
    buffer.writeln(textNormal);

    // Order info @ double size font (lebih besar tapi masih fit)
    buffer.writeln('');
    buffer.writeln(textDoubleSize);
    buffer.writeln('$orderNumber');
    buffer.writeln('Meja: $tableNumber');
    final utc7TimeWithMandarin = orderTime.add(const Duration(hours: 7));
    final timeStrWithMandarin = DateFormat('dd/MM/yyyy HH:mm')
        .format(utc7TimeWithMandarin);
    buffer.writeln('Waktu: $timeStrWithMandarin');
    buffer.writeln(_padRight(dashLineLarge, largeCharWidth));
    buffer.writeln(textNormal);

    // List items @ large font dengan checkbox
    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      var productName = item['product_name'] ?? 'Unknown';
      final qty = item['qty'] ?? 0;

      buffer.writeln('');
      buffer.writeln(textLargeSize); // Large font untuk item

      // Checkbox + quantity + product name @ large
      final itemLine = '[] $qty x $productName';
      final itemLines = _wrapText(itemLine, largeCharWidth - 2);
      for (final line in itemLines) {
        buffer.writeln(_padRight(line, largeCharWidth));
      }

      buffer.writeln(textNormal);

      // Add variants @ large font
      if (item['variants'] != null &&
          item['variants'] is List &&
          item['variants'].isNotEmpty) {
        buffer.writeln(textLargeSize); // Large font untuk varian
        for (var v in item['variants']) {
          if (v is Map) {
            final groupName = v['group_name'] ?? '';
            final optionName = v['option_name'] ?? '';
            if (optionName.isNotEmpty) {
              final variantStr = '$groupName: $optionName';
              // Wrap varian text jika terlalu panjang
              final variantLines = _wrapText(
                '  + $variantStr',
                largeCharWidth - 2,
              );
              for (final line in variantLines) {
                buffer.writeln(_padRight(line, largeCharWidth));
              }
            }
          }
        }
        buffer.writeln(textNormal);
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
    required DateTime orderTime,
    bool isAddedItems = false,
  }) {
    final buffer = StringBuffer();

    // Full width untuk 80mm printer - 42 karakter dengan 2x size font
    buffer.writeln(textLargeSize);
    buffer.writeln('==========================================');
    if (isAddedItems) {
      buffer.writeln('      CHECKER - ADD');
    } else {
      buffer.writeln('      CHECKER - NEW');
    }
    buffer.writeln('==========================================');
    buffer.writeln(textNormal);
    buffer.writeln('Order : $orderNumber');
    buffer.writeln('Meja  : $tableNumber');
    final utc7Time = orderTime.add(const Duration(hours: 7));
    final summaryTime = DateFormat('dd/MM/yyyy HH:mm').format(utc7Time);
    buffer.writeln('Waktu : $summaryTime');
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

      // Add variants jika ada - large font
      if (item['variants'] != null &&
          item['variants'] is List &&
          item['variants'].isNotEmpty) {
        buffer.writeln(textLargeSize); // Large font untuk varian
        for (var v in item['variants']) {
          if (v is Map) {
            final groupName = v['group_name'] ?? '';
            final optionName = v['option_name'] ?? '';
            if (optionName.isNotEmpty) {
              buffer.writeln(
                _padRight('  + $groupName: $optionName', largeCharWidth),
              );
            }
          }
        }
        buffer.writeln(textNormal);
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
    // Pad dengan spaces untuk fill penuh ke width
    // Monospace font = setiap char sama width, jadi padding akan fill right edge
    return text.padRight(width, ' ');
  }

  /// Helper: Wrap text ke multiple lines dengan max width
  /// Properly handle word wrapping tanpa potong di tengah kata
  /// Also handle long words (like "text(中文)") by splitting at parenthesis or character level
  static List<String> _wrapText(String text, int maxWidth) {
    if (text.length <= maxWidth) {
      return [text];
    }

    final lines = <String>[];
    final words = text.split(' ');
    String currentLine = '';

    for (final word in words) {
      // If single word is already too long, split it by parenthesis or character
      if (word.length > maxWidth) {
        // First try to break at parenthesis
        if (word.contains('(')) {
          final parts = word.split('(');
          final beforeParen = parts[0];
          final inParen = '(${parts.sublist(1).join('(')}';

          if ((currentLine.length + 1 + beforeParen.length) <= maxWidth) {
            currentLine += ' $beforeParen';
          } else {
            if (currentLine.isNotEmpty) lines.add(currentLine);
            currentLine = beforeParen;
          }
          lines.add(currentLine);
          currentLine = inParen;
        } else {
          // Break by character if no parenthesis
          if (currentLine.isNotEmpty) {
            lines.add(currentLine);
            currentLine = '';
          }
          // Split long word into chunks
          for (int i = 0; i < word.length; i += maxWidth) {
            final chunk = word.substring(
              i,
              (i + maxWidth > word.length) ? word.length : i + maxWidth,
            );
            lines.add(chunk);
          }
          currentLine = '';
        }
      } else if (currentLine.isEmpty) {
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
