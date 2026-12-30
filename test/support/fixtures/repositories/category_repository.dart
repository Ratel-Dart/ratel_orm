import 'package:ratel_orm/ratel_orm.dart';

import '../entities/category.dart';

final class CategoryRepository extends RatelRepository<Category, String> {
  CategoryRepository(super.driver);
}
