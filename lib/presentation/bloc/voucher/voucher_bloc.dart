import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/repositories/voucher_repository.dart';
import 'voucher_event.dart';
import 'voucher_state.dart';

class VoucherBloc extends Bloc<VoucherEvent, VoucherState> {
  final VoucherRepository repository;

  VoucherBloc(this.repository) : super(VoucherInitial()) {
    on<LoadVouchers>(_onLoadVouchers);
    on<CreateVoucher>(_onCreateVoucher);
    on<UpdateVoucher>(_onUpdateVoucher);
    on<DeleteVoucher>(_onDeleteVoucher);
  }

  Future<void> _onLoadVouchers(
    LoadVouchers event,
    Emitter<VoucherState> emit,
  ) async {
    emit(VoucherLoading());
    try {
      final vouchers = await repository.getVouchers();
      emit(VoucherLoaded(vouchers));
    } catch (e) {
      emit(VoucherError(e.toString()));
    }
  }

  Future<void> _onCreateVoucher(
    CreateVoucher event,
    Emitter<VoucherState> emit,
  ) async {
    emit(VoucherCreating());
    try {
      final voucher = await repository.createVoucher(
        code: event.code,
        name: event.name,
        description: event.description,
        type: event.type,
        discountType: event.discountType,
        discountValue: event.discountValue,
        bundleProductId: event.bundleProductId,
        bundleQty: event.bundleQty,
        bundlePrice: event.bundlePrice,
        minPurchase: event.minPurchase,
        maxDiscount: event.maxDiscount,
        usageLimit: event.usageLimit,
        usagePerUser: event.usagePerUser,
        validFrom: event.validFrom,
        validUntil: event.validUntil,
        isActive: event.isActive,
      );
      emit(VoucherCreated(voucher));
      // Reload all vouchers after creation
      add(const LoadVouchers());
    } catch (e) {
      emit(VoucherError(e.toString()));
    }
  }

  Future<void> _onUpdateVoucher(
    UpdateVoucher event,
    Emitter<VoucherState> emit,
  ) async {
    emit(VoucherUpdating());
    try {
      final voucher = await repository.updateVoucher(
        id: event.id,
        code: event.code,
        name: event.name,
        description: event.description,
        type: event.type,
        discountType: event.discountType,
        discountValue: event.discountValue,
        bundleProductId: event.bundleProductId,
        bundleQty: event.bundleQty,
        bundlePrice: event.bundlePrice,
        minPurchase: event.minPurchase,
        maxDiscount: event.maxDiscount,
        usageLimit: event.usageLimit,
        usagePerUser: event.usagePerUser,
        validFrom: event.validFrom,
        validUntil: event.validUntil,
        isActive: event.isActive,
      );
      emit(VoucherUpdated(voucher));
      // Reload all vouchers after update
      add(const LoadVouchers());
    } catch (e) {
      emit(VoucherError(e.toString()));
    }
  }

  Future<void> _onDeleteVoucher(
    DeleteVoucher event,
    Emitter<VoucherState> emit,
  ) async {
    emit(VoucherDeleting());
    try {
      await repository.deleteVoucher(event.id);
      emit(VoucherDeleted(event.voucherName));
      // Reload all vouchers after deletion
      add(const LoadVouchers());
    } catch (e) {
      emit(VoucherError(e.toString()));
    }
  }
}
