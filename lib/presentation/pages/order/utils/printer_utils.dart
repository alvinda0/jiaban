import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:image/image.dart' as img;
import '../../../../data/models/order/order_response.dart';

class PrinterUtils {
  static String _removeChinese(String text) {
    if (text.isEmpty) return text;
    final chineseRegex = RegExp(
        r'[\u4e00-\u9fff\u3400-\u4dbf\u3000-\u303f\u3040-\u309f\u30a0-\u30ff]');
    return text.replaceAll(chineseRegex, '').trim();
  }

  static String _formatLeftRight(String left, String right, {int width = 48}) {
    final totalLength = left.length + right.length;
    if (totalLength >= width) return '$left $right';
    final spaces = ' ' * (width - totalLength);
    return '$left$spaces$right';
  }

  static Future<List<int>> _loadAndConvertLogo() async {
    try {
      final ByteData data =
          await rootBundle.load('assets/images/logo-printer.jpg');
      final Uint8List imageBytes = data.buffer.asUint8List();

      img.Image? image = img.decodeImage(imageBytes);
      if (image == null) throw Exception('Failed to decode image');

      const maxWidth = 200;
      if (image.width > maxWidth) {
        final aspectRatio = image.height / image.width;
        final newHeight = (maxWidth * aspectRatio).round();
        image = img.copyResize(image, width: maxWidth, height: newHeight);
      }

      image = img.grayscale(image);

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

      return _convertImageToEscPos(image);
    } catch (e) {
      debugPrint('Error in _loadAndConvertLogo: $e');
      return [];
    }
  }

