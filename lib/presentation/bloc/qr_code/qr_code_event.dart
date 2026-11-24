import 'package:equatable/equatable.dart';

abstract class QrCodeEvent extends Equatable {
  const QrCodeEvent();

  @override
  List<Object?> get props => [];
}

class LoadQrCodes extends QrCodeEvent {
  final String? search;

  const LoadQrCodes({this.search});

  @override
  List<Object?> get props => [search];
}

class CreateQrCodesBulk extends QrCodeEvent {
  final int tableCount;
  final int startNumber;
  final String prefix;
  final String serviceType;
  final String type;
  final String menuUrl;
  final String? expiresAt;

  const CreateQrCodesBulk({
    required this.tableCount,
    required this.startNumber,
    required this.prefix,
    required this.serviceType,
    required this.type,
    required this.menuUrl,
    this.expiresAt,
  });

  @override
  List<Object?> get props => [tableCount, startNumber, prefix, serviceType, type, menuUrl, expiresAt];
}

class DeleteQrCode extends QrCodeEvent {
  final String id;
  final String tableNumber;

  const DeleteQrCode({
    required this.id,
    required this.tableNumber,
  });

  @override
  List<Object?> get props => [id, tableNumber];
}
