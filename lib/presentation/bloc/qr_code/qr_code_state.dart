import 'package:equatable/equatable.dart';
import '../../../data/models/tables/qr_code_model.dart';

abstract class QrCodeState extends Equatable {
  const QrCodeState();

  @override
  List<Object> get props => [];
}

class QrCodeInitial extends QrCodeState {}

class QrCodeLoading extends QrCodeState {}

class QrCodeLoaded extends QrCodeState {
  final List<QrCodeModel> qrcodes;

  const QrCodeLoaded(this.qrcodes);

  @override
  List<Object> get props => [qrcodes];
}

class QrCodeError extends QrCodeState {
  final String message;

  const QrCodeError(this.message);

  @override
  List<Object> get props => [message];
}

class QrCodeCreating extends QrCodeState {}

class QrCodeCreated extends QrCodeState {
  final List<QrCodeModel> newQrCodes;

  const QrCodeCreated(this.newQrCodes);

  @override
  List<Object> get props => [newQrCodes];
}

class QrCodeDeleting extends QrCodeState {}

class QrCodeDeleted extends QrCodeState {
  final String tableNumber;

  const QrCodeDeleted(this.tableNumber);

  @override
  List<Object> get props => [tableNumber];
}