  static List<int> _convertImageToEscPos(img.Image image) {
    final List<int> bytes = [];
    final width = image.width;
    final height = image.height;
    final bytesPerLine = (width + 7) ~/ 8;

    bytes.addAll([0x1D, 0x76, 0x30, 0x00]);
    bytes.add(bytesPerLine & 0xFF);
    bytes.add((bytesPerLine >> 8) & 0xFF);
    bytes.add(height & 0xFF);
    bytes.add((height >> 8) & 0xFF);

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < bytesPerLine; x++) {
        int byte = 0;
        for (int bit = 0; bit < 8; bit++) {
          final pixelX = x * 8 + bit;
          if (pixelX < width) {
            final pixel = image.getPixel(pixelX, y);
            final luminance = img.getLuminance(pixel);
            if (luminance < 128) {
              byte |= 1 << (7 - bit);
            }
          }
        }
        bytes.add(byte);
      }
    }

    return bytes;
  }

  static Map<String, String> getStoreInfoFromOrderData(
      Map<String, dynamic> orderData) {
    try {
      final storeName = orderData['store_name'] as String? ?? '';
      debugPrint('🏪 Store name from order: $storeName');

      if (storeName.toLowerCase().contains('patron')) {
        return {
          'name': '加班烤吧 Overtime - Patron',
          'address1': 'Ruko Crown Golf Marina',
          'address2': 'Blok B 57-58, Kamal Muara,',
          'address3': 'Penjaringan, Kota Adm.',
          'address4': 'Jakarta Utara',
          'phone': '081938130486',
        };
      } else if (storeName.toLowerCase().contains('cordoba')) {
        return {
          'name': '加班烤吧 Overtime - Cordoba',
          'address1': 'Rukan Cordoba,',
          'address2': 'Jl. Marina Raya No. 11 Blok A,',
          'address3': 'Kamal Muara, Penjaringan,',
          'address4': 'Kota Adm. Jakarta Utara',
          'phone': '081938130486',
        };
      }

      return {
        'name': 'OverTime',
        'address1': 'Ruko Crown Golf Marina',
        'address2': 'Blok B57-58, RT.6/RW.2',
        'address3': 'Kamal Muara, Jkt Utara',
        'address4': 'DKI Jakarta 14470',
        'phone': '0819-3813-0486',
      };
    } catch (e) {
      debugPrint('❌ Error getting store info: $e');
      return {
        'name': 'OverTime',
        'address1': 'Ruko Crown Golf Marina',
        'address2': 'Blok B57-58, RT.6/RW.2',
        'address3': 'Kamal Muara, Jkt Utara',
        'address4': 'DKI Jakarta 14470',
        'phone': '0819-3813-0486',
      };
    }
  }

  static Future<List<int>> generateAdminReceipt(
    Order order,
    Map<String, dynamic> orderData,
    Map<String, String> storeInfo, {
    bool isOpenBill = false,
  }) async {
    final now = DateTime.now();
    final dateFormat = DateFormat('dd/MM/yyyy');
    final timeFormat = DateFormat('HH:mm:ss');
    final List<int> bytes = [];

    bytes.addAll([0x1B, 0x40]);
    bytes.addAll([0x1B, 0x61, 0x01]);

    try {
      final logoBytes = await _loadAndConvertLogo();
      if (logoBytes.isNotEmpty) {
        bytes.addAll(logoBytes);
        bytes.addAll('\n'.codeUnits);
      }
    } catch (e) {
      debugPrint('Error loading logo: $e');
      bytes.addAll([0x1B, 0x45, 0x01]);
      bytes.addAll([0x1D, 0x21, 0x22]);
      bytes.addAll('${storeInfo['name']}\n'.codeUnits);
      bytes.addAll([0x1D, 0x21, 0x00]);
      bytes.addAll([0x1B, 0x45, 0x00]);
    }

    bytes.addAll('${storeInfo['address1']}\n'.codeUnits);
    bytes.addAll('${storeInfo['address2']}\n'.codeUnits);
    bytes.addAll('${storeInfo['address3']}\n'.codeUnits);
    bytes.addAll('${storeInfo['address4']}\n'.codeUnits);
    bytes.addAll('Telp: ${storeInfo['phone']}\n'.codeUnits);
    bytes.addAll('\n'.codeUnits);

    bytes.addAll([0x1B, 0x45, 0x01]);
    final orderType = order.orderMethod == 'DINE_IN' ? 'DINE IN' : 'TAKE AWAY';
    bytes.addAll('$orderType\n'.codeUnits);
    bytes.addAll('MEJA ${order.tableNumber}\n'.codeUnits);
    bytes.addAll([0x1B, 0x45, 0x00]);

    bytes
        .addAll('================================================\n'.codeUnits);
    bytes.addAll([0x1B, 0x61, 0x00]);

    bytes.addAll(
        _formatLeftRight('Customer', _removeChinese(order.customerName))
            .codeUnits);
    bytes.addAll('\n'.codeUnits);
    bytes.addAll(_formatLeftRight('Telp', _removeChinese(order.customerPhone))
        .codeUnits);
    bytes.addAll('\n'.codeUnits);
    bytes.addAll(_formatLeftRight('Kasir', order.createdBy).codeUnits);
    bytes.addAll('\n'.codeUnits);
    bytes.addAll(_formatLeftRight('Tanggal', dateFormat.format(now)).codeUnits);
    bytes.addAll('\n'.codeUnits);
    bytes.addAll(_formatLeftRight('Waktu', timeFormat.format(now)).codeUnits);
    bytes.addAll('\n'.codeUnits);

    bytes
        .addAll('================================================\n'.codeUnits);
    bytes.addAll([0x1B, 0x45, 0x01]);
    bytes.addAll('PESANAN\n'.codeUnits);
    bytes.addAll([0x1B, 0x45, 0x00]);
    bytes
        .addAll('------------------------------------------------\n'.codeUnits);

    for (var item in order.items) {
      final itemName = '${item.quantity}x ${_removeChinese(item.productName)}';
      bytes.addAll('$itemName\n'.codeUnits);

      final pricePerItem =
          NumberFormat('#,###', 'id_ID').format(item.unitPrice);
      final itemTotal = NumberFormat('#,###', 'id_ID').format(item.totalPrice);
      final priceLine = _formatLeftRight(
          '  @Rp $pricePerItem x ${item.quantity}', 'Rp $itemTotal');
      bytes.addAll('$priceLine\n'.codeUnits);

      if (item.note != null && item.note!.isNotEmpty) {
        bytes.addAll('  Catatan: ${_removeChinese(item.note!)}\n'.codeUnits);
      }
    }

    bytes
        .addAll('================================================\n'.codeUnits);

    final subtotal = NumberFormat('#,###', 'id_ID').format(order.baseAmount);
    bytes.addAll(_formatLeftRight('Subtotal', 'Rp $subtotal').codeUnits);
    bytes.addAll('\n'.codeUnits);

    final amounts = orderData['amounts'] as Map<String, dynamic>?;
    if (amounts?['discounts'] != null &&
        (amounts!['discounts'] as List).isNotEmpty) {
      final discounts = amounts['discounts'] as List;
      for (var discount in discounts) {
        final discountAmountValue = (discount['amount'] as num?)?.toInt() ?? 0;
        final discountAmount =
            NumberFormat('#,###', 'id_ID').format(discountAmountValue);
        final discountScope = discount['scope'] as String? ?? '';
        final discountCode = discount['code'] as String? ?? '';

        if (discountAmountValue > 0) {
          String discountLabel;
          if (discountScope == 'BUNDLE') {
            discountLabel = 'Diskon Bundle';
          } else if (discountCode.isNotEmpty) {
            discountLabel = 'Diskon $discountCode';
          } else {
            discountLabel = 'Diskon';
          }

          bytes.addAll(
              _formatLeftRight(discountLabel, '-Rp $discountAmount').codeUnits);
          bytes.addAll('\n'.codeUnits);
        }
      }
    } else if (order.discountAmount > 0) {
      final discount =
          NumberFormat('#,###', 'id_ID').format(order.discountAmount);
      bytes.addAll(_formatLeftRight('Diskon', '-Rp $discount').codeUnits);
      bytes.addAll('\n'.codeUnits);
    }

    if (order.taxBreakdown.isNotEmpty) {
      final sortedTaxes = List<TaxBreakdown>.from(order.taxBreakdown);
      sortedTaxes.sort((a, b) {
        final aName = a.name.toLowerCase();
        final bName = b.name.toLowerCase();
        if (aName.contains('service') && !bName.contains('service')) return -1;
        if (!aName.contains('service') && bName.contains('service')) return 1;
        return aName.compareTo(bName);
      });

      for (var taxItem in sortedTaxes) {
        final taxAmount = NumberFormat('#,###', 'id_ID').format(taxItem.amount);
        bytes.addAll(_formatLeftRight(
                '${taxItem.name} (${taxItem.rate}%)', 'Rp $taxAmount')
            .codeUnits);
        bytes.addAll('\n'.codeUnits);
      }
    } else if (order.taxAmount > 0) {
      final tax = NumberFormat('#,###', 'id_ID').format(order.taxAmount);
      bytes.addAll(
          _formatLeftRight('Pajak (${order.taxRate}%)', 'Rp $tax').codeUnits);
      bytes.addAll('\n'.codeUnits);
    }

    bytes
        .addAll('------------------------------------------------\n'.codeUnits);
    bytes.addAll([0x1B, 0x45, 0x01]);
    bytes.addAll([0x1D, 0x21, 0x11]);
    final total = NumberFormat('#,###', 'id_ID').format(order.totalAmount);
    bytes.addAll(_formatLeftRight('TOTAL', 'Rp $total', width: 24).codeUnits);
    bytes.addAll('\n'.codeUnits);
    bytes.addAll([0x1D, 0x21, 0x00]);
    bytes.addAll([0x1B, 0x45, 0x00]);

    bytes
        .addAll('================================================\n'.codeUnits);

    if (!isOpenBill && order.paymentMethods.isNotEmpty) {
      bytes.addAll([0x1B, 0x45, 0x01]);
      bytes.addAll('PEMBAYARAN\n'.codeUnits);
      bytes.addAll([0x1B, 0x45, 0x00]);

      final paidPayment =
          order.paymentMethods.where((p) => p.status == 'PAID').toList();
      final pendingPayment = order.paymentMethods
          .where((p) => p.status == 'PENDING_PAYMENT')
          .toList();

      PaymentMethod? selectedPayment;
      if (paidPayment.isNotEmpty) {
        selectedPayment = paidPayment.first;
      } else if (pendingPayment.isNotEmpty) {
        selectedPayment = pendingPayment.first;
      } else {
        selectedPayment = order.paymentMethods.first;
      }

      bytes.addAll('${selectedPayment.method}\n'.codeUnits);
      bytes.addAll(
          '================================================\n'.codeUnits);
    }

    if (isOpenBill) {
      bytes.addAll(_formatLeftRight('Status Pesanan', 'OPEN BILL').codeUnits);
      bytes.addAll('\n'.codeUnits);
    } else {
      String paymentStatus = 'UNPAID';
      if (order.paymentMethods.isNotEmpty) {
        final paidPayment =
            order.paymentMethods.where((p) => p.status == 'PAID').toList();
        final pendingPayment = order.paymentMethods
            .where((p) => p.status == 'PENDING_PAYMENT')
            .toList();

        if (paidPayment.isNotEmpty) {
          paymentStatus = 'LUNAS';
        } else if (pendingPayment.isNotEmpty) {
          paymentStatus = 'PENDING';
        } else {
          paymentStatus = order.paymentMethods.first.status;
        }
      }
      bytes.addAll(_formatLeftRight('Status Bayar', paymentStatus).codeUnits);
      bytes.addAll('\n'.codeUnits);
      bytes.addAll(_formatLeftRight('Status Pesanan', 'CLOSE BILL').codeUnits);
      bytes.addAll('\n'.codeUnits);
    }

    bytes
        .addAll('================================================\n'.codeUnits);
    bytes.addAll([0x1B, 0x61, 0x01]);
    bytes.addAll('\n'.codeUnits);
    if (isOpenBill) {
      bytes.addAll('Mohon Menunggu\n'.codeUnits);
      bytes.addAll('Pesanan Sedang Diproses\n'.codeUnits);
    } else {
      bytes.addAll('Terima Kasih\n'.codeUnits);
      bytes.addAll('Selamat Menikmati\n'.codeUnits);
    }
    bytes.addAll('\n'.codeUnits);
    bytes.addAll('\n\n\n'.codeUnits);
    bytes.addAll([0x1D, 0x56, 0x41, 0x00]);

    return bytes;
  }
}
