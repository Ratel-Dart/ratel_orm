import 'package:ratel_orm/runtime.dart';

import '../entities/category.dart';

abstract final class CategoryDefinition {
  static const value = EntityDefinition<Category>(
    name: 'Category',
    table: 'categories',
    columns: [
      ColumnDefinition(field: 'code', isId: true),
      ColumnDefinition(field: 'parentCode'),
    ],
    relations: [
      RelationDefinition(
        kind: RelationKind.manyToOne,
        field: 'parent',
        key: 'parentCode',
        target: Category,
      ),
      RelationDefinition(
        kind: RelationKind.oneToMany,
        field: 'children',
        key: 'parentCode',
        target: Category,
      ),
    ],
    fromRow: _fromRow,
    toRow: _toRow,
  );

  static Category _fromRow(EntityRow row) => Category(
        code: row.text('code'),
        parentCode: row.textOrNull('parentCode'),
        parent: row.entityOrNull<Category>('parent'),
        children: row.entities<Category>('children'),
      );

  static Map<String, Object?> _toRow(Category category) => {
        'code': category.code,
        'parentCode': category.parentCode,
      };
}
