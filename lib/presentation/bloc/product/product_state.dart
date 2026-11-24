import 'package:equatable/equatable.dart';
import '../../../data/models/product/product_response.dart';

abstract class ProductState extends Equatable {
  const ProductState();

  @override
  List<Object> get props => [];
}

class ProductInitial extends ProductState {}

class ProductLoading extends ProductState {}

class ProductLoaded extends ProductState {
  final List<Product> products;

  const ProductLoaded(this.products);

  @override
  List<Object> get props => [products];
}

class ProductError extends ProductState {
  final String message;

  const ProductError(this.message);

  @override
  List<Object> get props => [message];
}

class ProductCreating extends ProductState {}

class ProductCreated extends ProductState {}

class ProductCreateError extends ProductState {
  final String message;

  const ProductCreateError(this.message);

  @override
  List<Object> get props => [message];
}
