class OrderResponse {
  final bool success;
  final List<Order> data;
  final Metadata metadata;

  OrderResponse({required this.success, required this.data, required this.metadata});

  factory OrderResponse.fromJson(Map<String, dynamic> json) {
    return OrderResponse(
      success: json['success'] ?? false,
      data: json['data'] != null ? (json['data'] as List).map((e) => Order.fromJson(e)).toList() : [],
      metadata: Metadata.fromJson(json['pagination'] ?? json['metadata'] ?? {}),
    );
  }
}

class Order {
  final String id;
  final String orderNumber;
  final String storeName;
  final String customerName;
  final String customerPhone;
  final String tableNumber;
  final String status;
  final String dishStatus;
  final int baseAmount;
  final int discountAmount;
  final int discountRate;
  final int taxAmount;
  final int taxRate;
  final int totalAmount;
  final String createdAt;
  final List<OrderItem> items;
  final String orderMethod;
  final List<PaymentMethod> paymentMethods;
  final String createdBy;
  final String createdByType;
  final List<TaxBreakdown> taxBreakdown;
  final bool isSplit;
  final bool hasMergedItems;

  Order({
    required this.id,
    this.orderNumber = '',
    this.storeName = '',
    required this.customerName,
    required this.customerPhone,
    required this.tableNumber,
    required this.status,
    required this.dishStatus,
    this.baseAmount = 0,
    this.discountAmount = 0,
    this.discountRate = 0,
    this.taxAmount = 0,
    this.taxRate = 0,
    required this.totalAmount,
    required this.createdAt,
    required this.items,
    required this.orderMethod,
    required this.paymentMethods,
    required this.createdBy,
    required this.createdByType,
    this.taxBreakdown = const [],
    this.isSplit = false,
    this.hasMergedItems = false,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    final metadata = json['metadata'] as Map<String, dynamic>?;
    final created = metadata?['created'] as Map<String, dynamic>?;
    
    // Check if this is new API format (has fields like subtotal, discount_total, grand_total as strings)
    final hasNewFormat = json['subtotal'] != null && json['grand_total'] != null;
    
    // Check if this is v2 format (has nested store, customer, fulfillment objects)
    final isV2Format = json['store'] is Map || json['customer'] is Map || json['fulfillment'] is Map;
    
    if (hasNewFormat) {
      // Handle new API response format from /stores/{store_id}/orders
      double parseAmount(dynamic value) {
        if (value == null) return 0;
        if (value is num) return value.toDouble();
        if (value is String) return double.tryParse(value) ?? 0;
        return 0;
      }
      
      final subtotal = parseAmount(json['subtotal']).toInt();
      final discountTotal = parseAmount(json['discount_total']).toInt();
      final taxTotal = parseAmount(json['tax_total']).toInt();
      final serviceChargeTotal = parseAmount(json['service_charge_total']).toInt();
      final grandTotal = parseAmount(json['grand_total']).toInt();
      
      // Parse payment methods from string
      String? paymentMethodsStr = json['payment_methods'] as String?;
      List<PaymentMethod> paymentMethodsList = [];
      if (paymentMethodsStr != null && paymentMethodsStr.isNotEmpty) {
        final methods = paymentMethodsStr.split(',').map((m) => m.trim()).toList();
        for (var method in methods) {
          paymentMethodsList.add(PaymentMethod(
            id: '',
            method: method,
            amount: 0, // Amount not available in list view
            totalAmount: 0,
          ));
        }
      }
      
      // Check if order has merged items from explicit field or items array
      bool hasMergedItems = false;
      
      // First priority: check explicit field from API
      if (json['has_merged_items'] != null) {
        hasMergedItems = json['has_merged_items'] == true || json['has_merged_items'] == 'true';
      } else {
        // Fallback: check items array if available
        final itemsArray = json['items'] as List?;
        if (itemsArray != null && itemsArray.isNotEmpty) {
          hasMergedItems = itemsArray.any((item) {
            final mergedFrom = item['merged_from_order_number'];
            return mergedFrom != null && mergedFrom.toString().isNotEmpty;
          });
        }
      }
      
      // Debug logging
      print('🔍 Order ${json['order_number']}: has_merged_items field=${json['has_merged_items']}, items count=${json['items']?.length ?? 0}, hasMergedItems=$hasMergedItems');
      
      return Order(
        id: json['id'] ?? '',
        orderNumber: json['order_number'] ?? '',
        storeName: '', // Not in list response
        customerName: json['customer_name'] ?? '',
        customerPhone: json['customer_phone'] ?? '-',
        tableNumber: json['table_number']?.toString() ?? '0',
        status: json['status'] ?? '',
        dishStatus: json['status'] ?? '',
        baseAmount: subtotal,
        discountAmount: discountTotal,
        discountRate: subtotal > 0 ? ((discountTotal * 100) / subtotal).round() : 0,
        taxAmount: taxTotal + serviceChargeTotal,
        taxRate: subtotal > 0 ? (((taxTotal + serviceChargeTotal) * 100) / subtotal).round() : 0,
        totalAmount: grandTotal,
        createdAt: json['created_at'] ?? '',
        items: [], // Items not in list response
        orderMethod: (json['order_type'] as String? ?? 'dine_in').toUpperCase(),
        paymentMethods: paymentMethodsList,
        createdBy: json['created_by_name'] ?? json['created_by'] ?? 'System',
        createdByType: json['source'] ?? 'pos',
        taxBreakdown: [],
        isSplit: json['is_split'] ?? false,
        hasMergedItems: hasMergedItems,
      );
    } else if (isV2Format) {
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
      if (discounts != null) {
        for (var discount in discounts) {
          totalDiscountAmount += ((discount['amount'] ?? 0) as num).toInt();
        }
      }
      
      // Parse taxes array
      final taxes = amounts?['taxes'] as List?;
      int totalTaxAmount = 0;
      List<TaxBreakdown> taxBreakdownList = [];
      if (taxes != null) {
        for (var tax in taxes) {
          final taxAmount = ((tax['amount'] ?? 0) as num).toInt();
          totalTaxAmount += taxAmount;
          taxBreakdownList.add(TaxBreakdown(
            name: tax['name'] ?? '',
            rate: ((tax['rate'] ?? 0) as num).toInt(),
            amount: taxAmount,
          ));
        }
      }
      
      // Check if order has merged items
      final itemsArrayV2 = json['items'] as List?;
      bool hasMergedItemsV2 = false;
      if (itemsArrayV2 != null) {
        hasMergedItemsV2 = itemsArrayV2.any((item) {
          final mergedFrom = item['merged_from_order_number'];
          return mergedFrom != null && mergedFrom.toString().isNotEmpty;
        });
      }
      
      return Order(
        id: json['id'] ?? '',
        orderNumber: json['order_number'] ?? '',
        storeName: store?['name'] ?? '',
        customerName: customer?['name'] ?? 'Unknown Customer',
        customerPhone: customer?['phone'] ?? customer?['telephone'] ?? '-',
        tableNumber: fulfillment?['table_number']?.toString() ?? '0',
        status: json['status'] ?? '',
        dishStatus: json['status'] ?? '',
        baseAmount: subtotal,
        discountAmount: totalDiscountAmount,
        discountRate: subtotal > 0 ? ((totalDiscountAmount * 100) / subtotal).round() : 0,
        taxAmount: totalTaxAmount,
        taxRate: subtotal > 0 ? ((totalTaxAmount * 100) / subtotal).round() : 0,
        totalAmount: grandTotal,
        createdAt: metadataV2?['created_at'] ?? json['created_at'] ?? '',
        items: json['items'] != null ? (json['items'] as List).map((e) => OrderItem.fromJson(e)).toList() : [],
        orderMethod: fulfillment?['method'] ?? 'DINE_IN',
        paymentMethods: json['payment_methods'] != null 
            ? (json['payment_methods'] as List).map((e) => PaymentMethod.fromJson(e)).toList() 
            : [],
        createdBy: metadataV2?['created_by'] ?? json['created_by'] ?? 'System',
        createdByType: json['created_by_type'] ?? 'system',
        taxBreakdown: taxBreakdownList,
        isSplit: json['is_split'] ?? false,
        hasMergedItems: hasMergedItemsV2,
      );
    } else {
      // Handle v1 API response format (existing logic)
      final amounts = json['amounts'] as Map<String, dynamic>?;
      final baseAmount = (amounts?['base'] ?? json['base_amount'] ?? 0).toInt();
      
      final discount = amounts?['discount'] as Map<String, dynamic>?;
      final discountAmount = (discount?['amount'] ?? json['discount_amount'] ?? 0).toInt();
      final discountRate = (discount?['rate'] ?? json['discount_rate'] ?? 0).toInt();
      
      final tax = amounts?['tax'] as Map<String, dynamic>?;
      final taxAmount = (tax?['amount'] ?? json['tax_amount'] ?? 0).toInt();
      final taxRate = (tax?['rate'] ?? json['tax_rate'] ?? 0).toInt();
      
      final totalAmount = (amounts?['total'] ?? json['total_amount'] ?? 0).toInt();
      
      // Parse tax breakdown
      final taxBreakdownList = tax?['breakdown'] as List?;
      final taxBreakdown = taxBreakdownList != null
          ? taxBreakdownList.map((e) => TaxBreakdown.fromJson(e)).toList()
          : <TaxBreakdown>[];
      
      // Check if order has merged items
      final itemsArrayV1 = json['items'] as List?;
      bool hasMergedItemsV1 = false;
      if (itemsArrayV1 != null) {
        hasMergedItemsV1 = itemsArrayV1.any((item) {
          final mergedFrom = item['merged_from_order_number'];
          return mergedFrom != null && mergedFrom.toString().isNotEmpty;
        });
      }
      
      return Order(
        id: json['id'] ?? '',
        orderNumber: json['order_number'] ?? '',
        storeName: json['store_name'] ?? '',
        customerName: json['customer_name'] ?? '',
        customerPhone: json['customer_phone'] ?? '',
        tableNumber: json['table_number']?.toString() ?? '0',
        status: json['status'] ?? '',
        dishStatus: json['status'] ?? '',
        baseAmount: baseAmount,
        discountAmount: discountAmount,
        discountRate: discountRate,
        taxAmount: taxAmount,
        taxRate: taxRate,
        totalAmount: totalAmount,
        createdAt: json['created_at'] ?? '',
        items: json['items'] != null ? (json['items'] as List).map((e) => OrderItem.fromJson(e)).toList() : [],
        orderMethod: json['order_method'] ?? '',
        paymentMethods: json['payment_methods'] != null 
            ? (json['payment_methods'] as List).map((e) => PaymentMethod.fromJson(e)).toList() 
            : [],
        createdBy: json['created_by'] ?? created?['by'] ?? '',
        createdByType: json['created_by_type'] ?? created?['by_type'] ?? '',
        taxBreakdown: taxBreakdown,
        isSplit: json['is_split'] ?? false,
        hasMergedItems: hasMergedItemsV1,
      );
    }
  }
}

class PaymentMethod {
  final String id;
  final String method;
  final int amount;        // This will store the subtotal amount
  final int totalAmount;   // This will store the total amount (amount + tax)
  final String status;
  final String? transactionRef;
  final String? splitId;
  final String? splitName;

