import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

/// Service untuk mengkonversi teks Mandarin/China menjadi gambar bitmap
/// Digunakan untuk memastikan karakter Mandarin bisa di-print dengan benar di thermal printer
class ChineseTextToImageService {
  // Cache untuk bitmap yang sudah dirender
  static final Map<String, List<int>> _bitmapCache = {};

  // Deteksi apakah teks mengandung karakter Mandarin/China
  static bool _containsChineseCharacters(String text) {
    final chineseRegex = RegExp(
      r'[\u4E00-\u9FFF]|'
      r'[\u3040-\u309F]|'
      r'[\u30A0-\u30FF]|'
      r'[\uAC00-\uD7AF]',
    );
    return chineseRegex.hasMatch(text);
  }

  /// Check apakah karakter adalah CJK
  static bool _isCJKCharacter(String char) {
    if (char.isEmpty) return false;
    final code = char.codeUnitAt(0);
    // CJK ranges
    if (code >= 0x4E00 && code <= 0x9FFF) return true;
    if (code >= 0x3040 && code <= 0x309F) return true;
    if (code >= 0x30A0 && code <= 0x30FF) return true;
    if (code >= 0xAC00 && code <= 0xD7AF) return true;
    return false;
  }

  /// Convert teks Mandarin menjadi bitmap image (ESC/POS format)
  /// PENTING: Harus dipanggil dari UI context dengan BuildContext
  static Future<List<int>> textToEscPosBitmap({
    required BuildContext context,
    required String text,
    int fontSize = 20,
    int width = 48,
    int height = 48,
  }) async {
    if (!_containsChineseCharacters(text)) {
      return [];
    }

    final cacheKey = '${text}_${fontSize}_${width}_$height';
    
    // Check cache
    if (_bitmapCache.containsKey(cacheKey)) {
      return _bitmapCache[cacheKey]!;
    }

    try {
      // Create picture recorder
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      // Background putih
      canvas.drawRect(
        Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        Paint()..color = Colors.white,
      );

      // Create text painter untuk render Mandarin
      final textPainter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: Colors.black,
            fontSize: fontSize.toDouble(),
            fontFamily: 'SimHei',
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      );

      textPainter.layout(maxWidth: width.toDouble());

      // Center text
      final xOffset = (width.toDouble() - textPainter.width) / 2;
      final yOffset = (height.toDouble() - textPainter.height) / 2;

      textPainter.paint(canvas, Offset(xOffset.clamp(0, double.infinity), yOffset.clamp(0, double.infinity)));

      // Convert picture ke image synchronously
      final picture = recorder.endRecording();
      final image = picture.toImageSync(width, height);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);

      if (byteData == null) {
        return [];
      }

