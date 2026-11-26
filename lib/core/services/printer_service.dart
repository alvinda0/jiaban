/// Unified printer service yang mengintegrasikan text receipt -> image -> print
/// Service ini handle conversion dan sending ke printer

import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'image_printer_service.dart';
import 'network_printer_service.dart';

class PrinterService {
  /// Print receipt dengan convert ke image terlebih dahulu
  static Future<bool> printReceiptAsImage({
    required String receiptText,
    required String printerIp,
    required int printerPort,
    double paperWidthMm = 80,
    bool cutPaper = true,
    int copies = 1,
  }) async {
    try {
      debugPrint('Converting receipt to image...');

      // Step 1: Convert receipt text ke image
      final imageData = await ImagePrinterService.convertReceiptToImage(
        receiptText: receiptText,
        paperWidthMm: paperWidthMm,
        dpiScale: 2.0,
      );

      if (imageData == null) {
        debugPrint('Failed to convert receipt to image');
        return false;
      }

      debugPrint('Receipt converted to image (${imageData.length} bytes)');

      // Step 2: Send image ke printer
      return await NetworkPrinterService.sendImageToPrinter(
        printerIp: printerIp,
        printerPort: printerPort,
        imageData: imageData,
        cutPaper: cutPaper,
        copies: copies,
      );
    } catch (e) {
      debugPrint('Error in printReceiptAsImage: $e');
      return false;
    }
  }

  /// Print checker dengan convert ke image terlebih dahulu
  static Future<bool> printCheckerAsImage({
    required String checkerText,
    required String printerIp,
    required int printerPort,
    double paperWidthMm = 80,
    bool cutPaper = true,
    int copies = 1,
  }) async {
    try {
      debugPrint('Converting checker to image...');

      // Step 1: Convert checker text ke image
      final imageData = await ImagePrinterService.convertCheckerToImage(
        checkerText: checkerText,
        paperWidthMm: paperWidthMm,
        dpiScale: 2.0,
      );

      if (imageData == null) {
        debugPrint('Failed to convert checker to image');
        return false;
      }

      debugPrint('Checker converted to image (${imageData.length} bytes)');

      // Step 2: Send image ke printer
      return await NetworkPrinterService.sendImageToPrinter(
        printerIp: printerIp,
        printerPort: printerPort,
        imageData: imageData,
        cutPaper: cutPaper,
        copies: copies,
      );
    } catch (e) {
      debugPrint('Error in printCheckerAsImage: $e');
      return false;
    }
  }

  /// Test printer dengan mengirim test image
  static Future<bool> testPrinterConnection({
    required String printerIp,
    required int printerPort,
  }) async {
    try {
      debugPrint('Testing printer connection...');

      return await NetworkPrinterService.testPrinterConnection(
        printerIp: printerIp,
        printerPort: printerPort,
      );
    } catch (e) {
      debugPrint('Error testing printer: $e');
      return false;
    }
  }

  /// Save receipt image to file untuk debugging/preview
  static Future<String?> saveReceiptImageForDebug({
    required String receiptText,
    required String filename,
    double paperWidthMm = 80,
  }) async {
    try {
      final imageData = await ImagePrinterService.convertReceiptToImage(
        receiptText: receiptText,
        paperWidthMm: paperWidthMm,
        dpiScale: 2.0,
      );

      if (imageData == null) return null;

      final file = await ImagePrinterService.saveImageToFile(
        imageData,
        filename: filename,
      );

      return file?.path;
    } catch (e) {
      debugPrint('Error saving receipt image: $e');
      return null;
    }
  }
}
