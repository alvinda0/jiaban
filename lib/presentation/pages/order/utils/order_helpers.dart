import 'package:flutter/material.dart';

class OrderHelpers {
  // Remove Chinese characters from text
  static String removeChinese(String text) {
    if (text.isEmpty) return text;
    
    final chineseRegex = RegExp(r'[\u4e00-\u9fff\u3400-\u4dbf\u3000-\u303f\u3040-\u309f\u30a0-\u30ff]');
    return text.replaceAll(chineseRegex, '').trim();
  }

  // Get color for order status
  static Color getStatusColor(String status) {
    switch (status) {
      case 'PAID': return Colors.green;
      case 'PENDING_PAYMENT': return Colors.orange;
      case 'FAILED': return Colors.red;
      case 'REFUNDED': return Colors.purple;
      case 'VOID': return Colors.grey;
      case 'RECEIVED': return Colors.blue;
      case 'PROCESSING': return Colors.blue;
      case 'COMPLETED': return Colors.green;
      case 'CANCELLED': return Colors.red;
      case 'PENDING': return Colors.orange;
      default: return Colors.grey;
    }
  }

  // Translate dish status to Indonesian
  static String translateDishStatus(String status) {
    switch (status) {
      case 'RECEIVED': return 'Diterima';
      case 'PROCESSING': return 'Diproses';
      case 'COMPLETED': return 'Selesai';
      case 'CANCELLED': return 'Dibatalkan';
      case 'PENDING': return 'Pending';
      default: return status;
    }
  }

  // Translate payment status to Indonesian
  static String translatePaymentStatus(String status) {
    switch (status) {
      case 'PAID': return 'Lunas';
      case 'PENDING_PAYMENT': return 'Pending Bayar';
      case 'PENDING': return 'Pending';
      case 'FAILED': return 'Gagal';
      case 'REFUNDED': return 'Dikembalikan';
      case 'VOID': return 'Batal';
      case 'UNPAID': return 'Belum Bayar';
      default: return status;
    }
  }

  // Parse tax amount from API response
  static int parseTaxAmount(dynamic taxAmountData) {
    if (taxAmountData == null) return 0;
    
    if (taxAmountData is num) {
      return taxAmountData.toInt();
    } else if (taxAmountData is Map<String, dynamic> && taxAmountData['total'] != null) {
      return (taxAmountData['total'] as num?)?.toInt() ?? 0;
    }
    
    return 0;
  }
}
