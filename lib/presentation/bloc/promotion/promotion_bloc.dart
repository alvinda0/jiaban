import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/repositories/promotion_repository.dart';
import 'promotion_event.dart';
import 'promotion_state.dart';

class PromotionBloc extends Bloc<PromotionEvent, PromotionState> {
  final PromotionRepository _repository;
  
  // Store last load parameters
  int _lastPage = 1;
  int _lastLimit = 10;
  String? _lastSearch;
  String? _lastStatus;

  PromotionBloc(this._repository) : super(PromotionInitial()) {
    on<LoadPromotions>(_onLoadPromotions);
    on<CreatePromotion>(_onCreatePromotion);
    on<DeletePromotion>(_onDeletePromotion);
  }

  Future<void> _onLoadPromotions(
    LoadPromotions event,
    Emitter<PromotionState> emit,
  ) async {
    // Store parameters
    _lastPage = event.page;
    _lastLimit = event.limit;
    _lastSearch = event.search;
    _lastStatus = event.status;
    
    // Only show loading if not silent reload
    if (!event.silentReload) {
      emit(PromotionLoading());
    }
    
    try {
      final result = await _repository.getPromotions(
        page: event.page,
        limit: event.limit,
        search: event.search,
        status: event.status,
      );

      emit(PromotionLoaded(
        promotions: result['promotions'],
        metadata: result['metadata'],
      ));
    } catch (e) {
      emit(PromotionError(e.toString()));
    }
  }

  Future<void> _onCreatePromotion(
    CreatePromotion event,
    Emitter<PromotionState> emit,
  ) async {
    try {
      await _repository.createPromotion(event.data);
      // Reload promotions with last parameters after a small delay
      await Future.delayed(const Duration(milliseconds: 500));
      add(LoadPromotions(
        page: _lastPage,
        limit: _lastLimit,
        search: _lastSearch,
        status: _lastStatus,
        silentReload: true,
      ));
    } catch (e) {
      emit(PromotionError('Gagal membuat promo: ${e.toString()}'));
    }
  }

  Future<void> _onDeletePromotion(
    DeletePromotion event,
    Emitter<PromotionState> emit,
  ) async {
    try {
      await _repository.deletePromotion(event.id);
      // Reload promotions with last parameters
      add(LoadPromotions(
        page: _lastPage,
        limit: _lastLimit,
        search: _lastSearch,
        status: _lastStatus,
        silentReload: true,
      ));
    } catch (e) {
      emit(PromotionError(e.toString()));
    }
  }
}
