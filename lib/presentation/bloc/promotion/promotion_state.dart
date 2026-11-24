import '../../../data/models/promotion/promotion_model.dart';

abstract class PromotionState {}

class PromotionInitial extends PromotionState {}

class PromotionLoading extends PromotionState {}

class PromotionLoaded extends PromotionState {
  final List<PromotionModel> promotions;
  final PromotionMetadata metadata;

  PromotionLoaded({
    required this.promotions,
    required this.metadata,
  });
}

class PromotionError extends PromotionState {
  final String message;

  PromotionError(this.message);
}
