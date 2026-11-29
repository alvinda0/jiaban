import 'package:flutter/foundation.dart';

// Global helper to parse integer from dynamic value
int _parseIntValue(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is double) return value.toInt();
  if (value is String) {
    value = value.trim();
    final parsed = double.tryParse(value);
    return parsed?.toInt() ?? 0;
  }
  return 0;
}

class SalesReportModel {
  final SalesReportPeriod period;
  final SalesReportSummary summary;
  final List<SalesProductItem> products;
  final List<SalesDiscountItem> discounts;
  final List<SalesTaxItem> taxes;
  final List<SalesPaymentMethodItem> paymentMethods;

  SalesReportModel({
    required this.period,
    required this.summary,
    required this.products,
    required this.discounts,
    required this.taxes,
    required this.paymentMethods,
  });

  factory SalesReportModel.fromJson(Map<String, dynamic> json) {
    return SalesReportModel(
      period: SalesReportPeriod.fromJson(json['period'] ?? {}),
      summary: SalesReportSummary.fromJson(json['summary'] ?? {}),
      products:
          (json['products'] as List<dynamic>?)
              ?.map((e) => SalesProductItem.fromJson(e))
              .toList() ??
          [],
      discounts:
          (json['discounts'] as List<dynamic>?)
              ?.map((e) => SalesDiscountItem.fromJson(e))
              .toList() ??
          [],
      taxes:
          (json['taxes'] as List<dynamic>?)
              ?.map((e) => SalesTaxItem.fromJson(e))
              .toList() ??
          [],
      paymentMethods:
          (json['payment_methods'] as List<dynamic>?)
              ?.map((e) => SalesPaymentMethodItem.fromJson(e))
              .toList() ??
          [],
    );
  }
}

class SalesReportPeriod {
  final String dateFrom;
  final String dateTo;
  final String timeFrom;
  final String timeTo;

  SalesReportPeriod({
    required this.dateFrom,
    required this.dateTo,
    required this.timeFrom,
    required this.timeTo,
  });

  factory SalesReportPeriod.fromJson(Map<String, dynamic> json) {
    return SalesReportPeriod(
      dateFrom: json['date_from'] ?? '',
      dateTo: json['date_to'] ?? '',
      timeFrom: json['time_from'] ?? '00:00:00',
      timeTo: json['time_to'] ?? '23:59:59',
    );
  }
}

class SalesReportSummary {
  final int totalOrders;
  final int totalSubtotal;
  final int totalDiscount;
  final int totalServiceCharge;
  final int totalTax;
  final int totalRounding;
  final int totalGrandTotal;
  final int avgOrderValue;
  final int totalGrandTotalAfterComplimentary;
  final int totalComplimentaryAmount;

  SalesReportSummary({
    required this.totalOrders,
    required this.totalSubtotal,
    required this.totalDiscount,
    required this.totalServiceCharge,
    required this.totalTax,
    required this.totalRounding,
    required this.totalGrandTotal,
    required this.avgOrderValue,
    required this.totalGrandTotalAfterComplimentary,
    required this.totalComplimentaryAmount,
  });

  factory SalesReportSummary.fromJson(Map<String, dynamic> json) {
    return SalesReportSummary(
      totalOrders: _parseIntValue(json['total_orders']),
      totalSubtotal: _parseIntValue(json['total_subtotal']),
      totalDiscount: _parseIntValue(json['total_discount']),
      totalServiceCharge: _parseIntValue(json['total_service_charge']),
      totalTax: _parseIntValue(json['total_tax']),
      totalRounding: _parseIntValue(json['total_rounding']),
      totalGrandTotal: _parseIntValue(json['total_grand_total']),
      avgOrderValue: _parseIntValue(json['avg_order_value']),
      totalGrandTotalAfterComplimentary: _parseIntValue(
        json['total_grand_total_after_complimentary'],
      ),
      totalComplimentaryAmount: _parseIntValue(json['total_complimentary']),
    );
  }
}

class SalesProductItem {
  final String? productId; // Changed from int? to String? (UUID)
  final String productName;
  final int totalQty;
  final int unitPrice;
  final int subtotal;
  final int itemDiscount;

  SalesProductItem({
    this.productId,
    required this.productName,
    required this.totalQty,
    required this.unitPrice,
    required this.subtotal,
    required this.itemDiscount,
  });

  factory SalesProductItem.fromJson(Map<String, dynamic> json) {
    return SalesProductItem(
      productId: json['product_id']?.toString(), // Convert to String
      productName: json['product_name'] ?? '',
      totalQty: _parseIntValue(json['total_qty']),
      unitPrice: _parseIntValue(json['unit_price']),
      subtotal: _parseIntValue(json['subtotal']),
      itemDiscount: _parseIntValue(json['item_discount']),
    );
  }
}

class SalesDiscountItem {
  final String discountName;
  final String type;
  final String appliedStage;
  final int totalAmount;
  final int usageCount;

  SalesDiscountItem({
    required this.discountName,
    required this.type,
    required this.appliedStage,
    required this.totalAmount,
    required this.usageCount,
  });

  factory SalesDiscountItem.fromJson(Map<String, dynamic> json) {
    return SalesDiscountItem(
      discountName: json['discount_name'] ?? '',
      type: json['type'] ?? '',
      appliedStage: json['applied_stage'] ?? '',
      totalAmount: _parseIntValue(json['total_amount']),
      usageCount: _parseIntValue(json['usage_count']),
    );
  }
}

class SalesTaxItem {
  final String taxCode;
  final int taxRate;
  final int totalBase;
  final int totalTax;

  SalesTaxItem({
    required this.taxCode,
    required this.taxRate,
    required this.totalBase,
    required this.totalTax,
  });

  factory SalesTaxItem.fromJson(Map<String, dynamic> json) {
    return SalesTaxItem(
      taxCode: json['tax_code'] ?? '',
      taxRate: _parseIntValue(json['tax_rate']),
      totalBase: _parseIntValue(json['total_base']),
      totalTax: _parseIntValue(json['total_tax']),
    );
  }
}

class SalesPaymentMethodItem {
  final String paymentMethod;
  final String paymentType;
  final int transactionCount;
  final int totalAmount;

  SalesPaymentMethodItem({
    required this.paymentMethod,
    required this.paymentType,
    required this.transactionCount,
    required this.totalAmount,
  });

  factory SalesPaymentMethodItem.fromJson(Map<String, dynamic> json) {
    return SalesPaymentMethodItem(
      paymentMethod: json['payment_method'] ?? '',
      paymentType: json['payment_type'] ?? '',
      transactionCount: _parseIntValue(json['transaction_count']),
      totalAmount: _parseIntValue(json['total_amount']),
    );
  }
}
