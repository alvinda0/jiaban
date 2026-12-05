/// Service untuk send image ke network printer via ESC/POS over TCP/IP
/// Image akan di-convert ke bitmap format dan dikirim ke printer

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

class NetworkPrinterService {
  static const int defaultPort = 9100;
  static const Duration connectionTimeout = Duration(seconds: 10);
  static const Duration sendTimeout = Duration(seconds: 15);

  static Future<bool> sendImageToPrinter({
    required String printerIp,
    required int printerPort,
    required Uint8List imageData,
    bool cutPaper = true,
    int copies = 1,
  }) async {
    Socket? socket;

    // List of ports to try: start with configured port, then try common printer ports
    final List<int> portsToTry = [
      printerPort,
      9100, // Most common thermal printer port
      515, // LPR (Line Printer Remote)
      631, // IPP (Internet Printing Protocol)
      80, // HTTP
      8080, // HTTP alternative
      9000, // Alternative thermal printer port
    ];

    // Remove duplicates while maintaining order
    final uniquePorts = <int>[];
    for (var port in portsToTry) {
      if (!uniquePorts.contains(port)) {
        uniquePorts.add(port);
      }
    }

    String lastError = '';

    for (final tryPort in uniquePorts) {
      try {
        // Connect ke printer dengan timeout 10 detik
        debugPrint('🔌 Trying to connect to $printerIp:$tryPort');
        socket =
            await Socket.connect(
              printerIp,
              tryPort,
              timeout: connectionTimeout,
            ).timeout(
              connectionTimeout,
              onTimeout: () {
                debugPrint(
                  '⏱️ Connection timeout to $printerIp:$tryPort after ${connectionTimeout.inSeconds}s',
                );
                throw SocketException(
                  'Connection timeout after ${connectionTimeout.inSeconds}s',
                );
              },
            );

        debugPrint(
          '🔌 ✅ Connected to printer on port $tryPort, preparing image...',
        );

        // Build all commands ONCE (avoid multiple socket.add calls)
        final allCommands = <int>[];

        // Send untuk setiap copy
        for (int i = 0; i < copies; i++) {
          // Initialize printer
          allCommands.addAll(_initializePrinterCommands());

          // Send image ke printer
          final imageCommands = _convertImageToESCPOS(imageData);
          allCommands.addAll(imageCommands);

          // Cut paper jika requested
          if (cutPaper) {
            allCommands.addAll(_cutPaperCommands());
          }

          // Add feed lines untuk spacing
          allCommands.addAll(_feedPaperCommands(lines: 3));
        }

        // Send ALL commands sekaligus (single write operation)
        debugPrint(
          '📤 Sending ${allCommands.length} bytes to printer on port $tryPort...',
        );
        socket.add(allCommands);

        // Flush dan ensure data dikirim
        await socket.flush();
        debugPrint('📤 ✅ All data flushed to printer on port $tryPort');

        // Wait sebentar untuk printer process (IMPORTANT! Printer perlu waktu untuk render & print)
        await Future.delayed(const Duration(milliseconds: 300));

        // Properly close socket - jangan destroy langsung
        await socket.close();
        debugPrint('🔌 ✅ Socket closed properly on port $tryPort');

        debugPrint('✅ Image sent successfully to printer on port $tryPort');
        return true;
      } on SocketException catch (e) {
        lastError = e.toString();
        debugPrint('❌ Port $tryPort failed: Socket error to $printerIp - $e');
        try {
          await socket?.close();
        } catch (_) {}
        continue;
      } catch (e) {
        lastError = e.toString();
        debugPrint(
          '❌ Port $tryPort failed: Error sending image to printer - $e',
        );
        try {
          await socket?.close();
        } catch (_) {}
        continue;
      }
    }

    // All ports failed
    debugPrint(
      '❌ All ports failed for $printerIp. Tried: ${uniquePorts.join(", ")}. Last error: $lastError',
    );
    return false;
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

    // Simple: just convert to bitmap dan kirim
    // ESC/POS: GS v 0 - Print raster image
    final widthBytes = (width + 7) ~/ 8;

    // Calculate dimensions
    final xL = widthBytes & 0xFF;
    final xH = (widthBytes >> 8) & 0xFF;
    final yL = height & 0xFF;
    final yH = (height >> 8) & 0xFF;

    // GS v 0 - Raster image (mode 0 = normal)
    commands.addAll([0x1D, 0x76, 0x30, 0x00]);
    commands.addAll([xL, xH, yL, yH]);

    // Convert image to bitmap (1 bit per pixel)
    for (int y = 0; y < height; y++) {
      for (int xByte = 0; xByte < widthBytes; xByte++) {
        int byte = 0;
        for (int bit = 0; bit < 8; bit++) {
          final x = xByte * 8 + bit;
          if (x < width) {
            final pixel = image.getPixelSafe(x, y);
            // Black = 1, White = 0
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

    // ESC @ - Initialize printer (RESET)
    commands.addAll([0x1B, 0x40]);

    // ESC ! - Set print mode: 0x00 = normal (font size, weight, etc)
    commands.addAll([0x1B, 0x21, 0x00]);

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
    // LF - Line feed (0x0A)
    for (int i = 0; i < lines; i++) {
      commands.add(0x0A);
    }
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
      socket.add([0x0A]); // Single line feed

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
