import 'package:equatable/equatable.dart';

abstract class ProductEvent extends Equatable {
  const ProductEvent();

  @override
  List<Object?> get props => [];
}

class LoadProducts extends ProductEvent {
  final int page;
  final int limit;
  final String? search;

  const LoadProducts({this.page = 1, this.limit = 10, this.search});

  @override
  List<Object?> get props => [page, limit, search];
}

class CreateProduct extends ProductEvent {
  final Map<String, dynamic> productData;
  final String? imagePath;

  const CreateProduct({required this.productData, this.imagePath});

  @override
  List<Object?> get props => [productData, imagePath];
}

class UpdateProduct extends ProductEvent {
  final String id;
  final Map<String, dynamic> productData;
  final String? imagePath;

  const UpdateProduct({
    required this.id,
    required this.productData,
    this.imagePath,
  });

  @override
  List<Object?> get props => [id, productData, imagePath];
}
