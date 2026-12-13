class ApiConstants {
  // static const String baseUrl = 'https://jiaban-shaokao.onrender.com/api';
  static const String baseUrl = 'http://10.178.108.93:3000/api';

  static const String login = '/auth/login';
  static const String me = '/auth/me';
  static const String stockProducts = '/v1/stock/products';
  static const String pinSet = '/v1/users/pin/set';
  static const String pinVerify = '/v1/users/pin/verify';

  // Tax endpoints
  static String taxes(String storeId) => '/stores/$storeId/taxes';
  static String taxById(String storeId, String taxId) =>
      '/stores/$storeId/taxes/$taxId';
}
