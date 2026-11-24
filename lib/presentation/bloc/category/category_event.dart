abstract class CategoryEvent {}

class LoadCategories extends CategoryEvent {
  final bool asTree;

  LoadCategories({
    this.asTree = false,
  });
}

class LoadParentCategories extends CategoryEvent {}

class LoadSubcategories extends CategoryEvent {
  final String parentId;

  LoadSubcategories(this.parentId);
}

class CreateCategory extends CategoryEvent {
  final String name;
  final String? parentId;
  final int? sortOrder;
  final bool isActive;

  CreateCategory({
    required this.name,
    this.parentId,
    this.sortOrder,
    this.isActive = true,
  });
}

class UpdateCategory extends CategoryEvent {
  final String id;
  final String? name;
  final String? parentId;
  final int? sortOrder;
  final bool? isActive;

  UpdateCategory({
    required this.id,
    this.name,
    this.parentId,
    this.sortOrder,
    this.isActive,
  });
}

class DeleteCategory extends CategoryEvent {
  final String id;

  DeleteCategory(this.id);
}
