import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';

/// Service untuk format receipt printer dengan berbagai jenis
class ReceiptFormatter {
  /// Helper untuk check apakah variant adalah default/tidak meaningful
  static bool _isDefaultVariant(String variantText) {
    // Skip variants yang berarti "tidak ada" atau "default"
    final lowerVariant = variantText.toLowerCase();
    return lowerVariant.contains('tidak') ||
        lowerVariant.contains('tidak ada') ||
        lowerVariant.contains('normal') ||
        lowerVariant.contains('standar') ||
        lowerVariant.contains('biasa') ||
        lowerVariant.contains('default') ||
        lowerVariant.contains('none');
  }

  /// Strip karakter Mandarin/China dari text
  /// Mengembalikan text tanpa karakter Mandarin
  static String stripChineseCharacters(String text) {
    final chineseRegex = RegExp(
      r'[\u4E00-\u9FFF]|'
      r'[\u3040-\u309F]|'
      r'[\u30A0-\u30FF]|'
      r'[\uAC00-\uD7AF]',
    );
    return text.replaceAll(chineseRegex, '');
  }

  /// Extract ONLY Chinese/Mandarin characters from text
  /// Return hanya karakter Mandarin dalam kurung
  static String extractChineseCharacters(String text) {
    final chineseRegex = RegExp(
      r'[\u4E00-\u9FFF]|'
      r'[\u3040-\u309F]|'
      r'[\u30A0-\u30FF]|'
      r'[\uAC00-\uD7AF]',
    );
    final matches = chineseRegex.allMatches(text);
    final mandarin = matches.map((m) => m.group(0)).join();
    return mandarin.isNotEmpty ? '($mandarin)' : '';
  }

  /// Helper untuk format left-right aligned dengan width untuk 80mm paper
  static String _formatLeftRight(String left, String right, {int width = 42}) {
    if (left.length + right.length >= width) {
      return '$left\n$right';
    }
    final spaces = ' ' * (width - left.length - right.length);
    return '$left$spaces$right';
  }

  /// Helper untuk center text di 42 character width
  static String _centerText(String text) {
    if (text.length >= 42) return text;
    final leftPad = (42 - text.length) ~/ 2;
    final rightPad = 42 - text.length - leftPad;
    return ' ' * leftPad + text + ' ' * rightPad;
  }

