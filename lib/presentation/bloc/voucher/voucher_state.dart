import 'package:equatable/equatable.dart';
import '../../../data/models/voucher/voucher_model.dart';

abstract class VoucherState extends Equatable {
  const VoucherState();

  @override
  List<Object> get props => [];
}

class VoucherInitial extends VoucherState {}

class VoucherLoading extends VoucherState {}

class VoucherLoaded extends VoucherState {
  final List<VoucherModel> vouchers;

  const VoucherLoaded(this.vouchers);

  @override
  List<Object> get props => [vouchers];
}

class VoucherError extends VoucherState {
  final String message;

  const VoucherError(this.message);

  @override
  List<Object> get props => [message];
}

class VoucherCreating extends VoucherState {}

class VoucherCreated extends VoucherState {
  final VoucherModel voucher;

  const VoucherCreated(this.voucher);

  @override
  List<Object> get props => [voucher];
}

class VoucherUpdating extends VoucherState {}

class VoucherUpdated extends VoucherState {
  final VoucherModel voucher;

  const VoucherUpdated(this.voucher);

  @override
  List<Object> get props => [voucher];
}

class VoucherDeleting extends VoucherState {}

class VoucherDeleted extends VoucherState {
  final String voucherName;

  const VoucherDeleted(this.voucherName);

  @override
  List<Object> get props => [voucherName];
}
