import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/repositories/tax_repository.dart';
import 'tax_event.dart';
import 'tax_state.dart';

class TaxBloc extends Bloc<TaxEvent, TaxState> {
  final TaxRepository repository;

  TaxBloc(this.repository) : super(TaxInitial()) {
    on<LoadTaxRules>(_onLoadTaxRules);
    on<LoadActiveTaxes>(_onLoadActiveTaxes);
    on<CreateTaxRule>(_onCreateTaxRule);
    on<UpdateTaxRule>(_onUpdateTaxRule);
    on<DeleteTaxRule>(_onDeleteTaxRule);
  }

  Future<void> _onLoadTaxRules(
    LoadTaxRules event,
    Emitter<TaxState> emit,
  ) async {
    emit(TaxLoading());
    try {
      final response = await repository.getTaxRules();
      emit(TaxLoaded(response.data));
    } catch (e) {
      emit(TaxError(e.toString()));
    }
  }

  Future<void> _onLoadActiveTaxes(
    LoadActiveTaxes event,
    Emitter<TaxState> emit,
  ) async {
    emit(TaxLoading());
    try {
      final response = await repository.getActiveTaxRules();
      emit(TaxLoaded(response.data));
    } catch (e) {
      emit(TaxError(e.toString()));
    }
  }

  Future<void> _onCreateTaxRule(
    CreateTaxRule event,
    Emitter<TaxState> emit,
  ) async {
    emit(TaxCreating());
    try {
      final response = await repository.createTaxRule(
        code: event.code,
        name: event.name,
        rate: event.rate,
        applyDineIn: event.applyDineIn,
        applyTakeAway: event.applyTakeAway,
        applyDelivery: event.applyDelivery,
        includeScInBase: event.includeScInBase,
        isActive: event.isActive,
      );
      emit(TaxCreated(response.data));
      // Reload all tax rules after creation
      add(const LoadTaxRules());
    } catch (e) {
      emit(TaxError(e.toString()));
    }
  }

  Future<void> _onUpdateTaxRule(
    UpdateTaxRule event,
    Emitter<TaxState> emit,
  ) async {
    emit(TaxUpdating());
    try {
      final response = await repository.updateTaxRule(
        id: event.id,
        name: event.name,
        rate: event.rate,
        applyDineIn: event.applyDineIn,
        applyTakeAway: event.applyTakeAway,
        applyDelivery: event.applyDelivery,
        includeScInBase: event.includeScInBase,
        isActive: event.isActive,
      );
      emit(TaxUpdated(response.data));
      // Reload all tax rules after update
      add(const LoadTaxRules());
    } catch (e) {
      emit(TaxError(e.toString()));
    }
  }

  Future<void> _onDeleteTaxRule(
    DeleteTaxRule event,
    Emitter<TaxState> emit,
  ) async {
    emit(TaxDeleting());
    try {
      await repository.deleteTaxRule(event.id);
      emit(TaxDeleted(event.taxName));
      // Reload all tax rules after deletion
      add(const LoadTaxRules());
    } catch (e) {
      emit(TaxError(e.toString()));
    }
  }
}
