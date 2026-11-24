import 'package:equatable/equatable.dart';
import '../../../data/models/tax/tax_model.dart';

abstract class TaxState extends Equatable {
  const TaxState();

  @override
  List<Object> get props => [];
}

class TaxInitial extends TaxState {}

class TaxLoading extends TaxState {}

class TaxLoaded extends TaxState {
  final List<TaxRule> taxRules;

  const TaxLoaded(this.taxRules);

  @override
  List<Object> get props => [taxRules];
}

class TaxError extends TaxState {
  final String message;

  const TaxError(this.message);

  @override
  List<Object> get props => [message];
}

class TaxCreating extends TaxState {}

class TaxCreated extends TaxState {
  final TaxRule taxRule;

  const TaxCreated(this.taxRule);

  @override
  List<Object> get props => [taxRule];
}

class TaxUpdating extends TaxState {}

class TaxUpdated extends TaxState {
  final TaxRule taxRule;

  const TaxUpdated(this.taxRule);

  @override
  List<Object> get props => [taxRule];
}

class TaxDeleting extends TaxState {}

class TaxDeleted extends TaxState {
  final String taxName;

  const TaxDeleted(this.taxName);

  @override
  List<Object> get props => [taxName];
}
