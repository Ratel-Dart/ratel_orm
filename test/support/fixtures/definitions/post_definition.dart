import 'package:ratel_orm/runtime.dart';

import '../entities/comment.dart';
import '../entities/post.dart';
import '../entities/user.dart';

abstract final class PostDefinition {
  static const value = EntityDefinition<Post>(
    name: 'Post',
    table: 'posts',
    columns: [
      ColumnDefinition(field: 'id', isId: true),
      ColumnDefinition(field: 'title'),
      ColumnDefinition(field: 'authorId'),
    ],
    relations: [
      RelationDefinition(
        kind: RelationKind.manyToOne,
        field: 'author',
        key: 'authorId',
        target: User,
      ),
      RelationDefinition(
        kind: RelationKind.oneToMany,
        field: 'comments',
        key: 'postId',
        target: Comment,
      ),
    ],
    fromRow: _fromRow,
    toRow: _toRow,
  );

  static Post _fromRow(EntityRow row) => Post(
        id: row.integerOrNull('id'),
        title: row.text('title'),
        authorId: row.integer('authorId'),
        author: row.entityOrNull<User>('author'),
        comments: row.entitiesOrNull<Comment>('comments'),
      );

  static Map<String, Object?> _toRow(Post post) => {
        'id': post.id,
        'title': post.title,
        'authorId': post.authorId,
      };
}