  PaymentMethod({
    required this.id,
    required this.method, 
    required this.amount,
    required this.totalAmount,
    this.status = 'PAID',
    this.transactionRef,
    this.splitId,
    this.splitName,
  });

  factory PaymentMethod.fromJson(Map<String, dynamic> json) {
    return PaymentMethod(
      id: json['id'] ?? '',
      method: json['method'] ?? '',
      amount: (json['amount'] ?? 0).toInt(), // Subtotal amount
      totalAmount: (json['total_amount'] ?? json['amount'] ?? 0).toInt(), // Total amount (with tax)
      status: json['status'] ?? 'PAID',
      transactionRef: json['transaction_ref'],
      splitId: json['split_id'],
      splitName: json['split_name'],
    );
  }
}

class OrderItem {
  final String id;
  final String productName;
  final String categoryName;
  final int quantity;
  final int unitPrice;
  final int totalPrice;
  final String? note;

  OrderItem({
    required this.id,
    required this.productName,
    this.categoryName = '',
    required this.quantity,
    this.unitPrice = 0,
    required this.totalPrice,
    this.note,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      id: json['id'] ?? '',
      productName: json['product_name'] ?? '',
      categoryName: json['category_name'] ?? '',
      quantity: (json['quantity'] ?? 0).toInt(),
      unitPrice: (json['unit_price'] ?? 0).toInt(),
      totalPrice: (json['total_price'] ?? 0).toInt(),
      note: json['note'],
    );
  }
}

class TaxBreakdown {
  final String name;
  final int rate;
  final int amount;

  TaxBreakdown({
    required this.name,
    required this.rate,
    required this.amount,
  });

  factory TaxBreakdown.fromJson(Map<String, dynamic> json) {
    return TaxBreakdown(
      name: json['name'] ?? '',
      rate: (json['rate'] ?? 0).toInt(),
      amount: (json['amount'] ?? 0).toInt(),
    );
  }
}

class Metadata {
  final int page;
  final int limit;
  final int total;
  final int? totalPages;

  Metadata({required this.page, required this.limit, required this.total, this.totalPages});

  factory Metadata.fromJson(Map<String, dynamic> json) {
    // Handle both "total" as string or int
    int totalValue = 0;
    if (json['total'] is String) {
      totalValue = int.tryParse(json['total']) ?? 0;
    } else if (json['total'] is int) {
      totalValue = json['total'];
    }
    
    return Metadata(
      page: (json['page'] ?? 1).toInt(),
      limit: (json['limit'] ?? 10).toInt(),
      total: totalValue,
      totalPages: json['totalPages'],
    );
  }
}
