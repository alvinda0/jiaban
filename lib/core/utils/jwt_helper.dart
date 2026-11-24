import 'dart:convert';

class JwtHelper {
  static Map<String, dynamic>? decodeToken(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) {
        return null;
      }

      final payload = parts[1];
      final normalized = base64Url.normalize(payload);
      final decoded = utf8.decode(base64Url.decode(normalized));
      return json.decode(decoded) as Map<String, dynamic>;
    } catch (e) {
      print('Error decoding JWT: $e');
      return null;
    }
  }

  static String? extractStoreId(String token) {
    print('🔍 Extracting store_id from token...');
    final payload = decodeToken(token);
    
    if (payload == null) {
      return null;
    }

    final storeId = payload['store_id'] as String?;
    
    if (storeId != null && 
        storeId.isNotEmpty && 
        storeId != '00000000-0000-0000-0000-000000000000') {
      return storeId;
    }
    return null;
  }
}
