import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/order_repository.dart';
import 'order_event.dart';
import 'order_state.dart';

class OrderBloc extends Bloc<OrderEvent, OrderState> {
  final OrderRepository _orderRepository;

  OrderBloc(this._orderRepository) : super(OrderInitial()) {
    on<LoadOrders>(_onLoadOrders);
    on<UpdateOrderStatus>(_onUpdateOrderStatus);
  }

  Future<void> _onLoadOrders(LoadOrders event, Emitter<OrderState> emit) async {
    // Show loading only on initial load (not on silent refresh)
    if (!event.silentRefresh && state is! OrderLoaded) {
      emit(OrderLoading());
    }

    try {
      final response = await _orderRepository.getOrders(
        page: event.page,
        limit: event.limit,
        search: event.search,
        method: event.method,
        statusPembayaran: event.statusPembayaran,
        status: event.status,
        orderType: event.orderType,
        sortBy: event.sortBy,
        startDate: event.startDate,
        endDate: event.endDate,
      );

      emit(OrderLoaded(response.data, response.metadata));
    } catch (e) {
      // On silent refresh error, keep the current state if available
      if (event.silentRefresh && state is OrderLoaded) {
        // Don't emit error, just keep current data
        return;
      }
      emit(OrderError(e.toString()));
    }
  }

  Future<void> _onUpdateOrderStatus(
    UpdateOrderStatus event,
    Emitter<OrderState> emit,
  ) async {
    try {
      await _orderRepository.updateOrderStatus(event.orderId, event.newStatus);

      // Reload orders after update
      if (state is OrderLoaded) {
        final currentState = state as OrderLoaded;
        add(
          LoadOrders(
            page: currentState.metadata.page,
            limit: currentState.metadata.limit,
          ),
        );
      }
    } catch (e) {
      emit(OrderError(e.toString()));
    }
  }
}
