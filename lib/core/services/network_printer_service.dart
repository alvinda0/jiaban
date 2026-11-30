/// Service untuk send image ke network printer via ESC/POS over TCP/IP
/// Image akan di-convert ke bitmap format dan dikirim ke printer

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

class NetworkPrinterService {
  static const int defaultPort = 9100;
  static const Duration connectionTimeout = Duration(
    seconds: 3,
  ); // Reduced from 5s
  static const Duration sendTimeout = Duration(seconds: 10);

  /// Send image ke printer via network
  /// Return true jika berhasil, false jika gagal
  /// Dengan timeout 3 detik untuk mencegah blocking
  static Future<bool> sendImageToPrinter({
    required String printerIp,
    required int printerPort,
    required Uint8List imageData,
    bool cutPaper = true,
    int copies = 1,
  }) async {
    Socket? socket;
    try {
      // Connect ke printer dengan timeout 3 detik
      debugPrint('Connecting to printer at $printerIp:$printerPort');
      socket =
          await Socket.connect(
            printerIp,
            printerPort,
            timeout: connectionTimeout,
          ).timeout(
            connectionTimeout,
            onTimeout: () {
              debugPrint('⏱️ Connection timeout to $printerIp:$printerPort');
              throw SocketException(
                'Connection timeout after ${connectionTimeout.inSeconds}s',
              );
            },
          );

      debugPrint('Connected to printer, sending image...');

      // Send untuk setiap copy
      for (int i = 0; i < copies; i++) {
        // Initialize printer
        socket.add(_initializePrinterCommands());

        // Send image ke printer
        final imageCommands = _convertImageToESCPOS(imageData);
        socket.add(imageCommands);

        // Cut paper jika requested
        if (cutPaper) {
          socket.add(_cutPaperCommands());
        }

        // Add feed lines untuk spacing
        socket.add(_feedPaperCommands(lines: 3));
      }

      // Flush dan close
      await socket.flush();

      debugPrint('✅ Image sent successfully to printer');
      return true;
    } on SocketException catch (e) {
      debugPrint('❌ Socket error sending to $printerIp: $e');
      return false;
    } catch (e) {
      debugPrint('❌ Error sending image to printer: $e');
      return false;
    } finally {
      await socket?.close();
    }
  }

  /// Convert image to ESC/POS bitmap commands
  /// Image akan di-resize, convert ke grayscale, dan convert ke monochrome
  static List<int> _convertImageToESCPOS(Uint8List imageData) {
    List<int> commands = [];

    try {
      // Decode image
      final image = img.decodeImage(imageData);
      if (image == null) {
        debugPrint('Failed to decode image');
        return commands;
      }

      // Resize image ke fit printer width (80mm = ~576px)
      final resized = img.copyResize(
        image,
        width: 576,
        height: (image.height * 576 ~/ image.width),
        interpolation: img.Interpolation.linear,
      );

      // Convert ke grayscale
      final grayscale = img.grayscale(resized);

      // Convert ke monochrome (black & white) dengan simple threshold
      final monochrome = _thresholdToMonochrome(grayscale);

      // Convert to ESC/POS raster image format
      commands.addAll(_rasterImageToESCPOS(monochrome));
    } catch (e) {
      debugPrint('Error converting image to ESC/POS: $e');
    }

    return commands;
  }

  /// Convert grayscale image ke monochrome dengan simple threshold
  static img.Image _thresholdToMonochrome(img.Image image) {
    final width = image.width;
    final height = image.height;

    // Create new monochrome image
    final output = img.Image(width: width, height: height);

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final pixel = image.getPixelSafe(x, y);

        // Extract grayscale value
        final gray = pixel.r;

        // Simple threshold: < 128 = black, >= 128 = white
        final color = gray < 128 ? 0 : 255;
        output.setPixelRgba(x, y, color, color, color, 255);
      }
    }

    return output;
  }

  /// Convert monochrome image to ESC/POS raster commands
  static List<int> _rasterImageToESCPOS(img.Image image) {
    List<int> commands = [];
    final width = image.width;
    final height = image.height;

    // ESC/POS: GS v 0 - Print raster image
    // Format: GS v 0 m xL xH yL yH [image data]

    final widthBytes = (width + 7) ~/ 8;
    final xL = widthBytes & 0xFF;
    final xH = (widthBytes >> 8) & 0xFF;
    final yL = height & 0xFF;
    final yH = (height >> 8) & 0xFF;

    // ESC @ - Initialize
    commands.addAll([0x1B, 0x40]);

    // GS v 0 - Raster image (mode: 0 = normal)
    commands.addAll([0x1D, 0x76, 0x30, 0x00, xL, xH, yL, yH]);

    // Convert image to bitmap
    for (int y = 0; y < height; y++) {
      for (int xByte = 0; xByte < widthBytes; xByte++) {
        int byte = 0;
        for (int bit = 0; bit < 8; bit++) {
          final x = xByte * 8 + bit;
          if (x < width) {
            final pixel = image.getPixelSafe(x, y);
            // Check if pixel is black (dark)
            final isBlack = pixel.r < 128;
            if (isBlack) {
              byte |= (0x80 >> bit);
            }
          }
        }
        commands.add(byte);
      }
    }

    return commands;
  }

  /// ESC/POS commands untuk initialize printer
  static List<int> _initializePrinterCommands() {
    List<int> commands = [];

    // ESC @ - Initialize printer
    commands.addAll([0x1B, 0x40]);

    // ESC 2 - Set default line spacing
    commands.addAll([0x1B, 0x32]);

    // ESC a - Align: center (1 = center)
    commands.addAll([0x1B, 0x61, 0x01]);

    return commands;
  }

  /// ESC/POS commands untuk cut paper
  static List<int> _cutPaperCommands() {
    // GS V m - Cut paper (m=0 full cut, m=1 partial cut)
    return [0x1D, 0x56, 0x00];
  }

  /// ESC/POS commands untuk feed paper
  static List<int> _feedPaperCommands({required int lines}) {
    List<int> commands = [];
    // ESC d n - Feed n lines
    commands.addAll([0x1B, 0x64, lines]);
    return commands;
  }

  /// Test connection ke printer (faster timeout: 2 seconds)
  static Future<bool> testPrinterConnection({
    required String printerIp,
    required int printerPort,
  }) async {
    Socket? socket;
    try {
      socket =
          await Socket.connect(
            printerIp,
            printerPort,
            timeout: const Duration(seconds: 2),
          ).timeout(
            const Duration(seconds: 2),
            onTimeout: () {
              debugPrint(
                '⏱️ Test connection timeout to $printerIp:$printerPort',
              );
              throw SocketException('Test connection timeout');
            },
          );

      // Send test command
      socket.add(_initializePrinterCommands());
      socket.add([0x0A, 0x0A]); // Feed 2 lines

      await socket.flush();
      await Future.delayed(const Duration(milliseconds: 500));

      debugPrint(
        '✅ Printer test connection successful: $printerIp:$printerPort',
      );
      return true;
    } catch (e) {
      debugPrint('❌ Printer connection test failed: $printerIp - $e');
      return false;
    } finally {
      await socket?.close();
    }
  }
}
