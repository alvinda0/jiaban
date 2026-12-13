import 'package:flutter/services.dart';
import 'dart:typed_data';

class BluetoothPrinterService {
  static const platform = MethodChannel('com.example.jiaban/bluetooth');
  
  /// Send raw bytes to Bluetooth printer
  static Future<bool> printRawBytes({
    required String address,
    required Uint8List data,
  }) async {
    try {
      // Convert Uint8List to List<int> for transmission
      final List<int> bytesList = data.toList();
      
      final bool success = await platform.invokeMethod('printRawData', {
        'address': address,
        'data': bytesList,
      });
      
      return success;
    } on PlatformException catch (e) {
      print('❌ Bluetooth print error: ${e.message}');
      return false;
    } catch (e) {
      print('❌ Unexpected error: $e');
      return false;
    }
  }
  
  /// Check if Bluetooth is enabled
  static Future<bool> isBluetoothEnabled() async {
    try {
      final bool isEnabled = await platform.invokeMethod('isBluetoothEnabled');
      return isEnabled;
    } catch (e) {
      print('❌ Error checking Bluetooth: $e');
      return false;
    }
  }
}
