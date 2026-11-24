import 'package:equatable/equatable.dart';
import '../../../data/models/order/order_response.dart';

abstract class OrderState extends Equatable {
  const OrderState();
  @override
  List<Object> get props => [];
}

class OrderInitial extends OrderState {}
class OrderLoading extends OrderState {}

class OrderLoaded extends OrderState {
  final List<Order> orders;
  final Metadata metadata;
  const OrderLoaded(this.orders, this.metadata);
  @override
  List<Object> get props => [orders, metadata];
}

class OrderError extends OrderState {
  final String message;
  const OrderError(this.message);
  @override
  List<Object> get props => [message];
}
