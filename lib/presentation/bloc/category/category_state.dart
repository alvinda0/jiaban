import '../../../data/models/category/category_model.dart';

abstract class CategoryState {}

class CategoryInitial extends CategoryState {}

class CategoryLoading extends CategoryState {}

class CategoryLoaded extends CategoryState {
  final List<CategoryModel> categories;

  CategoryLoaded({
    required this.categories,
  });
}

class CategoryError extends CategoryState {
  final String message;

  CategoryError(this.message);
}
