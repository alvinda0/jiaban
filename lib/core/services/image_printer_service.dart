/// Service untuk convert receipt/checker text ke gambar sebelum print
/// Ini memastikan format dan styling tetap konsisten
/// Support untuk text Mandarin, ESC/POS commands akan dirender ke gambar

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'dart:io';

import 'package:path_provider/path_provider.dart';

class ImagePrinterService {
  /// Convert receipt text string ke Uint8List PNG image
  /// Maintain format yang sama dengan formatter original
  /// Properly handle ESC/POS font size commands
  /// paperWidthMm: lebar kertas dalam mm (default 80mm)
  /// dpiScale: scale faktor untuk kualitas (default 1.5 untuk maintain ukuran font)
  static Future<Uint8List?> convertReceiptToImage({
    required String receiptText,
    double paperWidthMm = 80,
    double dpiScale = 1.5,
    Color backgroundColor = Colors.white,
    Color textColor = Colors.black,
  }) async {
    try {
      debugPrint('🖼️ [IMAGE] Starting image conversion...');

      // 80mm thermal printer standard widths:
      // - 203 DPI: 638.74px ≈ 640px
      // - 180 DPI: 567.72px ≈ 576px (most common thermal standard)
      // - Using 576px as standard for compatibility
      final width = 576; // pixels for 80mm paper @ standard thermal 180 DPI
      final maxTextWidth = width.toDouble(); // Full width, no margin

      debugPrint(
        '🖼️ [IMAGE] Paper width: 576px (80mm @ 180 DPI), dpiScale: $dpiScale',
      );

      // Parse text dan extract font size commands
      final lines = _parseTextWithFontSizes(receiptText);

      debugPrint('🖼️ [IMAGE] Parsed: ${lines.length} lines with font info');

      // Calculate height based on actual content
      double calculatedHeight = 0;
      double maxRequiredWidth = maxTextWidth; // Track if we need wider canvas
      final lineHeight =
          16.0 * dpiScale; // Reduced from 20.0 for tighter spacing

      for (final lineInfo in lines) {
        final fontSize = lineInfo['fontSize'] as double;
        final scaledLineHeight = lineHeight * (fontSize / 12.0);
        calculatedHeight += scaledLineHeight;
      }

      final height = (calculatedHeight + (30 * dpiScale)).toInt();

      debugPrint('🖼️ [IMAGE] Canvas size: ${width}x${height}px');

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      canvas.drawRect(
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        Paint()..color = backgroundColor,
      );

      final textPainter = TextPainter(textDirection: TextDirection.ltr);

      double yOffset = 15 * dpiScale;

      for (final lineInfo in lines) {
        final text = lineInfo['text'] as String;
        final fontSize = lineInfo['fontSize'] as double;

        if (text.isNotEmpty) {
          final displayLine = _processTextLine(text);
          final scaledFontSize = fontSize * dpiScale;
          final scaledLineHeight =
              (16.0 * (fontSize / 12.0)) *
              dpiScale; // Reduced from 20.0 for tighter spacing

          textPainter.text = TextSpan(
            text: displayLine,
            style: TextStyle(
              color: textColor,
              fontSize: scaledFontSize,
              fontFamily: 'monospace', // Use system default monospace
              height: 1.2,
              fontWeight: fontSize > 12 ? FontWeight.bold : FontWeight.normal,
              locale: const Locale('zh', 'CN'),
              letterSpacing: 0, // Ensure no extra spacing
            ),
          );

          // Layout dengan softWrap untuk handle long text
          // Don't restrict to maxWidth - let text flow naturally
          textPainter.layout(
            maxWidth: double.infinity,
          ); // Allow full text to render

          debugPrint(
            '🖼️ [IMAGE] Line (${fontSize}pt): "$displayLine" -> width: ${textPainter.width.toStringAsFixed(2)}px / ${maxTextWidth}px',
          );

          textPainter.paint(canvas, Offset(0, yOffset));

          yOffset += scaledLineHeight;
        } else {
          yOffset += (16.0 * dpiScale) * 0.7; // Reduced from 20.0
        }
      }

      debugPrint('🖼️ [IMAGE] Rendered all lines');

      final picture = recorder.endRecording();
      final image = await picture.toImage(width, height);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

      final uint8list = byteData?.buffer.asUint8List();
      debugPrint(
        '🖼️ [IMAGE] Image conversion complete: ${uint8list?.length} bytes',
      );

      return uint8list;
    } catch (e) {
      debugPrint('🖼️ [IMAGE ERROR] Error converting receipt to image: $e');
      return null;
    }
  }

