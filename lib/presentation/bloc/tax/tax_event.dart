import 'package:equatable/equatable.dart';

abstract class TaxEvent extends Equatable {
  const TaxEvent();

  @override
  List<Object?> get props => [];
}

class LoadTaxRules extends TaxEvent {
  const LoadTaxRules();
}

class LoadActiveTaxes extends TaxEvent {
  const LoadActiveTaxes();
}

class CreateTaxRule extends TaxEvent {
  final String code; // 'PB1' or 'SC'
  final String name;
  final double rate;
  final int applyDineIn;
  final int applyTakeAway;
  final int applyDelivery;
  final int includeScInBase;
  final int isActive;

  const CreateTaxRule({
    required this.code,
    required this.name,
    required this.rate,
    this.applyDineIn = 1,
    this.applyTakeAway = 1,
    this.applyDelivery = 1,
    this.includeScInBase = 0,
    this.isActive = 1,
  });

  @override
  List<Object?> get props => [
        code,
        name,
        rate,
        applyDineIn,
        applyTakeAway,
        applyDelivery,
        includeScInBase,
        isActive,
      ];
}

class UpdateTaxRule extends TaxEvent {
  final String id;
  final String? name;
  final double? rate;
  final int? applyDineIn;
  final int? applyTakeAway;
  final int? applyDelivery;
  final int? includeScInBase;
  final int? isActive;

  const UpdateTaxRule({
    required this.id,
    this.name,
    this.rate,
    this.applyDineIn,
    this.applyTakeAway,
    this.applyDelivery,
    this.includeScInBase,
    this.isActive,
  });

  @override
  List<Object?> get props => [
        id,
        name,
        rate,
        applyDineIn,
        applyTakeAway,
        applyDelivery,
        includeScInBase,
        isActive,
      ];
}

class DeleteTaxRule extends TaxEvent {
  final String id;
  final String taxName;

  const DeleteTaxRule({
    required this.id,
    required this.taxName,
  });

  @override
  List<Object?> get props => [id, taxName];
}