  /// Properly wrap text tanpa potong di tengah kata (sama seperti checker)
  /// Split at word boundaries, bukan di character level
  static List<String> _wrapTextProper(String text, int maxWidth) {
    if (text.length <= maxWidth) {
      return [text];
    }

    final lines = <String>[];
    final words = text.split(' ');
    String currentLine = '';

    for (final word in words) {
      // If single word is already too long, split it
      if (word.length > maxWidth) {
        // Try to break at parenthesis dulu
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
          // Break by character jika terlalu panjang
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

  /// Returns list of bytes siap di-send ke printer
  static Future<List<int>> downloadAndConvertImageToEscPos(
    String? logoUrl,
  ) async {
    if (logoUrl == null || logoUrl.isEmpty) {
      debugPrint('❌ Logo URL is empty');
      return [];
    }

    try {
      debugPrint('🖼️ Downloading logo from: $logoUrl');
      final response = await http
          .get(Uri.parse(logoUrl))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        debugPrint('❌ Download failed: ${response.statusCode}');
        return [];
      }

      debugPrint('📦 Downloaded ${response.bodyBytes.length} bytes');
      img.Image? image = img.decodeImage(response.bodyBytes);
      if (image == null) {
        debugPrint('❌ Image decode failed');
        return [];
      }

      debugPrint('✅ Image decoded: ${image.width}x${image.height}');

      const maxWidth = 300;
      if (image.width > maxWidth) {
        final ratio = maxWidth / image.width;
        final newHeight = (image.height * ratio).toInt();
        debugPrint(
          '📏 Resizing: ${image.width}x${image.height} → ${maxWidth}x$newHeight',
        );
        image = img.copyResize(
          image,
          width: maxWidth,
          height: newHeight,
          interpolation: img.Interpolation.linear,
        );
      }

      debugPrint('⚫ Converting to grayscale...');
      image = img.grayscale(image);

      // Apply threshold like printer_utils.dart does (luminance > 140 = white, else = black)
      debugPrint('🎨 Applying threshold (luminance > 140 = white)...');
      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final pixel = image.getPixel(x, y);
          final luminance = img.getLuminance(pixel);
          final newColor = luminance > 140
              ? img.ColorRgb8(255, 255, 255)
              : img.ColorRgb8(0, 0, 0);
          image.setPixel(x, y, newColor);
        }
      }

      final width = image.width;
      final height = image.height;
      final bytesPerLine = (width + 7) ~/ 8;

      debugPrint(
        '📊 Bitmap: ${width}x${height} px, ${bytesPerLine} bytes/line',
      );

      final bitmapData = <int>[];
      int blackPixels = 0;
      int whitePixels = 0;

      for (int y = 0; y < height; y++) {
        for (int x = 0; x < bytesPerLine; x++) {
          int byte = 0;
          for (int bit = 0; bit < 8; bit++) {
            final pixelX = x * 8 + bit;
            if (pixelX < width) {
              try {
                final pixel = image.getPixel(pixelX, y);
                final luminance = img.getLuminance(pixel);

                // Black pixel (luminance < 128) = bit set to 1
                if (luminance < 128) {
                  byte |= 1 << (7 - bit);
                  blackPixels++;
                } else {
                  whitePixels++;
                }
              } catch (_) {
                // Skip on error (white pixel)
                whitePixels++;
              }
            }
          }
          bitmapData.add(byte);
        }
      }

      debugPrint('🎨 Pixels: $blackPixels black, $whitePixels white');

      final bytes = <int>[];
      const esc = 0x1B;
      const gs = 0x1D;

      // ESC a 1 - Set center alignment
      bytes.addAll([esc, 0x61, 0x01]);

      // GS v 0 - Print raster bitmap
      bytes.addAll([gs, 0x76, 0x30, 0x00]);

      // Width in bytes (little-endian)
      bytes.add(bytesPerLine & 0xFF);
      bytes.add((bytesPerLine >> 8) & 0xFF);

      // Height (little-endian)
      bytes.add(height & 0xFF);
      bytes.add((height >> 8) & 0xFF);

      // Add bitmap data
      bytes.addAll(bitmapData);

      // Line feeds
      bytes.addAll([0x0A, 0x0A]);

      // ESC a 0 - Reset to left alignment
      bytes.addAll([esc, 0x61, 0x00]);

      debugPrint('✅ Image converted: ${bytes.length} ESC/POS bytes');
      return bytes;
    } catch (e, st) {
      debugPrint('❌ Error: $e');
      debugPrint('Stack: $st');
      return [];
    }
  }