  /// Convert checker text ke gambar
  static Future<Uint8List?> convertCheckerToImage({
    required String checkerText,
    double paperWidthMm = 80,
    double dpiScale = 1.5,
  }) async {
    return convertReceiptToImage(
      receiptText: checkerText,
      paperWidthMm: paperWidthMm,
      dpiScale: dpiScale,
    );
  }

  /// Parse text dengan font size tracking dari ESC/POS commands
  /// Return list of map dengan {text, fontSize}
  /// Support Mandarin characters tetap preserved
  static List<Map<String, dynamic>> _parseTextWithFontSizes(String text) {
    final lines = text.split('\n');
    final result = <Map<String, dynamic>>[];

    double currentFontSize = 12.0; // Default size

    for (final line in lines) {
      // Extract font size commands
      // Priority: check combinations first
      if (line.contains('\u001B\u0021\u0030') &&
          line.contains('\u001B\u0021\u0010')) {
        // Extra large (combine large + double = 48pt)
        currentFontSize = 48.0;
      } else if (line.contains('\u001B\u0021\u0030')) {
        // \u001B\u0021\u0030 = Large size (2x height + 2x width = 24pt)
        currentFontSize = 24.0;
      } else if (line.contains('\u001B\u0021\u0010')) {
        // \u001B\u0021\u0010 = Double size
        currentFontSize = 24.0;
      } else if (line.contains('\u001B\u0021\u0000')) {
        // \u001B\u0021\u0000 = Normal size
        currentFontSize = 12.0;
      }

      // Clean ESC/POS commands but keep text
      String cleanedLine = line
          .replaceAll(RegExp(r'\x1B\x21[\x00\x10\x30]'), '')
          .replaceAll(RegExp(r'\x1B[\x40\x61]'), '')
          .replaceAll(RegExp(r'\x1D\x56\x00'), '')
          .replaceAll(RegExp(r'[\x00-\x08\x0B-\x1F\x7F]'), '');

      result.add({'text': cleanedLine, 'fontSize': currentFontSize});
    }

    return result;
  }

  /// Clean ESC/POS commands dari text untuk rendering
  /// Return hanya text content tanpa control characters
  /// KEEP Mandarin characters - jangan di-strip!
  static String _cleanESCPOSCommands(String text) {
    String cleaned = text
        .replaceAll(RegExp(r'\x1B\x21[\x00\x10\x30]'), '')
        .replaceAll(RegExp(r'\x1B[\x40\x61]'), '')
        .replaceAll(RegExp(r'\x1D\x56\x00'), '')
        .replaceAll(RegExp(r'\x0A\x0A\x0A'), '\n')
        .replaceAll(RegExp(r'[\x00-\x08\x0B-\x1F\x7F]'), '');

    return cleaned;
  }

  /// Process text line untuk adjust formatting
  static String _processTextLine(String line) {
    String processed = line;
    processed = processed.replaceAll(RegExp(r'\s+$'), '');
    return processed;
  }

  /// Save image ke file untuk debugging atau caching
  static Future<File?> saveImageToFile(
    Uint8List imageData, {
    required String filename,
  }) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/receipts/$filename');

      await file.parent.create(recursive: true);
      await file.writeAsBytes(imageData);

      return file;
    } catch (e) {
      debugPrint('Error saving image: $e');
      return null;
    }
  }

  static List<int> convertImageToESCPOS(Uint8List imageData) {
    List<int> commands = [];
    commands.addAll([0x1B, 0x40]);
    commands.addAll([0x1B, 0x61, 0x01]);
    return commands;
  }
}
