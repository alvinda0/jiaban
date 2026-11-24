import 'package:dio/dio.dart';
import '../../core/network/dio_client.dart';
import '../models/qris/qris_payment_response.dart';

class QrisRepository {
  final DioClient _dioClient;

  QrisRepository(this._dioClient);

  Future<QrisPaymentResponse> initiatePayment(String orderId) async {
    try {
      final response = await _dioClient.dio.post(
        '/qris/orders/$orderId/payment',
      );

      return QrisPaymentResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to initiate QRIS payment');
    }
  }

  Future<QrisStatusResponse> checkPaymentStatus(String orderId) async {
    try {
      final response = await _dioClient.dio.get(
        '/public/qris/orders/$orderId/status',
      );

      return QrisStatusResponse.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(
          e.response?.data['message'] ?? 'Failed to check payment status');
    }
  }
}
