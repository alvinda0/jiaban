abstract class PromotionEvent {}

class LoadPromotions extends PromotionEvent {
  final int page;
  final int limit;
  final String? search;
  final String? status;
  final bool silentReload;

  LoadPromotions({
    this.page = 1,
    this.limit = 10,
    this.search,
    this.status,
    this.silentReload = false,
  });
}

class CreatePromotion extends PromotionEvent {
  final Map<String, dynamic> data;

  CreatePromotion(this.data);
}

class DeletePromotion extends PromotionEvent {
  final String id;

  DeletePromotion(this.id);
}
