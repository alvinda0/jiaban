class OrderDetail {
  final String id;
  final String orderNumber;
  final String storeId;
  final String storeName;
  final String customerName;
  final String customerPhone;
  final String tableNumber;
  final String orderMethod;
  final String status;
  final String dishStatus;
  final int baseAmount;
  final double discountRate;
  final int discountAmount;
  final double taxRate;
  final int taxAmount;
  final List<TaxItem> taxes; // New field for individual tax items
  final List<DiscountItem> discounts; // New field for individual discount items
  final int adjustmentAmount; // New field for adjustment amount
  final int totalAmount;
  final String notes;
  final String promoCode;
  final String referralCode;
  final String commissionStatus;
  final String createdAt;
  final List<OrderDetailItem> items;
  final List<PaymentMethod> paymentMethods;
  final String? paymentGroupId; // New field for payment group ID

  OrderDetail({
    required this.id,
    required this.orderNumber,
    required this.storeId,
    required this.storeName,
    required this.customerName,
    required this.customerPhone,
    required this.tableNumber,
    required this.orderMethod,
    required this.status,
    required this.dishStatus,
    required this.baseAmount,
    required this.discountRate,
    required this.discountAmount,
    required this.taxRate,
    required this.taxAmount,
    this.taxes = const [], // Default empty list
    this.discounts = const [], // Default empty list
    this.adjustmentAmount = 0, // Default to 0
    required this.totalAmount,
    required this.notes,
    required this.promoCode,
    required this.referralCode,
    required this.commissionStatus,
    required this.createdAt,
    required this.items,
    required this.paymentMethods,
    this.paymentGroupId, // Optional payment group ID
  });

  factory OrderDetail.fromJson(Map<String, dynamic> json) {
    // Check if this is new API format (has fields like subtotal, discount_total, grand_total as strings)
    final hasNewFormat =
        json['subtotal'] != null && json['grand_total'] != null;

    // Check if this is v2 format (has nested store, customer, fulfillment objects)
    final isV2Format =
        json['store'] is Map ||
        json['customer'] is Map ||
        json['fulfillment'] is Map;

    if (hasNewFormat) {
      // Handle new API response format from /stores/{store_id}/orders/{order_id}/details
      double parseAmount(dynamic value) {
        if (value == null) return 0;
        if (value is num) {
          final doubleVal = value.toDouble();
          // Sanitize Infinity and NaN to 0
          return (doubleVal.isFinite) ? doubleVal : 0;
        }
        if (value is String) {
          final parsed = double.tryParse(value) ?? 0;
          return (parsed.isFinite) ? parsed : 0;
        }
        return 0;
      }

      final subtotal = parseAmount(json['subtotal']).toInt();
      final discountTotal = parseAmount(json['discount_total']).toInt();
      final taxTotal = parseAmount(json['tax_total']).toInt();
      final serviceChargeTotal = parseAmount(json['service_charge_total'])
          .toInt();
      final grandTotal = parseAmount(json['grand_total']).toInt();

      // Parse taxes array
      final taxesArray = json['taxes'] as List?;
      List<TaxItem> taxItems = [];
      double totalTaxRate = 0.0;

      if (taxesArray != null) {
        for (var tax in taxesArray) {
          final amount = parseAmount(tax['amount']).toInt();
          final rate = parseAmount(tax['rate']);
          totalTaxRate += rate;
          taxItems.add(
            TaxItem(
              name: tax['tax_name'] ?? tax['code'] ?? 'Tax',
              rate: rate,
              amount: amount,
            ),
          );
        }
      }

      // Parse discounts array
      final discountsArray = json['discounts'] as List?;
      List<DiscountItem> discountItems = [];
      if (discountsArray != null) {
        for (var discount in discountsArray) {
          final amount = parseAmount(discount['amount']).toInt();
          final value = parseAmount(discount['value']);
          discountItems.add(
            DiscountItem(
              name: discount['name'] ?? 'Discount',
              type: discount['type'] ?? 'fixed',
              value: value,
              amount: amount,
            ),
          );
        }
      }

      // Parse items
      final itemsArray = json['items'] as List?;
      List<OrderDetailItem> orderItems = [];
      if (itemsArray != null) {
        for (var item in itemsArray) {
          // Parse variants for each item
          List<OrderItemVariant>? variants;
          if (item['variants'] != null && item['variants'] is List) {
            variants = (item['variants'] as List)
                .map((v) => OrderItemVariant.fromJson(v))
                .toList();
          }

          orderItems.add(
            OrderDetailItem(
              id: item['id'] ?? '',
              productId: item['product_id'] ?? '',
              productName: item['product_name'] ?? '',
              categoryId: item['category_id'] ?? item['category'] ?? '',
              categoryName: item['category_name'] ?? '',
              quantity: parseAmount(item['qty']).toInt(),
              unitPrice: parseAmount(item['unit_price']).toInt(),
              totalPrice: parseAmount(item['line_total']).toInt(),
              hpp: 0,
              note: item['notes'] ?? '',
              imageUrl: '',
              status: item['status'] ?? 'pending',
              cancelReason: item['void_reason'] ?? '',
              cancelledAt: null,
              mergedFromOrderNumber: item['merged_from_order_number'],
              variants: variants, // Add variants here
            ),
          );
        }
      }

      // Parse payments
      final paymentsArray = json['payments'] as List?;
      List<PaymentMethod> payments = [];
      if (paymentsArray != null) {
        for (var payment in paymentsArray) {
          payments.add(
            PaymentMethod(
              method:
                  payment['payment_method_name'] ??
                  payment['payment_method_type'] ??
                  '',
              amount: parseAmount(payment['amount']).toInt(),
              totalAmount: parseAmount(payment['amount']).toInt(),
              status: payment['status'] ?? 'paid',
            ),
          );
        }
      }

      return OrderDetail(
        id: json['id'] ?? '',
        orderNumber: json['order_number'] ?? '',
        storeId: json['store_id'] ?? '',
        storeName: '',
        customerName: json['customer_name'] ?? '',
        customerPhone: json['customer_phone'] ?? '-',
        tableNumber: json['table_number']?.toString() ?? '0',
        orderMethod: (json['order_type'] as String? ?? 'dine_in').toUpperCase(),
        status: json['status'] ?? '',
        dishStatus: json['status'] ?? '',
        baseAmount: subtotal,
        discountRate: subtotal > 0
            ? (((discountTotal * 100.0) / subtotal).isFinite
                  ? ((discountTotal * 100.0) / subtotal)
                  : 0.0)
            : 0.0,
        discountAmount: discountTotal,
        taxRate: totalTaxRate,
        taxAmount: taxTotal + serviceChargeTotal,
        taxes: taxItems,
        discounts: discountItems,
        adjustmentAmount: parseAmount(json['rounding']).toInt(),
        totalAmount: grandTotal,
        notes: json['notes'] ?? '',
        promoCode: '',
        referralCode: '',
        commissionStatus: '',
        createdAt: json['created_at'] ?? '',
        items: orderItems,
        paymentMethods: payments,
        paymentGroupId: null,
      );
    }

    if (isV2Format) {
      // Handle v2 API response format
      final store = json['store'] as Map<String, dynamic>?;
      final customer = json['customer'] as Map<String, dynamic>?;
      final fulfillment = json['fulfillment'] as Map<String, dynamic>?;
      final amounts = json['amounts'] as Map<String, dynamic>?;
      final metadataV2 = json['metadata'] as Map<String, dynamic>?;

      // Parse amounts structure for v2
      final subtotal = (amounts?['subtotal'] ?? 0).toInt();
      final grandTotal = (amounts?['grand_total'] ?? 0).toInt();

      // Parse discounts array
      final discounts = amounts?['discounts'] as List?;
      int totalDiscountAmount = 0;
      List<DiscountItem> discountItemsV2 = [];
      if (discounts != null) {
        for (var discount in discounts) {
          final amount = ((discount['amount'] ?? 0) as num).toInt();
          final value = ((discount['value'] ?? 0) as num).toDouble();
          totalDiscountAmount += amount;
          discountItemsV2.add(
            DiscountItem(
              name: discount['name'] ?? 'Discount',
              type: discount['type'] ?? 'fixed',
              value: value,
              amount: amount,
            ),
          );
        }
      }

      // Parse taxes array
      final taxes = amounts?['taxes'] as List?;
      int totalTaxAmount = 0;
      double totalTaxRate = 0.0;
      List<TaxItem> taxItems = [];

      if (taxes != null) {
        // Use taxes array when available
        for (var tax in taxes) {
          final amount = ((tax['amount'] ?? 0) as num).toInt();
          final rate = ((tax['rate'] ?? 0) as num).toDouble();
          totalTaxAmount += amount;
          totalTaxRate += rate;
          taxItems.add(
            TaxItem(name: tax['name'] ?? '', rate: rate, amount: amount),
          );
        }
      } else {
        // Fallback to payment_methods tax_amount when taxes is null
        final paymentMethods = json['payment_methods'] as List?;
        if (paymentMethods != null) {
          for (var payment in paymentMethods) {
            // Parse tax_amount - it can be either a number or an object with 'total' property
            int taxAmount = 0;
            final taxAmountData = payment['tax_amount'];
            if (taxAmountData is num) {
              taxAmount = taxAmountData.toInt();
            } else if (taxAmountData is Map<String, dynamic> &&
                taxAmountData['total'] != null) {
              taxAmount = (taxAmountData['total'] as num?)?.toInt() ?? 0;
            }

            if (taxAmount > 0) {
              totalTaxAmount += taxAmount;
              // Since we don't have rate info, we'll calculate it based on subtotal
              if (subtotal > 0) {
                final rate = (taxAmount * 100.0) / subtotal;
                totalTaxRate += rate;
                taxItems.add(
                  TaxItem(name: 'Tax', rate: rate, amount: taxAmount),
                );
              }
            }
          }
        }
      }

      // Parse adjustment amount
      final adjustmentAmount = (amounts?['adjustment'] ?? 0).toInt();

      return OrderDetail(
        id: json['id'] ?? '',
        orderNumber: json['order_number'] ?? '',
        storeId: store?['id'] ?? '',
        storeName: store?['name'] ?? '',
        customerName: customer?['name'] ?? '',
        customerPhone: customer?['phone'] ?? customer?['telephone'] ?? '',
        tableNumber: fulfillment?['table_number']?.toString() ?? '0',
        orderMethod: fulfillment?['method'] ?? '',
        status: json['status'] ?? '',
        dishStatus: json['status'] ?? '',
        baseAmount: subtotal,
        discountRate: subtotal > 0
            ? ((totalDiscountAmount * 100.0) / subtotal)
            : 0.0,
        discountAmount: totalDiscountAmount,
        taxRate: totalTaxRate,
        taxAmount: totalTaxAmount,
        taxes: taxItems,
        discounts: discountItemsV2,
        adjustmentAmount: adjustmentAmount,
        totalAmount: _calculateTotalAmount(
          json,
          grandTotal,
        ), // Use helper function
        notes: json['notes'] ?? '',
        promoCode: json['promo_code'] ?? '',
        referralCode: json['referral_code'] ?? '',
        commissionStatus: json['commission_status'] ?? '',
        createdAt: metadataV2?['created_at'] ?? json['created_at'] ?? '',
        items: json['items'] != null
            ? (json['items'] as List)
                  .map((e) => OrderDetailItem.fromJson(e))
                  .toList()
            : [],
        paymentMethods: json['payment_methods'] != null
            ? (json['payment_methods'] as List)
                  .map((e) => PaymentMethod.fromJson(e))
                  .toList()
            : [],
        paymentGroupId: json['payment_group_id'], // Extract payment group ID
      );
    }

    // Parse amounts - handle both new nested structure and old flat structure (v1)
    final amounts = json['amounts'] as Map<String, dynamic>?;

    int baseAmount;
    if (amounts != null && amounts['base'] != null) {
      baseAmount = (amounts['base'] as num).toInt();
    } else if (json['base_amount'] != null) {
      baseAmount = (json['base_amount'] as num).toInt();
    } else {
      baseAmount = 0;
    }

    int discountAmount;
    double discountRate;
    List<DiscountItem> discountItemsV1 = [];
    if (amounts != null && amounts['discount'] != null) {
      final discount = amounts['discount'] as Map<String, dynamic>;
      discountAmount = ((discount['amount'] ?? 0) as num).toInt();
      discountRate = ((discount['rate'] ?? 0) as num).toDouble();
    } else {
      discountAmount = json['discount_amount'] != null
          ? (json['discount_amount'] as num).toInt()
          : 0;
      discountRate = json['discount_rate'] != null
          ? (json['discount_rate'] as num).toDouble()
          : 0.0;
    }

    int taxAmount;
    double taxRate;
    if (amounts != null && amounts['tax'] != null) {
      final tax = amounts['tax'] as Map<String, dynamic>;
      taxAmount = ((tax['amount'] ?? 0) as num).toInt();
      taxRate = ((tax['rate'] ?? 0) as num).toDouble();
    } else {
      taxAmount = json['tax_amount'] != null
          ? (json['tax_amount'] as num).toInt()
          : 0;
      taxRate = json['tax_rate'] != null
          ? (json['tax_rate'] as num).toDouble()
          : 0.0;
    }

    int totalAmount;
    if (amounts != null && amounts['total'] != null) {
      totalAmount = (amounts['total'] as num).toInt();
    } else if (json['total_amount'] != null) {
      totalAmount = (json['total_amount'] as num).toInt();
    } else {
      totalAmount = 0;
    }

    // Parse adjustment amount for v1 format
    int adjustmentAmount = 0;
    if (amounts != null && amounts['adjustment'] != null) {
      adjustmentAmount = (amounts['adjustment'] as num).toInt();
    } else if (json['adjustment_amount'] != null) {
      adjustmentAmount = (json['adjustment_amount'] as num).toInt();
    }

    return OrderDetail(
      id: json['id'] ?? '',
      orderNumber: json['order_number'] ?? '',
      storeId: json['store_id'] ?? '',
      storeName: json['store_name'] ?? '',
      customerName: json['customer_name'] ?? '',
      customerPhone: json['customer_phone'] ?? '',
      tableNumber: json['table_number']?.toString() ?? '0',
      orderMethod: json['order_method'] ?? '',
      status: json['status'] ?? '',
      dishStatus: json['status'] ?? '',
      baseAmount: baseAmount,
      discountRate: discountRate,
      discountAmount: discountAmount,
      taxRate: taxRate,
      taxAmount: taxAmount,
      taxes: [], // Empty for v1 format
      discounts: discountItemsV1, // Empty for v1 format
      adjustmentAmount: adjustmentAmount,
      totalAmount: _calculateTotalAmount(
        json,
        totalAmount,
      ), // Use helper function for v1 too
      notes: json['notes'] ?? '',
      promoCode: json['promo_code'] ?? '',
      referralCode: json['referral_code'] ?? '',
      commissionStatus: json['commission_status'] ?? '',
      createdAt: json['created_at'] ?? '',
      items: json['items'] != null
          ? (json['items'] as List)
                .map((e) => OrderDetailItem.fromJson(e))
                .toList()
          : [],
      paymentMethods: json['payment_methods'] != null
          ? (json['payment_methods'] as List)
                .map((e) => PaymentMethod.fromJson(e))
                .toList()
          : [],
      paymentGroupId:
          json['payment_group_id'], // Extract payment group ID for v1 too
    );
  }

  // Helper function to calculate total amount with priority: payment_methods.total_amount -> amounts.grand_total -> fallback
  static int _calculateTotalAmount(
    Map<String, dynamic> json,
    int fallbackTotal,
  ) {
    // Priority 1: Check payment_methods for total_amount
    final paymentMethods = json['payment_methods'] as List?;
    if (paymentMethods != null && paymentMethods.isNotEmpty) {
      int totalFromPayments = 0;
      for (var payment in paymentMethods) {
        final totalAmount = payment['total_amount'];
        if (totalAmount != null) {
          totalFromPayments += (totalAmount as num).toInt();
        }
      }
      if (totalFromPayments > 0) {
        return totalFromPayments;
      }
    }

    // Priority 2: Check amounts.grand_total
    final amounts = json['amounts'] as Map<String, dynamic>?;
    if (amounts != null && amounts['grand_total'] != null) {
      return (amounts['grand_total'] as num).toInt();
    }

    // Priority 3: Use fallback (could be amounts.total or calculated total)
    return fallbackTotal;
  }
}

