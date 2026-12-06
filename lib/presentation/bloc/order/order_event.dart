import 'package:equatable/equatable.dart';

abstract class OrderEvent extends Equatable {
  const OrderEvent();
  @override
  List<Object?> get props => [];
}

class LoadOrders extends OrderEvent {
  final int page;
  final int limit;
  final String? search;
  final String? method;
  final String? statusPembayaran;
  final String? status;
  final String? orderType;
  final String? sortBy;
  final bool silentRefresh;
  final String? startDate;
  final String? endDate;

  const LoadOrders({
    this.page = 1,
    this.limit = 10,
    this.search,
    this.method,
    this.statusPembayaran,
    this.status,
    this.orderType,
    this.sortBy,
    this.silentRefresh = false,
    this.startDate,
    this.endDate,
  });

  @override
  List<Object?> get props => [
    page,
    limit,
    search,
    method,
    statusPembayaran,
    status,
    orderType,
    sortBy,
    silentRefresh,
    startDate,
    endDate,
  ];
}

class UpdateOrderStatus extends OrderEvent {
  final String orderId;
  final String newStatus;

  const UpdateOrderStatus(this.orderId, this.newStatus);

  @override
  List<Object?> get props => [orderId, newStatus];
}
