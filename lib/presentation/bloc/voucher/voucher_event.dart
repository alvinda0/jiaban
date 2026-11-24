import 'package:equatable/equatable.dart';

abstract class VoucherEvent extends Equatable {
  const VoucherEvent();

  @override
  List<Object?> get props => [];
}

class LoadVouchers extends VoucherEvent {
  const LoadVouchers();
}

class CreateVoucher extends VoucherEvent {
  final String code;
  final String name;
  final String? description;
  final String type; // 'discount' or 'bundle'
  final String? discountType; // 'percentage' or 'fixed'
  final double? discountValue;
  final String? bundleProductId;
  final int? bundleQty;
  final double? bundlePrice;
  final double? minPurchase;
  final double? maxDiscount;
  final int? usageLimit;
  final int? usagePerUser;
  final String validFrom;
  final String validUntil;
  final int isActive;

  const CreateVoucher({
    required this.code,
    required this.name,
    this.description,
    required this.type,
    this.discountType,
    this.discountValue,
    this.bundleProductId,
    this.bundleQty,
    this.bundlePrice,
    this.minPurchase,
    this.maxDiscount,
    this.usageLimit,
    this.usagePerUser,
    required this.validFrom,
    required this.validUntil,
    this.isActive = 1,
  });

  @override
  List<Object?> get props => [
        code,
        name,
        description,
        type,
        discountType,
        discountValue,
        bundleProductId,
        bundleQty,
        bundlePrice,
        minPurchase,
        maxDiscount,
        usageLimit,
        usagePerUser,
        validFrom,
        validUntil,
        isActive,
      ];
}

class UpdateVoucher extends VoucherEvent {
  final String id;
  final String? code;
  final String? name;
  final String? description;
  final String? type;
  final String? discountType;
  final double? discountValue;
  final String? bundleProductId;
  final int? bundleQty;
  final double? bundlePrice;
  final double? minPurchase;
  final double? maxDiscount;
  final int? usageLimit;
  final int? usagePerUser;
  final String? validFrom;
  final String? validUntil;
  final int? isActive;

  const UpdateVoucher({
    required this.id,
    this.code,
    this.name,
    this.description,
    this.type,
    this.discountType,
    this.discountValue,
    this.bundleProductId,
    this.bundleQty,
    this.bundlePrice,
    this.minPurchase,
    this.maxDiscount,
    this.usageLimit,
    this.usagePerUser,
    this.validFrom,
    this.validUntil,
    this.isActive,
  });

  @override
  List<Object?> get props => [
        id,
        code,
        name,
        description,
        type,
        discountType,
        discountValue,
        bundleProductId,
        bundleQty,
        bundlePrice,
        minPurchase,
        maxDiscount,
        usageLimit,
        usagePerUser,
        validFrom,
        validUntil,
        isActive,
      ];
}

class DeleteVoucher extends VoucherEvent {
  final String id;
  final String voucherName;

  const DeleteVoucher({
    required this.id,
    required this.voucherName,
  });

  @override
  List<Object?> get props => [id, voucherName];
}