class OrderDetailItem {
  final String id;
  final String productId;
  final String productName;
  final String categoryId;
  final String categoryName;
  final int quantity;
  final int unitPrice;
  final int totalPrice;
  final int hpp;
  final String note;
  final String imageUrl;
  final String status;
  final String cancelReason;
  final String? cancelledAt;
  final String? mergedFromOrderNumber;
  final List<OrderItemVariant>? variants; // Add variants support

  OrderDetailItem({
    required this.id,
    required this.productId,
    required this.productName,
    required this.categoryId,
    required this.categoryName,
    required this.quantity,
    required this.unitPrice,
    required this.totalPrice,
    required this.hpp,
    required this.note,
    required this.imageUrl,
    this.status = 'ACTIVE',
    this.cancelReason = '',
    this.cancelledAt,
    this.mergedFromOrderNumber,
    this.variants,
  });

  // Helper to safely parse amount fields (handle Infinity/NaN)
  static int _safeToInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) {
      final doubleVal = value.toDouble();
      if (!doubleVal.isFinite) return 0; // Convert Infinity/NaN to 0
      return doubleVal.toInt();
    }
    if (value is String) {
      final parsed = double.tryParse(value);
      if (parsed == null || !parsed.isFinite) return 0;
      return parsed.toInt();
    }
    return 0;
  }

  factory OrderDetailItem.fromJson(Map<String, dynamic> json) {
    // Parse variants if available
    List<OrderItemVariant>? variants;
    if (json['variants'] != null && json['variants'] is List) {
      variants = (json['variants'] as List)
          .map((v) => OrderItemVariant.fromJson(v))
          .toList();
    }

    return OrderDetailItem(
      id: json['id'] ?? '',
      productId: json['product_id'] ?? '',
      productName: json['product_name'] ?? '',
      categoryId: json['category_id'] ?? '',
      categoryName: json['category_name'] ?? '',
      quantity: _safeToInt(json['quantity']),
      unitPrice: _safeToInt(json['unit_price']),
      totalPrice: _safeToInt(json['total_price']),
      hpp: _safeToInt(json['hpp']),
      note: json['note'] ?? '',
      imageUrl: json['image_url'] ?? '',
      status: json['status'] ?? 'ACTIVE',
      cancelReason: json['cancel_reason'] ?? '',
      cancelledAt: json['cancelled_at'],
      mergedFromOrderNumber: json['merged_from_order_number'],
      variants: variants,
    );
  }
}