      final bytes = byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      );

      var imageData = img.Image(width: image.width, height: image.height);
      int byteIndex = 0;
      for (int y = 0; y < image.height; y++) {
        for (int x = 0; x < image.width; x++) {
          final r = bytes[byteIndex];
          final g = bytes[byteIndex + 1];
          final b = bytes[byteIndex + 2];
          final a = bytes[byteIndex + 3];
          imageData.setPixelRgba(x, y, r, g, b, a);
          byteIndex += 4;
        }
      }

      final result = _imageToEscPosBytes(imageData);
      _bitmapCache[cacheKey] = result;
      
      return result;
    } catch (e) {
      debugPrint('❌ Error converting Chinese text to image: $e');
      return [];
    }
  }

  /// Convert Text ke ESC/POS bitmap format
  static List<int> _imageToEscPosBytes(img.Image image) {
    const gs = 0x1D;

    // Konversi ke grayscale
    var grayImage = img.grayscale(image);

    // Apply threshold (luminance > 140 = white, else = black)
    for (int y = 0; y < grayImage.height; y++) {
      for (int x = 0; x < grayImage.width; x++) {
        final pixel = grayImage.getPixel(x, y);
        final luminance = img.getLuminance(pixel);
        final newColor =
            luminance > 140 ? img.ColorRgb8(255, 255, 255) : img.ColorRgb8(0, 0, 0);
        grayImage.setPixel(x, y, newColor);
      }
    }

    final width = grayImage.width;
    final height = grayImage.height;
    final bytesPerLine = (width + 7) ~/ 8;

    // Create bitmap data
    final bitmapData = <int>[];

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < bytesPerLine; x++) {
        int byte = 0;
        for (int bit = 0; bit < 8; bit++) {
          final pixelX = x * 8 + bit;
          if (pixelX < width) {
            final pixel = grayImage.getPixel(pixelX, y);
            final luminance = img.getLuminance(pixel);
            // Black pixel (luminance < 128) = bit set to 1
            if (luminance < 128) {
              byte |= 1 << (7 - bit);
            }
          }
        }
        bitmapData.add(byte);
      }
    }

    // Build ESC/POS command
    final bytes = <int>[];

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

    return bytes;
  }

  /// Split text line by line dan convert Mandarin characters to bitmap
  static Future<List<int>> convertTextWithChineseToBytes(
    String text, {
    required BuildContext context,
  }) async {
    final bytes = <int>[];
    const esc = 0x1B;
    const gs = 0x1D;

    // Initialize printer
    bytes.addAll([esc, 0x40]); // ESC @ - Initialize printer

    // Process line by line
    final lines = text.split('\n');
    
    for (final line in lines) {
      // Process setiap karakter di line
      int i = 0;
      while (i < line.length) {
        final char = line[i];
        
        // Check apakah karakter adalah Mandarin/CJK
        if (_isCJKCharacter(char)) {
          // Convert Mandarin character ke bitmap
          final charBytes = await textToEscPosBitmap(
            context: context,
            text: char,
            fontSize: 20,
            width: 48,
            height: 48,
          );
          
          if (charBytes.isNotEmpty) {
            bytes.addAll(charBytes);
          } else {
            // Fallback: send as-is jika conversion gagal
            bytes.addAll(char.codeUnits);
          }
        } else {
          // Normal text character
          bytes.addAll(char.codeUnits);
        }
        i++;
      }
      
      // Line feed
      bytes.add(0x0A);
    }

    // Final line feeds
    bytes.add(0x0A);
    bytes.add(0x0A);
    
    // Cut paper
    bytes.addAll([gs, 0x56, 0x00]);
    
    return bytes;
  }

  /// Split teks untuk print: normal text + Chinese as image
  /// Returns list of print segments dengan type ('text' atau 'image')
  static Future<List<Map<String, dynamic>>> splitTextForPrinting(
    String text, {
    required BuildContext context,
    int fontSize = 20,
  }) async {
    final segments = <Map<String, dynamic>>[];
    final regex = RegExp(
      r'[\u4E00-\u9FFF]|'
      r'[\u3040-\u309F]|'
      r'[\u30A0-\u30FF]|'
      r'[\uAC00-\uD7AF]',
    );

    int lastIndex = 0;
    for (final match in regex.allMatches(text)) {
      // Add preceding text if any
      if (match.start > lastIndex) {
        segments.add({
          'type': 'text',
          'content': text.substring(lastIndex, match.start),
        });
      }

      // Add Chinese character as image
      final imageBytes = await textToEscPosBitmap(
        context: context,
        text: match.group(0)!,
        fontSize: fontSize,
        width: 48,
        height: 48,
      );
      
      if (imageBytes.isNotEmpty) {
        segments.add({
          'type': 'image',
          'content': match.group(0),
          'imageBytes': imageBytes,
        });
      } else {
        // Fallback: jika conversion gagal, tetap kirim text
        segments.add({
          'type': 'text',
          'content': match.group(0),
        });
      }

      lastIndex = match.end;
    }

    // Add remaining text
    if (lastIndex < text.length) {
      segments.add({
        'type': 'text',
        'content': text.substring(lastIndex),
      });
    }

    return segments;
  }
}
