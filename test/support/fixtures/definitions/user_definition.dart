import 'package:ratel_orm/runtime.dart';

import '../entities/post.dart';
import '../entities/user.dart';

abstract final class UserDefinition {
  static const value = EntityDefinition<User>(
    name: 'User',
    table: 'users',
    columns: [
      ColumnDefinition(field: 'id', isId: true),
      ColumnDefinition(field: 'name'),
    ],
    relations: [
      RelationDefinition(
        kind: RelationKind.oneToMany,
        field: 'posts',
        key: 'authorId',
        target: Post,
      ),
    ],
    fromRow: _fromRow,
    toRow: _toRow,
  );

  static User _fromRow(EntityRow row) => User(
        id: row.integerOrNull('id'),
        name: row.text('name'),
        posts: row.entitiesOrNull<Post>('posts'),
      );

  static Map<String, Object?> _toRow(User user) => {
        'id': user.id,
        'name': user.name,
      };
}