  /// Format angka dengan separator titik untuk currency (contoh: 50.000 bukan 50.000,00)
  static String formatCurrency(double value) {
    final intValue = value.toInt();
    final format = intValue.toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = format.length - 1; i >= 0; i--) {
      if (count == 3) {
        buffer.write('.');
        count = 0;
      }
      buffer.write(format[i]);
      count++;
    }
    return buffer.toString().split('').reversed.join('');
  }

  /// Format receipt kasir dengan detail lengkap dan info store (optimized untuk 80mm)
  /// Return: String text (logo markers removed - text-based format only)
  static String formatCashierReceipt({
    required String orderId,
    required DateTime orderTime,
    String? tableNumber,
    String? customerName,
    String? customerPhone,
    String? orderMethod = 'DINE_IN',
    required List<CartItemData> items,
    required double subtotal,
    double serviceCharge = 0,
    double tax = 0,
    double discount = 0,
    double promoDiscount = 0,
    required double grandTotal,
    String? storeName,
    String? storeAddress,
    String? storePhone,
    String? logoUrl,
    String billStatus = 'OPEN BILL',
  }) {
    final buffer = StringBuffer();
    const divider = '==========================================';

    // Logo as image marker (untuk async processing in _textToPrinterBytesWithImage)
    // Add centering untuk logo image
    if (logoUrl != null && logoUrl.isNotEmpty) {
      buffer.writeln(_centerText('[IMAGE_START]'));
      buffer.writeln(_centerText(logoUrl));
      buffer.writeln(_centerText('[IMAGE_END]'));
    }

    // Header decoration
    buffer.writeln('');
    buffer.writeln(divider);

    // Store name (centered, bold-style)
    if (storeName != null && storeName.isNotEmpty) {
      final name = storeName.length > 42
          ? storeName.substring(0, 42)
          : storeName;
      buffer.writeln(_centerText(name));
    }

    // Store address & phone
    if (storeAddress != null && storeAddress.isNotEmpty) {
      final addr = storeAddress.length > 42
          ? storeAddress.substring(0, 42)
          : storeAddress;
      buffer.writeln(_centerText(addr));
    }

    if (storePhone != null && storePhone.isNotEmpty) {
      buffer.writeln(_centerText('Telp: $storePhone'));
    }

    // SATU divider aja untuk pisahin header dari order info
    buffer.writeln(divider);
    buffer.writeln('');

    // Order header - compact format
    final orderNum = orderId.length > 18 ? orderId.substring(0, 18) : orderId;
    final utc7Time = orderTime.add(const Duration(hours: 7));
    final timeStr = DateFormat('dd/MM/yyyy HH:mm').format(utc7Time);

    buffer.writeln(_formatLeftRight('Order', orderNum, width: 42));
    buffer.writeln(_formatLeftRight('Waktu', timeStr, width: 42));

    if (customerName != null && customerName.isNotEmpty) {
      final name = customerName.length > 32
          ? customerName.substring(0, 32)
          : customerName;
      buffer.writeln(_formatLeftRight('Nama', name, width: 42));
    }

    if (customerPhone != null && customerPhone.isNotEmpty) {
      final phone = customerPhone.length > 32
          ? customerPhone.substring(0, 32)
          : customerPhone;
      buffer.writeln(_formatLeftRight('Telp', phone, width: 42));
    }

    buffer.writeln('');
    buffer.writeln(divider);
    buffer.writeln('');

    // Show order type + table (e.g., "DINE_IN (A4)") above items
    String orderTypeTable = '';
    if (orderMethod != null && orderMethod.isNotEmpty) {
      orderTypeTable = orderMethod;
      if (tableNumber != null && tableNumber.isNotEmpty) {
        orderTypeTable += ' ($tableNumber)';
      }
    }
    if (orderTypeTable.isNotEmpty) {
      buffer.writeln(_centerText(orderTypeTable));
      buffer.writeln('');
    }

    // Items detail - 2-line format: Name on line 1 | Price x Qty (center) + Total (right) on line 2
    for (var item in items) {
      final itemTotal = item.quantity * item.price;

      // Strip karakter Mandarin dari nama item
      final cleanName = stripChineseCharacters(item.name);

      // Line 1: Product name only (left aligned)
      buffer.writeln(cleanName);

      // Line 2: Price x Qty on left, Total on right
      final priceStr = formatCurrency(item.price);
      final qtyStr = '${item.quantity}';
      final totalStr = formatCurrency(itemTotal);

      final leftPart = '$priceStr x$qtyStr';
      final rightPart = totalStr;

      // Build line with proper spacing
      final spaceBetween = ' ' * (42 - leftPart.length - rightPart.length);
      final priceLine = '$leftPart$spaceBetween$rightPart';

      buffer.writeln(priceLine);

      // Show variants jika ada (left aligned) - only print meaningful variants
      if (item.variants != null && item.variants!.isNotEmpty) {
        for (var variant in item.variants!) {
          final variantName = variant['option_name'] ?? '';
          if (variantName.isNotEmpty && !_isDefaultVariant(variantName)) {
            // Extract only the value part after the colon (e.g., "Pedes" from "Pilihan: Pedes")
            final parts = variantName.split(':');
            final variantValue = parts.length > 1
                ? parts[1].trim()
                : variantName;
            buffer.writeln('  + $variantValue');
          }
        }
      }

      // Show notes jika ada (left aligned, wrapped properly)
      if (item.notes != null && item.notes!.isNotEmpty) {
        final notesLines = _wrapTextProper(item.notes!, 40);
        for (final noteLine in notesLines) {
          buffer.writeln(noteLine);
        }
      }
    }

    buffer.writeln(divider);

    // Summary (right-aligned amounts) - urutan: Subtotal, Diskon, SC, PB1
    buffer.writeln(
      _formatLeftRight('Subtotal', 'Rp${formatCurrency(subtotal)}', width: 42),
    );

    if (discount > 0) {
      buffer.writeln(
        _formatLeftRight('Diskon', '-Rp${formatCurrency(discount)}', width: 42),
      );
    }

    if (serviceCharge > 0) {
      buffer.writeln(
        _formatLeftRight('SC', 'Rp${formatCurrency(serviceCharge)}', width: 42),
      );
    }

    if (tax > 0) {
      buffer.writeln(
        _formatLeftRight('PB1', 'Rp${formatCurrency(tax)}', width: 42),
      );
    }

    if (promoDiscount > 0) {
      buffer.writeln(
        _formatLeftRight(
          'Promo',
          '-Rp${formatCurrency(promoDiscount)}',
          width: 42,
        ),
      );
    }

    // Grand Total (bold-style dengan dashes)
    buffer.writeln('-' * 42);
    buffer.writeln(
      _formatLeftRight('TOTAL', 'Rp${formatCurrency(grandTotal)}', width: 42),
    );
    buffer.writeln('=' * 42);
    buffer.writeln('');

    // Bill Status
    buffer.writeln(_centerText('Status: $billStatus'));
    buffer.writeln('');

    // Footer message
    if (billStatus == 'OPEN BILL') {
      buffer.writeln(_centerText('Mohon Menunggu'));
      buffer.writeln(_centerText('Pesanan Sedang Diproses'));
    } else {
      buffer.writeln(_centerText('Terima kasih'));
      buffer.writeln(_centerText('Selamat Menikmati'));
    }

    buffer.writeln('');
    buffer.writeln('=' * 42);

    return buffer.toString();
  }

  /// Format receipt pembayaran (payment receipt) - professional format like OPEN BILL
  static String formatPaymentReceipt({
    required String orderId,
    required DateTime paymentTime,
    required double totalAmount,
    required String paymentMethod,
    String? storeName,
    String? storeAddress,
    String? storePhone,
    String? logoUrl,
    String? reference,
    String? orderMethod,
    String? tableNumber,
    String? customerName,
    String? customerPhone,
    String? billLabel, // Add bill label for split bills
    List<CartItemData>? items,
    double subtotal = 0,
    double discount = 0,
    double serviceCharge = 0,
    double tax = 0,
    double? tenderedAmount,
    double? changeAmount,
  }) {
    final buffer = StringBuffer();
    const divider = '==========================================';

    // Logo dengan centering
    if (logoUrl != null && logoUrl.isNotEmpty) {
      buffer.writeln(_centerText('[IMAGE_START]'));
      buffer.writeln(_centerText(logoUrl));
      buffer.writeln(_centerText('[IMAGE_END]'));
    }

    if (storeName != null && storeName.isNotEmpty) {
      final name = storeName.length > 42
          ? storeName.substring(0, 42)
          : storeName;
      buffer.writeln(_centerText(name));
    }

    if (storeAddress != null && storeAddress.isNotEmpty) {
      final addr = storeAddress.length > 42
          ? storeAddress.substring(0, 42)
          : storeAddress;
      buffer.writeln(_centerText(addr));
    }

    if (storePhone != null && storePhone.isNotEmpty) {
      buffer.writeln(_centerText('Telp: $storePhone'));
    }

    buffer.writeln(divider);
    buffer.writeln('');

    // Header - centered
    buffer.writeln(_centerText('BUKTI PEMBAYARAN'));
    buffer.writeln('');

    // Order info - left-right format like OPEN BILL
    final orderNum = orderId.length > 18 ? orderId.substring(0, 18) : orderId;

    buffer.writeln(_formatLeftRight('Order', orderNum, width: 42));

    // Add bill label for split bills
    if (billLabel != null && billLabel.isNotEmpty) {
      buffer.writeln(_formatLeftRight('Split Bill', billLabel, width: 42));
    }

    buffer.writeln(
      _formatLeftRight(
        'Waktu',
        DateFormat('dd/MM/yyyy HH:mm')
            .format(paymentTime.add(const Duration(hours: 7))),
        width: 42,
      ),
    );

    if (customerName != null && customerName.isNotEmpty) {
      final name = customerName.length > 32
          ? customerName.substring(0, 32)
          : customerName;
      buffer.writeln(_formatLeftRight('Nama', name, width: 42));
    }

    if (customerPhone != null && customerPhone.isNotEmpty) {
      final phone = customerPhone.length > 32
          ? customerPhone.substring(0, 32)
          : customerPhone;
      buffer.writeln(_formatLeftRight('Telp', phone, width: 42));
    }

    buffer.writeln('');
    buffer.writeln(divider);
    buffer.writeln('');

    // Show order type + table (e.g., "DINE_IN (A4)") like OPEN BILL
    String orderTypeTable = '';
    if (orderMethod != null && orderMethod.isNotEmpty) {
      orderTypeTable = orderMethod;
      if (tableNumber != null && tableNumber.isNotEmpty) {
        orderTypeTable += ' ($tableNumber)';
      }
    }
    if (orderTypeTable.isNotEmpty) {
      buffer.writeln(_centerText(orderTypeTable));
      buffer.writeln('');
    }

    // Items detail - 2-line format: Name on line 1 | Price x Qty (center) + Total (right) on line 2
    if (items != null && items.isNotEmpty) {
      for (var item in items) {
        final itemTotal = item.quantity * item.price;

        // Strip karakter Mandarin dari nama item
        final cleanName = stripChineseCharacters(item.name);

        // Line 1: Product name only (left aligned)
        buffer.writeln(cleanName);

        // Line 2: Price x Qty on left, Total on right
        final priceStr = formatCurrency(item.price);
        final qtyStr = '${item.quantity}';
        final totalStr = formatCurrency(itemTotal);

        final leftPart = '$priceStr x$qtyStr';
        final rightPart = totalStr;

        // Build line with proper spacing
        final spaceBetween = ' ' * (42 - leftPart.length - rightPart.length);
        final priceLine = '$leftPart$spaceBetween$rightPart';

        buffer.writeln(priceLine);

        // Show only meaningful variants (filtered) - extract just the option value (e.g., "Pedes" not "Pilihan: Pedes")
        if (item.variants != null && item.variants!.isNotEmpty) {
          for (var variant in item.variants!) {
            final variantName = variant['option_name'] ?? '';
            if (variantName.isNotEmpty && !_isDefaultVariant(variantName)) {
              // Extract only the value part after the colon (e.g., "Pedes" from "Pilihan: Pedes")
              final parts = variantName.split(':');
              final variantValue = parts.length > 1
                  ? parts[1].trim()
                  : variantName;
              buffer.writeln('  + $variantValue');
            }
          }
        }
      }
    }

    buffer.writeln(divider);
    buffer.writeln('');

    // Summary - same format as OPEN BILL
    buffer.writeln(
      _formatLeftRight('Subtotal', 'Rp${formatCurrency(subtotal)}', width: 42),
    );

    if (discount > 0) {
      buffer.writeln(
        _formatLeftRight('Diskon', '-Rp${formatCurrency(discount)}', width: 42),
      );
    }

    if (serviceCharge > 0) {
      buffer.writeln(
        _formatLeftRight('SC', 'Rp${formatCurrency(serviceCharge)}', width: 42),
      );
    }

    if (tax > 0) {
      buffer.writeln(
        _formatLeftRight('PB1', 'Rp${formatCurrency(tax)}', width: 42),
      );
    }

    buffer.writeln('');
    buffer.writeln('-' * 42);
    buffer.writeln(
      _formatLeftRight('TOTAL', 'Rp${formatCurrency(totalAmount)}', width: 42),
    );
    buffer.writeln('=' * 42);
    buffer.writeln('');

    // Tampilkan metode pembayaran HANYA jika sudah ada pembayaran
    if (paymentMethod.isNotEmpty) {
      // Metode pembayaran
      buffer.writeln(
        _formatLeftRight('Metode', paymentMethod.toUpperCase(), width: 42),
      );

      // Uang diterima dan kembalian (hanya untuk cash)
      if (paymentMethod.toLowerCase() == 'cash' &&
          tenderedAmount != null &&
          tenderedAmount > 0) {
        buffer.writeln(
          _formatLeftRight(
            'Uang Diterima',
            'Rp${formatCurrency(tenderedAmount)}',
            width: 42,
          ),
        );

        if (changeAmount != null && changeAmount > 0) {
          buffer.writeln(
            _formatLeftRight(
              'Kembalian',
              'Rp${formatCurrency(changeAmount)}',
              width: 42,
            ),
          );
        }
      }

      buffer.writeln('');
      buffer.writeln('=' * 42);
      buffer.writeln(_centerText('Pembayaran Berhasil'));
      buffer.writeln(_centerText('Terima Kasih'));
      buffer.writeln('=' * 42);
    } else {
      // Jika belum ada pembayaran (status pending)
      buffer.writeln('=' * 42);
      buffer.writeln(_centerText('Pesanan Sedang Diproses'));
      buffer.writeln('=' * 42);
    }

    buffer.writeln('');

    return buffer.toString();
  }

  /// Format receipt kitchen order (untuk printer dapur)
  static String formatKitchenReceipt({
    required String orderId,
    required String categoryName,
    required DateTime orderTime,
    String? tableNumber,
    required List<CartItemData> items,
    String? notes,
  }) {
    final buffer = StringBuffer();

    buffer.writeln('================================');
    buffer.writeln('  PESANAN DAPUR - $categoryName');
    buffer.writeln('================================');
    buffer.writeln('No Order  : $orderId');
    final utc7KitchenTime = orderTime.add(const Duration(hours: 7));
    final kitchenTimeStr = DateFormat('dd/MM/yyyy HH:mm:ss')
        .format(utc7KitchenTime);
    buffer.writeln('Waktu     : $kitchenTimeStr');

    if (tableNumber != null && tableNumber.isNotEmpty) {
      buffer.writeln('Meja      : $tableNumber');
    }

    buffer.writeln('');
    buffer.writeln('ITEM PESANAN:');
    buffer.writeln('--------------------------------');

    for (var item in items) {
      buffer.writeln('${item.quantity}x ${item.name}');
      if (item.notes != null && item.notes!.isNotEmpty) {
        buffer.writeln('   Note: ${item.notes}');
      }
      buffer.writeln('');
    }

    if (notes != null && notes.isNotEmpty) {
      buffer.writeln('--------------------------------');
      buffer.writeln('CATATAN PESANAN:');
      buffer.writeln(notes);
      buffer.writeln('');
    }

    buffer.writeln('================================');

    return buffer.toString();
  }
}

/// Model untuk cart item data (untuk format receipt)
class CartItemData {
  final String name;
  final int quantity;
  final double price;
  final String? notes;
  final List<Map<String, dynamic>>? variants;

  CartItemData({
    required this.name,
    required this.quantity,
    required this.price,
    this.notes,
    this.variants,
  });
}
