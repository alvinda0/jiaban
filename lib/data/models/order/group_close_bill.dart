class GroupCloseBill {
  final String groupId;
  final List<GroupOrder> orders;
  final int subtotal;
  final int itemsTotal;
  final int itemsNet;
  final int itemDiscount;
  final int orderDiscount;
  final int groupDiscount;
  final int discountedTotal;
  final List<dynamic>? taxes; // Can be null
  final int taxTotal;
  final int finalTotal;

  GroupCloseBill({
    required this.groupId,
    required this.orders,
    required this.subtotal,
    required this.itemsTotal,
    required this.itemsNet,
    required this.itemDiscount,
    required this.orderDiscount,
    required this.groupDiscount,
    required this.discountedTotal,
    this.taxes,
    required this.taxTotal,
    required this.finalTotal,
  });

  factory GroupCloseBill.fromJson(Map<String, dynamic> json) {
    return GroupCloseBill(
      groupId: json['group_id'] ?? '',
      orders: json['orders'] != null
          ? (json['orders'] as List).map((e) => GroupOrder.fromJson(e)).toList()
          : [],
      subtotal: (json['subtotal'] ?? 0).toInt(),
      itemsTotal: (json['items_total'] ?? 0).toInt(),
      itemsNet: (json['items_net'] ?? 0).toInt(),
      itemDiscount: (json['item_discount'] ?? 0).toInt(),
      orderDiscount: (json['order_discount'] ?? 0).toInt(),
      groupDiscount: (json['group_discount'] ?? 0).toInt(),
      discountedTotal: (json['discounted_total'] ?? 0).toInt(),
      taxes: json['taxes'],
      taxTotal: (json['tax_total'] ?? 0).toInt(),
      finalTotal: (json['final_total'] ?? 0).toInt(),
    );
  }
}

class GroupOrder {
  final String orderId;
  final String customerName;
  final String tableNumber;
  final int baseAmount;
  final int discountAmount;
  final int taxAmount;
  final List<TaxBreakdown> taxBreakdown;
  final int totalAmount;

  GroupOrder({
    required this.orderId,
    required this.customerName,
    required this.tableNumber,
    required this.baseAmount,
    required this.discountAmount,
    required this.taxAmount,
    required this.taxBreakdown,
    required this.totalAmount,
  });

  factory GroupOrder.fromJson(Map<String, dynamic> json) {
    return GroupOrder(
      orderId: json['order_id'] ?? '',
      customerName: json['customer_name'] ?? '',
      tableNumber: json['table_number'] ?? '',
      baseAmount: (json['base_amount'] ?? 0).toInt(),
      discountAmount: (json['discount_amount'] ?? 0).toInt(),
      taxAmount: (json['tax_amount'] ?? 0).toInt(),
      taxBreakdown: json['tax_breakdown'] != null
          ? (json['tax_breakdown'] as List).map((e) => TaxBreakdown.fromJson(e)).toList()
          : [],
      totalAmount: (json['total_amount'] ?? 0).toInt(),
    );
  }
}

class TaxBreakdown {
  final String type;
  final String name;
  final double rate;
  final int baseAmount;
  final int amount;

  TaxBreakdown({
    required this.type,
    required this.name,
    required this.rate,
    required this.baseAmount,
    required this.amount,
  });

  factory TaxBreakdown.fromJson(Map<String, dynamic> json) {
    return TaxBreakdown(
      type: json['type'] ?? '',
      name: json['name'] ?? '',
      rate: (json['rate'] ?? 0).toDouble(),
      baseAmount: (json['base_amount'] ?? 0).toInt(),
      amount: (json['amount'] ?? 0).toInt(),
    );
  }
}