// Model for order item variant
class OrderItemVariant {
  final String groupId;
  final String groupName;
  final String optionId;
  final String optionName;
  final int priceAdjustment;

  OrderItemVariant({
    required this.groupId,
    required this.groupName,
    required this.optionId,
    required this.optionName,
    required this.priceAdjustment,
  });

  factory OrderItemVariant.fromJson(Map<String, dynamic> json) {
    return OrderItemVariant(
      groupId: json['group_id'] ?? '',
      groupName: json['group_name'] ?? '',
      optionId: json['option_id'] ?? '',
      optionName: json['option_name'] ?? '',
      priceAdjustment: json['price_adjustment'] != null
          ? (json['price_adjustment'] as num).toInt()
          : 0,
    );
  }
}

class PaymentMethod {
  final String method;
  final int amount; // This will store the subtotal amount
  final int totalAmount; // This will store the total amount (amount + tax)
  final String status;
  final int? tenderedAmount; // Amount paid (for cash)
  final int? changeAmount; // Change returned (for cash)

  PaymentMethod({
    required this.method,
    required this.amount,
    required this.totalAmount,
    this.status = 'PAID',
    this.tenderedAmount,
    this.changeAmount,
  });

  factory PaymentMethod.fromJson(Map<String, dynamic> json) {
    // Helper to safely parse amount fields (handle Infinity/NaN)
    int? parseOptionalAmount(dynamic value) {
      if (value == null) return null;
      if (value is int) return value;
      if (value is num) {
        final doubleVal = value.toDouble();
        if (!doubleVal.isFinite) return null;
        return doubleVal.toInt();
      }
      if (value is String) {
        final parsed = double.tryParse(value);
        if (parsed == null || !parsed.isFinite) return null;
        return parsed.toInt();
      }
      return null;
    }

    // Helper to safely parse required int amounts
    int parseRequiredAmount(dynamic value) {
      if (value == null) return 0;
      if (value is int) return value;
      if (value is num) {
        final doubleVal = value.toDouble();
        if (!doubleVal.isFinite) return 0;
        return doubleVal.toInt();
      }
      if (value is String) {
        final parsed = double.tryParse(value);
        if (parsed == null || !parsed.isFinite) return 0;
        return parsed.toInt();
      }
      return 0;
    }

    return PaymentMethod(
      method: json['method'] ?? '',
      amount: parseRequiredAmount(json['amount']),
      totalAmount: parseRequiredAmount(json['total_amount'] ?? json['amount']),
      status: json['status'] ?? 'PAID',
      tenderedAmount: parseOptionalAmount(json['tendered_amount']),
      changeAmount: parseOptionalAmount(json['change_amount']),
    );
  }
}

class TaxItem {
  final String name;
  final double rate;
  final int amount;

  TaxItem({required this.name, required this.rate, required this.amount});
}

class DiscountItem {
  final String name;
  final String type;
  final double value;
  final int amount;

  DiscountItem({
    required this.name,
    required this.type,
    required this.value,
    required this.amount,
  });
}
