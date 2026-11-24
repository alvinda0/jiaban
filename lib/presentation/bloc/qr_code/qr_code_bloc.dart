import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/repositories/qr_code_repository.dart';
import 'qr_code_event.dart';
import 'qr_code_state.dart';

class QrCodeBloc extends Bloc<QrCodeEvent, QrCodeState> {
  final QrCodeRepository repository;

  QrCodeBloc(this.repository) : super(QrCodeInitial()) {
    on<LoadQrCodes>(_onLoadQrCodes);
    on<CreateQrCodesBulk>(_onCreateQrCodesBulk);
    on<DeleteQrCode>(_onDeleteQrCode);
  }

  Future<void> _onLoadQrCodes(
    LoadQrCodes event,
    Emitter<QrCodeState> emit,
  ) async {
    emit(QrCodeLoading());
    try {
      final response = await repository.getQrCodes(search: event.search);
      emit(QrCodeLoaded(response.qrcodes));
    } catch (e) {
      emit(QrCodeError(e.toString()));
    }
  }

  Future<void> _onCreateQrCodesBulk(
    CreateQrCodesBulk event,
    Emitter<QrCodeState> emit,
  ) async {
    emit(QrCodeCreating());
    try {
      final newQrCodes = await repository.createQrCodesBulk(
        tableCount: event.tableCount,
        startNumber: event.startNumber,
        prefix: event.prefix,
        serviceType: event.serviceType,
        type: event.type,
        menuUrl: event.menuUrl,
        expiresAt: event.expiresAt,
      );
      emit(QrCodeCreated(newQrCodes));
      // Reload all QR codes after creation
      add(const LoadQrCodes());
    } catch (e) {
      emit(QrCodeError(e.toString()));
    }
  }

  Future<void> _onDeleteQrCode(
    DeleteQrCode event,
    Emitter<QrCodeState> emit,
  ) async {
    emit(QrCodeDeleting());
    try {
      await repository.deleteQrCode(event.id);
      emit(QrCodeDeleted(event.tableNumber));
      // Reload all QR codes after deletion
      add(const LoadQrCodes());
    } catch (e) {
      emit(QrCodeError(e.toString()));
    }
  }
}
