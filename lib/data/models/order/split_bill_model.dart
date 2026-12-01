class SplitBillModel {
  final String id;
  final String name;
  final String status;
  final int subtotal;
  final int discountAmount;
  final int serviceChargeAmount;
  final int taxAmount;
  final int amount;
  final int paidAmount;
  final bool complimentary;
  final String notes;
  final List<SplitBillItem> items;
  final String? paymentMethod;
  final List<BillPayment> payments; // List of payments for this bill

  SplitBillModel({
    required this.id,
    required this.name,
    required this.status,
    required this.subtotal,
    required this.discountAmount,
    required this.serviceChargeAmount,
    required this.taxAmount,
    required this.amount,
    required this.paidAmount,
    required this.complimentary,
    required this.notes,
    required this.items,
    this.paymentMethod,
    this.payments = const [],
  });

  factory SplitBillModel.fromJson(Map<String, dynamic> json) {
    // Helper to parse amount safely (string atau int to int)
    int parseAmount(dynamic value) {
      if (value == null) return 0;
      if (value is int) return value;
      if (value is double) return value.toInt();
      if (value is String) {
        final parsed = double.tryParse(value);
        return parsed?.toInt() ?? 0;
      }
      return 0;
    }

    // Parse items - handle both array and number (count)
    List<SplitBillItem> parseItems(dynamic itemsData) {
      if (itemsData == null) return [];

      // If items is a number (item count), return empty list
      if (itemsData is num) return [];

      // If items is a list, parse each item
      if (itemsData is List) {
        return itemsData.map((item) => SplitBillItem.fromJson(item)).toList();
      }

      return [];
    }

    return SplitBillModel(
      id: json['id'] ?? '',
      name: json['name'] ?? json['label'] ?? '',
      status: json['status'] ?? '',
      subtotal: parseAmount(json['subtotal']),
      discountAmount: parseAmount(
        json['discount_amount'] ?? json['discount_total'],
      ),
      serviceChargeAmount: parseAmount(
        json['service_charge_amount'] ?? json['service_charge_total'],
      ),
      taxAmount: parseAmount(json['tax_amount'] ?? json['tax_total']),
      amount: parseAmount(json['amount'] ?? json['grand_total']),
      paidAmount: parseAmount(json['paid_amount'] ?? json['paid_total']),
      complimentary: json['complimentary'] ?? json['is_complimentary'] ?? false,
      notes: json['notes'] ?? '',
      paymentMethod: json['payment_method'],
      items: parseItems(json['items']),
      payments:
          (json['payments'] as List<dynamic>?)
              ?.map((p) => BillPayment.fromJson(p))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'complimentary': complimentary,
      'notes': notes,
      'items': items.map((item) => item.toJson()).toList(),
    };
  }
}

class BillPayment {
  final String id;
  final String paymentMethodName;
  final String paymentMethodType;
  final int amount;
  final int? tenderedAmount;
  final int? changeAmount;
  final String? paidAt;

  BillPayment({
    required this.id,
    required this.paymentMethodName,
    required this.paymentMethodType,
    required this.amount,
    this.tenderedAmount,
    this.changeAmount,
    this.paidAt,
  });

  factory BillPayment.fromJson(Map<String, dynamic> json) {
    int? parseOptionalAmount(dynamic value) {
      if (value == null) return null;
      if (value is num) return value.toInt();
      if (value is String) {
        final parsed = double.tryParse(value);
        return parsed?.toInt();
      }
      return null;
    }

    return BillPayment(
      id: json['id'] ?? '',
      paymentMethodName:
          json['payment_method_name'] ?? json['payment_method_type'] ?? '',
      paymentMethodType: json['payment_method_type'] ?? '',
      amount: parseOptionalAmount(json['amount']) ?? 0,
      tenderedAmount: parseOptionalAmount(json['tendered_amount']),
      changeAmount: parseOptionalAmount(json['change_amount']),
      paidAt: json['paid_at'],
    );
  }
}

class SplitBillItem {
  final String orderDetailId;
  final String? productName; // Add product name from backend
  final int quantity;
  final int unitPrice;
  final int? totalPrice;

  SplitBillItem({
    required this.orderDetailId,
    this.productName,
    required this.quantity,
    required this.unitPrice,
    this.totalPrice,
  });

  factory SplitBillItem.fromJson(Map<String, dynamic> json) {
    return SplitBillItem(
      orderDetailId: json['order_item_id'] ?? json['order_detail_id'] ?? '',
      productName: json['product_name'], // Parse from backend
      quantity: json['qty'] ?? json['quantity'] ?? 0,
      unitPrice: json['unit_price'] ?? 0,
      totalPrice: json['amount'] ?? json['total_price'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'order_detail_id': orderDetailId,
      'quantity': quantity,
      'unit_price': unitPrice,
    };
  }
}
