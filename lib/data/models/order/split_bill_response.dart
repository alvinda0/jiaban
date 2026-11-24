import 'split_bill_model.dart';

class SplitBillResponse {
  final bool success;
  final String message;
  final int status;
  final List<SplitBillModel> data;

  SplitBillResponse({
    required this.success,
    required this.message,
    required this.status,
    required this.data,
  });

  factory SplitBillResponse.fromJson(Map<String, dynamic> json) {
    return SplitBillResponse(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      status: json['status'] ?? 0,
      data: (json['data'] as List<dynamic>?)
              ?.map((item) => SplitBillModel.fromJson(item))
              .toList() ??
          [],
    );
  }
}
